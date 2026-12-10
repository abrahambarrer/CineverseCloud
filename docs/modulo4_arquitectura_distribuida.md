# Módulo 4: Distribución, Escalabilidad y Teorema CAP

> **Objetivo:** Fundamentar el diseño de escalabilidad horizontal (*Sharding*), alta disponibilidad (*Replica Sets*) y compromisos de consistencia/disponibilidad (**Teorema CAP**) para resolver el **Problema 4** de **Cineverse Cloud** (*Límite de Escalabilidad Horizontal del servidor único*), sin requerir el despliegue de un clúster físico distribuido.

---

## 1. Selección de Shard Key para `playback_sessions`

### Contexto del problema
En el Módulo 2 (`cineverse_db`), `playback_sessions` se modeló como una colección independiente referenciada (`user_id`, `movie_id`) precisamente porque registra **telemetría de alto volumen y crecimiento ilimitado** (potencialmente millones de eventos de reproducción al día). Un solo servidor alcanza rápidamente su techo de CPU, RAM e IOPS (*Scale-Up*), por lo que se requiere **escalamiento horizontal (*Scale-Out / Sharding*)** dividiendo la colección en *chunks* repartidos entre múltiples *shards* coordinados por routers `mongos` y *Config Servers*.

```mermaid
flowchart TB
    APP["Servicios de Streaming / Telemetría"]
    MONGOS["Router mongos\nEnruta por Shard Key:\n{ country: 1, user_id: 'hashed' }"]
    CFG[("Config Server Replica Set\nMetadatos de chunks y zonas")]

    subgraph ZONA_MX["Zona LATAM / MX (country = 'MX')"]
        S1[("Shard 1 (MX-A)\nhash(user_id) rango 1")]
        S2[("Shard 2 (MX-B)\nhash(user_id) rango 2")]
    end

    subgraph ZONA_US["Zona North America (country = 'US')"]
        S3[("Shard 3 (US-A)\nhash(user_id) rango 1")]
        S4[("Shard 4 (US-B)\nhash(user_id) rango 2")]
    end

    APP --> MONGOS
    MONGOS -. "Consulta mapa de chunks" .-> CFG
    MONGOS --> S1
    MONGOS --> S2
    MONGOS --> S3
    MONGOS --> S4
```

### Comparativa de Candidatas de Shard Key

| Criterio de Evaluación | Candidata A: Clave Monótona (`started_at: 1` o `_id: 1`) | Candidata B: Clave Compuesta Zonal `{ country: 1, user_id: "hashed" }` |
| :--- | :--- | :--- |
| **Naturaleza del valor** | Creciente de forma estrictamente monótona (el tiempo siempre avanza; los IDs `SES-001`, `SES-002`, ... siempre incrementan). | Prefijo geográfico por rango (`country: 1`) + sufijo pseudoaleatorio por *hash* (`user_id: "hashed"`). |
| **Distribución de escrituras** | **Pésima (*Write Hotspot*):** el 100% de las nuevas sesiones caen en el *chunk* superior (`MaxKey`), concentrando toda la carga de escritura en **un único Shard** mientras los demás permanecen ociosos. | **Óptima (uniforme por zona):** la función *hash* sobre `user_id` distribuye las escrituras equitativamente entre todos los *shards* asignados a cada región, eliminando cuellos de botella. |
| **Cardinalidad** | Alta (`started_at` o `_id` casi únicos), pero inútil para paralelizar escrituras debido a su crecimiento secuencial. | **Muy alta en combinación:** aunque `country` tiene baja cardinalidad (`MX`, `US`, ...), al combinarse con `user_id: "hashed"` genera millones de valores distintos y evita *jumbo chunks* indivisibles. |
| **Frecuencia / Sesgo** | Alto sesgo temporal (picos nocturnos y estrenos saturan el mismo *shard*). | Bajo sesgo: ningún usuario individual acapara el tráfico global, y la dispersión *hashed* balancea a los usuarios más activos entre distintos *shards*. |
| **Aislamiento de consultas (*Targeted vs. Scatter-Gather*)** | Una consulta por usuario (`{ country: "MX", user_id: "USR-01" }`) se convierte en ***scatter-gather*** (obliga a `mongos` a preguntar a todos los *shards*). | **Consulta dirigida (*targeted query*):** cuando la aplicación filtra por `country` y `user_id`, `mongos` calcula el *hash* y envía la petición **únicamente al shard exacto** que contiene al usuario. |
| **Localidad geográfica (*Zone Sharding*)** | No soportada de forma natural. | **Soportada nativamente:** permite anclar documentos `country: "MX"` a centros de datos en México/LATAM y `country: "US"` a EE. UU., reduciendo latencia de red y facilitando cumplimiento legal de residencia de datos. |
| **Alineación con el Módulo 2** | No aprovecha el patrón de acceso principal. | **Alineación directa:** coincide con el prefijo de igualdad `{ country, user_id }` del índice compuesto `idx_country_user_startedAt` validado con `explain('executionStats')` en `mongodb/04_indexation_explain.js`. |
| **Veredicto** | **Rechazada** (genera cuello de botella de escritura) | **Seleccionada** (escala escrituras y lecturas sin *hotspots*) |

### Justificación técnica de la ganadora (`{ country: 1, user_id: "hashed" }`)
1. **Eliminación de *Write Hotspots*:** En streaming masivo (por ejemplo, un estreno global a las 20:00 h), miles de usuarios inician sesión en el mismo segundo. Una clave monótona (`started_at` o `_id`) enrutaría todas esas inserciones al mismo *shard* del extremo derecho del rango, convirtiendo el clúster distribuido en un cuello de botella equivalente a un solo servidor. El componente `user_id: "hashed"` rompe la monotonicidad al dispersar uniformemente los IDs sobre todo el espacio de *hash*.
2. **Consultas dirigidas y sinergia con el índice ESR:** El patrón más frecuente de Cineverse Cloud (verificado en el Módulo 2) busca el historial reciente de un usuario en su país (`{ country: "MX", user_id: "USR-01" }` ordenado por `started_at: -1`). Con `{ country: 1, user_id: "hashed" }`, `mongos` evita *scatter-gather* y enruta directo al shard correcto, donde el índice local `{ country: 1, user_id: 1, started_at: -1 }` resuelve el ordenamiento sin `SORT` en memoria.
3. **Referencia conceptual de configuración en MongoDB (diseño):**
   ```js
   // Habilitar sharding en la base y particionar playback_sessions
   sh.enableSharding("cineverse_db");
   sh.shardCollection("cineverse_db.playback_sessions", {
     country: 1,
     user_id: "hashed"
   });

   // Ejemplo conceptual de Zone Sharding por país
   sh.addShardToZone("shard_mx_01", "ZONE_MX");
   sh.addShardToZone("shard_us_01", "ZONE_US");
   sh.updateZoneKeyRange(
     "cineverse_db.playback_sessions",
     { country: "MX", user_id: MinKey },
     { country: "MX", user_id: MaxKey },
     "ZONE_MX"
   );
   ```

---

## 2. Alta Disponibilidad: Replica Set de 3 Nodos

Mientras el *Sharding* divide los datos entre varios servidores para ganar capacidad, un **Replica Set** mantiene **copias redundantes** de los mismos datos (en producción, cada *Shard* es a su vez un Replica Set independiente) para garantizar continuidad operativa ante fallos de hardware, mantenimiento o cortes de red.

### Arquitectura de 3 Nodos (1 Primario + 2 Secundarios)

```mermaid
flowchart TB
    APP["Aplicación / Driver MongoDB"]

    subgraph RS["Replica Set: rs_cineverse (Quórum = 2 de 3)"]
        P["Nodo Primario (Primary)\nRecibe todas las escrituras\nRegistra operaciones en local.oplog.rs"]
        S1["Nodo Secundario 1 (Secondary)\nReplica oplog de forma asíncrona\nElegible para votación y lecturas"]
        S2["Nodo Secundario 2 (Secondary)\nReplica oplog de forma asíncrona\nElegible para votación y lecturas"]
    end

    APP -- "Escritura con\nwriteConcern: { w: 'majority' }" --> P
    P -- "Confirmación ACK\n(cuando >= 2 nodos persistieron)" --> APP
    P -- "Replicación de oplog" --> S1
    P -- "Replicación de oplog" --> S2
    P -. "Heartbeats (cada 2 s)" .- S1
    P -. "Heartbeats (cada 2 s)" .- S2
    S1 -. "Heartbeats + Votación (Raft)" .- S2
```

### ¿Por qué 3 nodos?
- Un Replica Set requiere **quórum estricto (mayoría = `⌊N/2⌋ + 1`)** para aceptar escrituras con `majority` y para elegir un nuevo Primario.
- Con **3 nodos**, la mayoría es **2**: el clúster tolera la caída de **1 nodo completo** sin perder capacidad de escritura ni quedar bloqueado por empate (*split-brain*). Con 2 nodos no existiría mayoría si uno cae.

### Papel de `oplog` y `writeConcern: { w: "majority" }`
- **`oplog` (*Operations Log*):** Es una colección acotada (*capped collection*) en el Primario que registra cada modificación como una operación idempotente con marca de tiempo lógica (*optime*). Los Secundarios leen continuamente el `oplog` del Primario y reaplican las operaciones en el mismo orden para mantener sus datos sincronizados.
- **`writeConcern: { w: "majority" }`:**
  - Con `w: 1` (solo Primario), el Primario responde "OK" a la aplicación en cuanto guarda el dato localmente. Si el Primario falla milisegundos después antes de replicar ese `oplog`, la escritura se pierde (*rollback*) cuando el ex-Primario vuelve a conectarse.
  - Con **`writeConcern: { w: "majority" }`** (y preferentemente `j: true` para persistencia en *journal*), el Primario **espera a que el dato se haya aplicado y confirmado en la mayoría de los nodos del Replica Set (al menos 2 de 3: el Primario y 1 Secundario)** antes de responder "OK" al cliente.
  - **Garantía:** cualquier escritura confirmada con `w: "majority"` sobrevive a la caída abrupta del Primario y **nunca sufrirá rollback** tras una elección.

### Proceso de Elección Automática (*Failover*) ante Caída del Primario

```mermaid
sequenceDiagram
    participant APP as Driver / Aplicación
    participant P as Primario (Nodo A)
    participant S1 as Secundario 1 (Nodo B)
    participant S2 as Secundario 2 (Nodo C)

    P->>S1: Heartbeat (cada 2 s) + replicación oplog
    P->>S2: Heartbeat (cada 2 s) + replicación oplog
    Note over P: Falla crítica / caída de Nodo A
    S1--xP: Heartbeat sin respuesta (timeout = 10 s)
    S2--xP: Heartbeat sin respuesta (timeout = 10 s)
    Note over S1: Nodo B detecta ausencia del Primario<br/>y verifica que tiene el oplog más reciente
    S1->>S2: Solicitud de voto (RequestVote + último optime)
    S2->>S1: Voto concedido (Quórum alcanzado: 2 de 3)
    Note over S1: Nodo B asciende a NUEVO PRIMARIO
    APP->>S1: Driver descubre nueva topología y reenvía escrituras
    Note over P: Nodo A se recupera posteriormente
    P->>S1: Se reincorpora como SECUNDARIO y sincroniza oplog
```

**Secuencia paso a paso del *failover* (protocolo basado en Raft):**
1. **Detección por *Heartbeats*:** Todos los miembros intercambian latidos (*heartbeats*) cada **2 segundos**.
2. **Vencimiento de `electionTimeoutMillis`:** Si los Secundarios dejan de recibir respuesta del Primario durante **10 segundos** (valor por defecto), lo marcan como inalcanzable.
3. **Candidatura y validación del `oplog`:** Un Secundario elegible incrementa el número de término (*term*) y solicita votos a los demás miembros. Un nodo solo vota por un candidato cuyo `oplog` sea **al menos igual de reciente** que el suyo propio (y respetando configuraciones de `priority`).
4. **Obtención de mayoría y promoción:** Al recibir **2 de 3 votos** (su propio voto + el del otro Secundario), el candidato se promueve automáticamente a **nuevo Primario** y comienza a aceptar escrituras (todo el proceso toma típicamente entre 10 y 12 segundos).
5. **Reconexión transparente y recuperación:** Los drivers oficiales de MongoDB detectan el cambio de topología automáticamente y redirigen las operaciones al nuevo Primario. Cuando el antiguo Primario regresa en línea, se reincorpora como **Secundario** y sincroniza las operaciones pendientes desde el `oplog` del nuevo Primario.

---

## 3. Teorema CAP y Modelos ACID vs. BASE

El **Teorema CAP** (Eric Brewer) establece que un almacén de datos distribuido puede garantizar simultáneamente como máximo **dos** de las siguientes tres propiedades:
- **C — Consistencia (*Consistency*):** Toda lectura devuelve la escritura más reciente o un error; todos los nodos presentan la misma vista del dato en el mismo instante.
- **A — Disponibilidad (*Availability*):** Toda petición recibida por un nodo no fallido produce una respuesta válida (sin error), aunque no garantice contener la escritura más reciente.
- **P — Tolerancia a Particiones (*Partition Tolerance*):** El sistema continúa operando a pesar de que se pierdan o retrasen mensajes de red entre nodos.

En sistemas distribuidos reales (múltiples nodos y regiones), **las particiones de red son inevitables**, por lo que **P no es opcional**. Ante una partición de red, la arquitectura de Cineverse Cloud decide **por dominio de negocio** si priorizar disponibilidad (**AP / BASE**) o consistencia estricta (**CP / ACID**):

### Matriz CAP Simplificada — Cineverse Cloud

| Dimensión | Catálogo, Streaming, Telemetría y Recomendaciones | Facturación, Suscripciones y Licencias de Contenido |
| :--- | :--- | :--- |
| **Clasificación CAP** | **AP** (*Availability + Partition Tolerance*) | **CP** (*Consistency + Partition Tolerance*) |
| **Modelo Transaccional** | **BASE** (*Basically Available, Soft state, Eventual consistency*) | **ACID** (*Atomicity, Consistency, Isolation, Durability*) |
| **Propiedad sacrificada ante partición** | **Consistencia inmediata** (se tolera consistencia eventual de milisegundos/segundos). | **Disponibilidad temporal** (se bloquea o rechaza la transacción si no hay quórum con el Primario). |
| **Componentes en Cineverse Cloud** | `media_catalog`, `playback_sessions` (MongoDB con lecturas en secundarios) y `cineverse_graph` (Neo4j recomendaciones). | Módulo de cobros recurrentes, cambio de plan (`Free` → `Premium`), derechos territoriales y liquidación a distribuidoras. |
| **Configuración recomendada en MongoDB** | `readPreference: "secondaryPreferred"` / `"nearest"`, `readConcern: "local"` para lecturas masivas de catálogo y telemetría. | `writeConcern: { w: "majority", j: true }`, `readConcern: "majority"`, `readPreference: "primary"` y transacciones multidocumento ACID. |
| **Comportamiento si ocurre una partición de red** | Los nodos alcanzables siguen sirviendo el catálogo, reproduciendo video y mostrando recomendaciones sociales aunque una nueva película o calificación tarde unos segundos en propagarse. | Si el nodo aislado no alcanza mayoría (quórum), el sistema **rechaza el cobro o la activación** en lugar de procesar pagos duplicados o estados contradictorios. |
| **Justificación de negocio** | En una plataforma de streaming, **la caída del reproductor o de la pantalla de inicio provoca pérdida inmediata de suscriptores**. Un desfase de pocos segundos en un contador de minutos o en una recomendación es imperceptible y totalmente aceptable. | En finanzas y licenciamiento audiovisual, **un cobro doble, un saldo inconsistente o emitir una película sin derechos vigentes** genera pérdidas económicas, contracargos y penalizaciones legales con los estudios; la exactitud prevalece sobre responder de inmediato. |

---

## 4. Síntesis Arquitectónica

La combinación de los tres pilares cierra el diseño escalable de **Cineverse Cloud**:
1. **Sharding zonal `{ country: 1, user_id: "hashed" }`** elimina el límite vertical del servidor único y dispersa escrituras masivas de `playback_sessions` sin *hotspots*.
2. **Replica Sets de 3 nodos con `writeConcern: { w: "majority" }`** protegen contra fallos de hardware sin pérdida de datos y con recuperación automática (*failover*).
3. **Diferenciación CAP por dominio (`AP - BASE` para streaming/catálogo vs. `CP - ACID` para facturación/licencias)** evita aplicar una solución rígida única y alinea las garantías técnicas directamente con el impacto de negocio.

# Módulo 2: Base de Datos Orientada a Documentos - MongoDB y MQL

## 1. Resumen de Colecciones en `cineverse_db`

| Colección | Documentos | Estrategia de Modelado | Propósito |
| --- | :---: | --- | --- |
| `users` | 10 (`USR-01`–`USR-10`) | Documento principal + arreglo acotado (`recent_searches`) | Perfil de usuario, país, plan e historial reciente de búsquedas (máx. 5). |
| `media_catalog` | 10 (`MOV-01`–`MOV-14`) | **Documentos embebidos** (`cast`, `tech_specifications`) | Catálogo maestro proveniente de la transformación XQuery (`xml/movies.json`). |
| `playback_sessions` | 20 (`SES-001`–`SES-020`) | **Referencias manuales** (`user_id`, `movie_id`) | Telemetría de reproducción por usuario, película, país y dispositivo. |

---

## 2. Justificación de Diseño: Embebido vs. Referencia

### ¿Por qué se **embebieron** `cast` y `tech_specifications` en `media_catalog`?
- **Relación 1 a pocos con tamaño acotado:** Una película tiene un conjunto fijo y pequeño de actores principales/secundarios y especificaciones técnicas (resolución, pistas de audio, subtítulos). El documento nunca corre riesgo de acercarse al límite de **16 MB de BSON**.
- **Patrón de acceso conjunto (lectura de ficha):** Cada vez que la plataforma renderiza la vista de detalle de una película, necesita título, géneros, reparto y capacidades técnicas en la misma petición.
- **Eliminación de JOINs (resuelve Problema 2):** Al embeber estos datos, toda la ficha se recupera en **una sola operación atómica de lectura**, eliminando los `JOIN` múltiples que elevaban la latencia en el motor relacional monolítico.

### ¿Por qué se **referenciaron** `user_id` y `movie_id` en `playback_sessions`?
- **Crecimiento ilimitado (relación 1 a millones):** Un usuario puede acumular miles de sesiones de reproducción y una película popular puede registrar millones de reproducciones a lo largo del tiempo.
- **Protección contra el límite BSON y contención de escritura:** Embeber las sesiones dentro de `users` o `media_catalog` provocaría crecimiento sin cota (límite de 16 MB), reescrituras constantes del documento padre y pérdida de localidad en memoria.
- **Escalabilidad y analítica independiente:** Mantener `playback_sessions` como colección independiente con referencias (`user_id`, `movie_id`) permite escribir telemetría de alto volumen, agregar métricas mediante `$lookup` cuando se requiere enriquecer reportes y particionar horizontalmente (*Sharding*) en el Módulo 4.

### ¿Por qué `recent_searches` sí está embebido en `users`?
- Aunque el historial de búsquedas crece continuamente, aquí se aplica un **arreglo acotado** mediante `$push` + `$each` + `$slice: -5`. Esto garantiza que siempre se conserven como máximo las **últimas 5 búsquedas**, ofreciendo lectura instantánea en el perfil del usuario sin crecimiento descontrolado.

---

## 3. Operaciones MQL y Agregaciones Implementadas

- **CRUD Avanzado (`02_crud_operations.js`):**
  1. **`$elemMatch` sobre `cast`:** Contrasta una consulta tradicional (que devuelve erróneamente *Oppenheimer* junto con *The Odyssey*, pues Matt Damon es `"Support"` en *Oppenheimer* mientras otro actor es `"Lead"`) frente a `cast: { $elemMatch: { name: "Matt Damon", "role.role_type": "Lead" } }`, que evalúa ambas condiciones sobre el **mismo subdocumento** y devuelve únicamente *The Odyssey*.
  2. **Actualización controlada con `$push`, `$each` y `$slice: -5`:** Inserta 4 nuevas búsquedas en `USR-03` y recorta automáticamente el arreglo para mantener exactamente las últimas 5.
- **Aggregation Framework (`03_aggregations.js`):**
  1. **Top 5 por minutos reproducidos (`$lookup`):** Agrupa primero en `playback_sessions` (`$group` → `$sort` → `$limit: 5`) y ejecuta `$lookup` hacia `media_catalog` solo sobre los 5 documentos ganadores, reduciendo el costo del cruce.
  2. **Conteo y calificación promedio por género (`$unwind`):** Desarma el arreglo `genres` en `media_catalog`, calcula conteo y promedio redondeado a 2 decimales (`$round`), y ordena por calificación descendente.

---

## 4. Optimización con Índice Compuesto y `explain('executionStats')`

### Consulta objetivo (`04_indexation_explain.js`)
Recuperar el historial más reciente de reproducciones de un usuario filtrado por país:
```js
db.playback_sessions
  .find({ country: "MX", user_id: "USR-01" })
  .sort({ started_at: -1 })
  .explain("executionStats");
```

### Índice compuesto creado
```js
db.playback_sessions.createIndex(
  { country: 1, user_id: 1, started_at: -1 },
  { name: "idx_country_user_startedAt" }
);
```
- **Regla ESR (*Equality → Sort → Range*):** Los campos de igualdad (`country`, `user_id`) van primero y el campo de ordenamiento (`started_at: -1`) al final, permitiendo a MongoDB devolver los documentos ya ordenados directamente desde el árbol B del índice y eliminar el `SORT` en memoria.
- **Alineación arquitectónica:** Coincide con el patrón de acceso de la Shard Key zonal `{ country: 1, user_id: 'hashed' }` analizada en el Módulo 4.

### Comparativa ANTES vs. DESPUÉS (`COLLSCAN` → `IXSCAN`)

| Métrica (`executionStats`) | Antes del índice | Después del índice (`idx_country_user_startedAt`) | Mejora |
| --- | :---: | :---: | --- |
| **Plan ganador (etapas)** | `SORT -> COLLSCAN` | `FETCH -> IXSCAN` | Elimina escaneo completo y ordenamiento en memoria |
| **`nReturned`** | `3` | `3` | Mismo resultado exacto |
| **`totalKeysExamined`** | `0` | `3` | Acceso directo a las 3 claves coincidentes |
| **`totalDocsExamined`** | `20` (100% de la colección) | `3` (15% de la colección) | **85% menos documentos leídos** (escala a >99% en producción) |
| **`executionTimeMillis`** | `23 ms` | `10 ms` | **56.5% menos tiempo de ejecución** en ejecución local |
| **Etapa `SORT` en memoria** | Sí | No | El índice ya entrega los resultados ordenados por `started_at: -1` |

### Evidencia de ejecución local (`mongosh mongodb/04_indexation_explain.js`)

```text
=== OPTIMIZACIÓN CON ÍNDICE COMPUESTO Y explain('executionStats') ===

>> Índices secundarios eliminados en 'playback_sessions'.

--- ANTES DEL ÍNDICE (Sin índice compuesto) ---
Plan ganador (etapas): SORT -> COLLSCAN
nReturned:             3
totalKeysExamined:     0
totalDocsExamined:     20
executionTimeMillis:   23 ms

Detalle winningPlan:
{
  isCached: false,
  stage: 'SORT',
  sortPattern: {
    started_at: -1
  },
  memLimit: 104857600,
  type: 'simple',
  inputStage: {
    stage: 'COLLSCAN',
    filter: {
      '$and': [
        {
          country: {
            '$eq': 'MX'
          }
        },
        {
          user_id: {
            '$eq': 'USR-01'
          }
        }
      ]
    },
    nss: 'cineverse_db.playback_sessions',
    direction: 'forward'
  }
}

>> Creando índice compuesto { country: 1, user_id: 1, started_at: -1 }...
Índice creado: idx_country_user_startedAt

--- DESPUÉS DEL ÍNDICE (Con índice compuesto) ---
Plan ganador (etapas): FETCH -> IXSCAN (idx_country_user_startedAt)
nReturned:             3
totalKeysExamined:     3
totalDocsExamined:     3
executionTimeMillis:   10 ms

Detalle winningPlan:
{
  isCached: false,
  stage: 'FETCH',
  nss: 'cineverse_db.playback_sessions',
  inputStage: {
    stage: 'IXSCAN',
    nss: 'cineverse_db.playback_sessions',
    keyPattern: {
      country: 1,
      user_id: 1,
      started_at: -1
    },
    indexName: 'idx_country_user_startedAt',
    isMultiKey: false,
    multiKeyPaths: {
      country: [],
      user_id: [],
      started_at: []
    },
    isUnique: false,
    isSparse: false,
    isPartial: false,
    indexVersion: 2,
    direction: 'forward',
    indexBounds: {
      country: [
        '["MX", "MX"]'
      ],
      user_id: [
        '["USR-01", "USR-01"]'
      ],
      started_at: [
        '[MaxKey, MinKey]'
      ]
    }
  }
}

=== RESUMEN COMPARATIVO ===
Documentos examinados: 20 -> 3
Claves de índice:      0 -> 3
Etapas:                SORT -> COLLSCAN  ==>  FETCH -> IXSCAN (idx_country_user_startedAt)
```

---

## 5. Instrucciones de Reproducibilidad

Ejecutar en orden desde la raíz del proyecto (`CineverseCloud/`):

```powershell
mongosh mongodb/01_init_cineverse.js
mongosh mongodb/02_crud_operations.js
mongosh mongodb/03_aggregations.js
mongosh mongodb/04_indexation_explain.js
```

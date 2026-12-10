# Cineverse Cloud

**Ingeniería y Modelado de una Plataforma Políglota NoSQL para Streaming Multimedia y Grafo Social.**

**Cineverse Cloud** resuelve los cuatro cuellos de botella de una arquitectura relacional monolítica mediante **Persistencia Políglota NoSQL**, asignando cada carga de trabajo al motor especializado adecuado:

| Problema original | Motor / Tecnología | Solución en Cineverse Cloud | Documentación |
| :--- | :--- | :--- | :--- |
| 1. Metadatos XML heterogéneos de distribuidoras | **XML + XPath + XQuery 3.1 (BaseX)** | Consultas directas sobre árboles semiestructurados y transformación FLWOR a JSON limpio. | [xml/README.md](xml/README.md) |
| 2. Latencia por `JOIN`s múltiples en ficha y telemetría | **MongoDB (BSON + MQL)** | Catálogo con documentos embebidos (`cast`, `tech_specifications`), sesiones referenciadas (`playback_sessions`), Aggregation Framework e índice compuesto ESR (`COLLSCAN` → `IXSCAN`). | [mongodb/disenio.md](mongodb/disenio.md) |
| 3. Recomendaciones sociales recursivas lentas | **Neo4j 5 (Grafos + Cypher)** | Grafo de propiedades `cineverse_graph` con *Index-Free Adjacency*, restricciones `UNIQUE`, `MERGE`, recomendaciones colaborativas y `shortestPath()` validados con `PROFILE`. | [neo4j/disenio_grafo.md](neo4j/disenio_grafo.md) |
| 4. Límite de escalabilidad horizontal y disponibilidad | **Sharding + Replica Sets + Teorema CAP** | Shard Key zonal `{ country: 1, user_id: "hashed" }`, Replica Set de 3 nodos con `writeConcern: { w: "majority" }` y Matriz CAP (`AP-BASE` vs. `CP-ACID`). | [docs/modulo4_arquitectura_distribuida.md](docs/modulo4_arquitectura_distribuida.md) |
| 5. Integración entre motores dispares | **Python End-to-End (`pymongo` + `neo4j`)** | Script reproducible que lee una película del XML, la inserta en MongoDB, sincroniza nodos/relaciones en Neo4j y muestra recomendaciones sociales en vivo. | [integration/README.md](integration/README.md) |

---

## Arquitectura Políglota

```mermaid
flowchart LR
    XML["xml/syndication_feed.xml\n(15 películas XML)"]
    XPATH["XPath\n(xpath1.xq, xpath2.xq)"]
    XQUERY["XQuery FLWOR\n(xquery.xq)\nrating > 7.5"]
    JSON["xml/movies.json\n(10 películas limpias)"]
    MONGO[("MongoDB\ncineverse_db\nusers | media_catalog |\nplayback_sessions")]
    NEO[("Neo4j 5\ncineverse_graph\n(:User) (:Movie)\n(:Person) (:Genre)")]
    SCRIPT["integration/sync_and_recommend.py\n(Flujo End-to-End Python)"]

    XML --> XPATH
    XML --> XQUERY --> JSON --> MONGO
    XML --> SCRIPT
    SCRIPT -- "1. Upsert media_catalog" --> MONGO
    SCRIPT -- "2. MERGE grafo + Recomendación" --> NEO
```

---

## Estructura del Repositorio

```text
CineverseCloud/
├── README.md                                 # Índice maestro, reproducibilidad y guion de demo
├── .gitignore                                # Protege credenciales (.env) y archivos locales
├── docs/
│   ├── Especificacion_Proyecto_BD.pdf        # Especificación oficial del proyecto
│   └── modulo4_arquitectura_distribuida.md   # Módulo 4: Sharding, Replica Sets y Teorema CAP
├── xml/                                      # Módulo 1: XML, XPath y XQuery
│   ├── syndication_feed.xml                  # Catálogo fuente (15 películas)
│   ├── xpath1.xq                             # Películas 4K-HDR con audio es-MX
│   ├── xpath2.xq                             # Directores premiados en Sci-Fi
│   ├── xquery.xq                             # FLWOR (rating > 7.5) -> movies.json
│   ├── movies.json                           # Salida JSON (10 películas)
│   └── README.md                             # Instrucciones BaseX y resultados verificados
├── mongodb/                                  # Módulo 2: MongoDB y MQL
│   ├── 01_init_cineverse.js                  # Inicialización (users, media_catalog, playback_sessions)
│   ├── 02_crud_operations.js                 # $elemMatch y $push/$each/$slice
│   ├── 03_aggregations.js                    # Pipelines $lookup y $unwind
│   ├── 04_indexation_explain.js              # Índice ESR y explain('executionStats')
│   └── disenio.md                            # Embebido vs. referencia + evidencia COLLSCAN -> IXSCAN
├── neo4j/                                    # Módulo 3: Neo4j y Cypher
│   ├── 01_init_graph.cypher                  # DDL/DML idempotente (CONSTRAINT + MERGE)
│   ├── 02_queries_profile.cypher             # Recomendación colaborativa + shortestPath() con PROFILE
│   └── disenio_grafo.md                      # Modelo de grafo + salidas completas de PROFILE
└── integration/                              # Módulo 5: Script Integrador End-to-End
    ├── sync_and_recommend.py                 # Flujo XML -> MongoDB -> Neo4j -> Consola
    ├── requirements.txt                      # pymongo, neo4j, python-dotenv
    ├── .env.example                          # Plantilla de variables de entorno (sin secretos)
    └── README.md                             # Configuración y salida verificada
```

---

## Requisitos Previos

- **BaseX** (motor XPath / XQuery 3.1) — para el Módulo 1
- **MongoDB Community Server** + **`mongosh`** (o MongoDB Atlas) — para los Módulos 2 y 5
- **Docker Desktop** (o Neo4j Desktop / AuraDB Free) — para los Módulos 3 y 5
- **Python 3.10+** — para el Módulo 5

---

## Guía de Reproducción Paso a Paso

Ejecuta todos los comandos desde la raíz del repositorio (`CineverseCloud/`).

### Módulo 1 — XML, XPath y XQuery (BaseX)
```powershell
basex -i xml/syndication_feed.xml xml/xpath1.xq
basex -i xml/syndication_feed.xml xml/xpath2.xq
basex -i xml/syndication_feed.xml xml/xquery.xq
```
Detalle y resultados: [xml/README.md](xml/README.md).

### Módulo 2 — MongoDB y MQL (`cineverse_db`)
```powershell
mongosh mongodb/01_init_cineverse.js
mongosh mongodb/02_crud_operations.js
mongosh mongodb/03_aggregations.js
mongosh mongodb/04_indexation_explain.js
```
Diseño y evidencia de `explain('executionStats')` (`COLLSCAN` → `IXSCAN`, 20 → 3 documentos examinados): [mongodb/disenio.md](mongodb/disenio.md).

### Módulo 3 — Neo4j y Cypher (`cineverse_graph`)
1. Levantar Neo4j 5 en Docker (si no está iniciado):
   ```powershell
   docker run -d --name cineverse-neo4j `
     -p 7474:7474 -p 7687:7687 `
     -e NEO4J_AUTH=neo4j/cineverse123 `
     neo4j:5
   ```
   *(Si el contenedor ya existe y está detenido: `docker start cineverse-neo4j`.)*
2. Cargar restricciones `UNIQUE` y nodos/relaciones con `MERGE`:
   ```powershell
   Get-Content -Raw -Encoding UTF8 neo4j/01_init_graph.cypher | docker exec -i cineverse-neo4j cypher-shell -u neo4j -p cineverse123
   ```
3. Ejecutar consultas de recomendación colaborativa y `shortestPath()` con `PROFILE`:
   ```powershell
   Get-Content -Raw -Encoding UTF8 neo4j/02_queries_profile.cypher | docker exec -i cineverse-neo4j cypher-shell -u neo4j -p cineverse123 --format verbose
   ```
4. *(Opcional)* Abrir **Neo4j Browser** en `http://localhost:7474` (`neo4j` / `cineverse123`) para inspeccionar visualmente el grafo y los árboles de `PROFILE`.

Diseño y salidas completas de `PROFILE`: [neo4j/disenio_grafo.md](neo4j/disenio_grafo.md).

### Módulo 4 — Arquitectura Distribuida (Sharding, Replica Sets y CAP)
Documento de análisis técnico completo con diagramas Mermaid y matrices comparativas:
- [docs/modulo4_arquitectura_distribuida.md](docs/modulo4_arquitectura_distribuida.md)

### Módulo 5 — Script Integrador End-to-End (Python)
1. Configurar credenciales locales a partir de la plantilla y instalar dependencias:
   ```powershell
   Copy-Item integration/.env.example integration/.env
   python -m pip install -r integration/requirements.txt
   ```
2. Ejecutar el flujo completo (`MOV-11` *Barbie* desde XML → MongoDB → Neo4j → Recomendaciones para `USR-01`):
   ```powershell
   python integration/sync_and_recommend.py
   ```
Detalle y parámetros CLI: [integration/README.md](integration/README.md).

---

## Guion Sugerido de Demostración en Vivo (5 minutos)

1. **Min 0:00 – 1:00 | Contexto y Persistencia Políglota:**
   Presentar los 4 problemas del modelo relacional monolítico y explicar con el diagrama superior por qué cada dominio usa un motor especializado (XML/XQuery, MongoDB, Neo4j).
2. **Min 1:00 – 2:00 | Módulo 1 (Datos Semiestructurados):**
   Mostrar [xml/syndication_feed.xml](xml/syndication_feed.xml) (estructuras opcionales como `<subtitles>` y atributos `@awards`), explicar la cláusula FLWOR de [xml/xquery.xq](xml/xquery.xq) y su salida limpia [xml/movies.json](xml/movies.json).
3. **Min 2:00 – 3:00 | Módulo 2 (MongoDB y Optimización):**
   Justificar brevemente embebido vs. referencia en [mongodb/disenio.md](mongodb/disenio.md) y ejecutar en vivo `mongosh mongodb/04_indexation_explain.js` destacando el cambio de `SORT -> COLLSCAN` (20 docs) a `FETCH -> IXSCAN` (3 docs).
4. **Min 3:00 – 4:00 | Módulos 3 y 4 (Grafo Neo4j + Arquitectura Distribuida):**
   Mostrar el grafo en Neo4j Browser (`http://localhost:7474`), ejecutar la recomendación colaborativa con `PROFILE` (destacando `NodeUniqueIndexSeek` y *db hits*), y resumir de [docs/modulo4_arquitectura_distribuida.md](docs/modulo4_arquitectura_distribuida.md) la Shard Key `{ country: 1, user_id: "hashed" }`, el Replica Set (`w: "majority"`) y la Matriz CAP (`AP-BASE` vs. `CP-ACID`).
5. **Min 4:00 – 5:00 | Módulo 5 (Integración End-to-End en Vivo):**
   Ejecutar `python integration/sync_and_recommend.py` y mostrar en consola cómo `MOV-11` (*Barbie*) se lee del XML, ingresa a `media_catalog` en MongoDB (`10 → 11` películas), se enlaza en `cineverse_graph` (Neo4j) y aparece al instante en las recomendaciones sociales de `USR-01`.

# Cineverse Cloud

**Plataforma Políglota NoSQL para Streaming Multimedia y Grafo Social.**

**Cineverse Cloud** es un proyecto de ingeniería y modelado de bases de datos que resuelve las limitaciones de una arquitectura relacional monolítica mediante **Persistencia Políglota NoSQL**, asignando cada carga de trabajo al motor especializado óptimo y unificándolos en un flujo funcional de extremo a extremo.

---

## Visión General de la Solución

| Módulo | Desafío Resuelto | Motor / Tecnología | Implementación en Cineverse Cloud |
| :---: | :--- | :--- | :--- |
| **1** | Metadatos XML heterogéneos de distribuidoras | **XML + XPath + XQuery 3.1 (BaseX)** | Consultas directas sobre árboles semiestructurados y transformación FLWOR hacia catálogo JSON depurado. |
| **2** | Latencia por `JOIN`s múltiples en ficha y telemetría | **MongoDB (BSON + MQL)** | Catálogo con documentos embebidos (`cast`, `tech_specifications`), sesiones referenciadas (`playback_sessions`), agregaciones e índice compuesto ESR (`COLLSCAN` → `IXSCAN`). |
| **3** | Recomendaciones sociales recursivas lentas | **Neo4j 5 (Grafos + Cypher)** | Grafo de propiedades `cineverse_graph` con restricciones `UNIQUE`, carga idempotente (`MERGE`), recomendaciones colaborativas y `shortestPath()` auditados con `PROFILE`. |
| **4** | Límite vertical y punto único de fallo | **Sharding + Replica Sets + CAP** | Diseño de Shard Key zonal `{ country: 1, user_id: "hashed" }`, Replica Set de 3 nodos con `writeConcern: { w: "majority" }` y Matriz CAP (`AP-BASE` vs. `CP-ACID`). |
| **5** | Interoperabilidad entre motores distintos | **Python End-to-End (`pymongo` + `neo4j`)** | Script reproducible que ingesta una película desde XML (`MOV-11` *Barbie*), la sincroniza en MongoDB y Neo4j, y genera recomendaciones sociales en vivo. |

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
├── README.md                              # Información general del proyecto y guía de ejecución
├── .gitignore                             # Protege credenciales (.env), archivos temporales y entorno local
├── docs/                                  # Especificación oficial (.pdf) y documentación técnica (.docx)
├── xml/                                   # Módulo 1: XML, XPath y XQuery (BaseX)
│   ├── syndication_feed.xml               # Catálogo fuente semiestructurado (15 películas, 9 distribuidoras)
│   ├── xpath1.xq                          # Consulta XPath: títulos 4K-HDR con audio es-MX
│   ├── xpath2.xq                          # Consulta XPath: directores premiados en Sci-Fi
│   ├── xquery.xq                          # Transformación FLWOR (rating > 7.5) -> movies.json
│   └── movies.json                        # Salida JSON limpia (10 películas)
├── mongodb/                               # Módulo 2: MongoDB y MQL (cineverse_db)
│   ├── 01_init_cineverse.js               # Inicialización de users, media_catalog y playback_sessions
│   ├── 02_crud_operations.js              # Operaciones $elemMatch y $push/$each/$slice
│   ├── 03_aggregations.js                 # Pipelines de agregación ($lookup y $unwind)
│   └── 04_indexation_explain.js           # Índice compuesto ESR y comparativa explain('executionStats')
├── neo4j/                                 # Módulo 3: Neo4j 5 y Cypher (cineverse_graph)
│   ├── 01_init_graph.cypher               # Restricciones UNIQUE y carga idempotente con MERGE
│   └── 02_queries_profile.cypher          # Recomendación colaborativa y shortestPath() con PROFILE
└── integration/                           # Módulo 5: Integración Políglota End-to-End (Python)
    ├── sync_and_recommend.py              # Flujo automatizado XML -> MongoDB -> Neo4j -> Consola
    ├── requirements.txt                   # Dependencias: pymongo, neo4j, python-dotenv
    └── .env.example                       # Plantilla de variables de entorno (sin secretos)
```

---

## Requisitos Previos

- **BaseX** (motor XPath / XQuery 3.1) — Módulo 1
- **MongoDB Community Server** + **`mongosh`** (o MongoDB Atlas) — Módulos 2 y 5
- **Docker Desktop** (o Neo4j Desktop / AuraDB Free) — Módulos 3 y 5
- **Python 3.10+** — Módulo 5

---

## Guía de Ejecución Paso a Paso

Ejecuta todos los comandos desde la raíz del repositorio (`CineverseCloud/`).

### Módulo 1 — Datos Semiestructurados (XML, XPath y XQuery con BaseX)

```powershell
# Consulta XPath 1: títulos en 4K-HDR con audio es-MX
basex -i xml/syndication_feed.xml xml/xpath1.xq

# Consulta XPath 2: directores premiados (@awards) en género Sci-Fi
basex -i xml/syndication_feed.xml xml/xpath2.xq

# Transformación XQuery FLWOR (rating > 7.5) -> genera xml/movies.json
basex -i xml/syndication_feed.xml xml/xquery.xq
```

> También pueden ejecutarse directamente desde **BaseX GUI** cargando `xml/syndication_feed.xml` como contexto.

### Módulo 2 — Base de Datos Documental (MongoDB y MQL)

Asegúrate de tener el servicio de MongoDB activo y ejecuta los scripts en orden:

```powershell
# 1. Inicializar cineverse_db (10 usuarios, 10 películas desde movies.json y 20 sesiones)
mongosh mongodb/01_init_cineverse.js

# 2. Operaciones CRUD avanzadas ($elemMatch y $push/$each/$slice: -5)
mongosh mongodb/02_crud_operations.js

# 3. Pipelines del Aggregation Framework ($lookup Top 5 y $unwind por género)
mongosh mongodb/03_aggregations.js

# 4. Índice compuesto ESR y comparativa explain('executionStats') (COLLSCAN -> IXSCAN)
mongosh mongodb/04_indexation_explain.js
```

### Módulo 3 — Base de Datos de Grafos (Neo4j 5 y Cypher)

1. **Crear e iniciar el contenedor de Neo4j 5 en Docker:**
   ```powershell
   docker run -d --name cineverse-neo4j `
     -p 7474:7474 -p 7687:7687 `
     -e NEO4J_AUTH=neo4j/cineverse123 `
     neo4j:5
   ```
   *(Si el contenedor ya fue creado anteriormente y está detenido, inícialo con `docker start cineverse-neo4j`.)*

2. **Cargar restricciones `UNIQUE` y poblar el grafo de forma idempotente:**
   ```powershell
   Get-Content -Raw -Encoding UTF8 neo4j/01_init_graph.cypher | docker exec -i cineverse-neo4j cypher-shell -u neo4j -p cineverse123
   ```

3. **Ejecutar consultas de recomendación colaborativa y `shortestPath()` con `PROFILE`:**
   ```powershell
   Get-Content -Raw -Encoding UTF8 neo4j/02_queries_profile.cypher | docker exec -i cineverse-neo4j cypher-shell -u neo4j -p cineverse123 --format verbose
   ```

4. **Exploración visual (opcional):** abrir **Neo4j Browser** en `http://localhost:7474` con usuario `neo4j` y contraseña `cineverse123`.

### Módulo 4 — Arquitectura Distribuida (Sharding, Replica Sets y Teorema CAP)

El análisis arquitectónico completo se encuentra en la documentación técnica ubicada en la carpeta `docs/` y cubre:
- **Sharding Zonal:** selección de `{ country: 1, user_id: "hashed" }` sobre `playback_sessions` frente a claves monótonas para eliminar *Write Hotspots* y habilitar consultas dirigidas.
- **Alta Disponibilidad:** Replica Set de 3 nodos (quórum 2 de 3) con `writeConcern: { w: "majority" }`, replicación por `oplog` y elección automática (*failover* estilo Raft).
- **Teorema CAP:** diferenciación por dominio entre entretenimiento (`AP / BASE` para catálogo, reproducción y recomendaciones) y finanzas/licencias (`CP / ACID`).

### Módulo 5 — Script Integrador End-to-End (Python)

1. **Configurar variables de entorno e instalar dependencias:**
   ```powershell
   Copy-Item integration/.env.example integration/.env
   python -m pip install -r integration/requirements.txt
   ```
   *(Edita `integration/.env` si utilizas credenciales o instancias remotas como MongoDB Atlas o Neo4j AuraDB.)*

2. **Ejecutar el flujo por defecto (`MOV-11` *Barbie* → MongoDB → Neo4j → Recomendaciones para `USR-01`):**
   ```powershell
   python integration/sync_and_recommend.py
   ```

3. **Ejecución parametrizada (opcional):**
   ```powershell
   python integration/sync_and_recommend.py --movie-id MOV-12 --user-id USR-01 --friend-id USR-05 --score 4
   ```
   Parámetros soportados: `--movie-id`, `--user-id`, `--friend-id`, `--score` (`1`–`5`) y `--xml-path`.

---

## Resultados Verificados

| Módulo | Verificación Clave |
| :--- | :--- |
| **Módulo 1 (XML / BaseX)** | `xpath1.xq` devuelve 5 títulos `4K-HDR` + `es-MX`; `xpath2.xq` devuelve *James Cameron* y *Christopher Nolan*; `xquery.xq` genera `xml/movies.json` con 10 películas (`rating > 7.5`). |
| **Módulo 2 (MongoDB)** | Índice compuesto `{ country: 1, user_id: 1, started_at: -1 }` cambia el plan de `SORT -> COLLSCAN` (20 documentos, `23 ms`) a `FETCH -> IXSCAN` (3 documentos, `10 ms`). |
| **Módulo 3 (Neo4j 5)** | Grafo con 41 nodos y 92 relaciones; recomendación colaborativa resuelta en `126 DB Hits` y `shortestPath()` en `34 DB Hits` entrando vía `NodeUniqueIndexSeek`. |
| **Módulo 5 (Python)** | `MOV-11` (*Barbie*) se lee del XML, incrementa `media_catalog` (`10 → 11`), se enlaza en Neo4j con `MERGE` idempotente y aparece al instante en las recomendaciones de `USR-01`. |

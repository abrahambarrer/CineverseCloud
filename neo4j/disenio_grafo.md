# Módulo 3: Base de Datos Orientada a Grafos — Neo4j y Cypher (`cineverse_graph`)

## 1. Modelo del Grafo de Propiedades

El grafo **`cineverse_graph`** modela la red social, el catálogo y las interacciones de consumo de **Cineverse Cloud**, reutilizando los mismos identificadores (`USR-01`–`USR-10` y `MOV-01`–`MOV-14`) definidos en MongoDB (`cineverse_db`) y en `xml/movies.json` para garantizar la interoperabilidad políglota en el Módulo 5.

> *Nota operativa:* En Neo4j 5 Community Edition (Docker) solo existe una base de datos activa por defecto (`neo4j`). El esquema lógico implementado corresponde a `cineverse_graph`.

```mermaid
graph LR
    U1(("(:User)\nid, username,\ncountry, plan"))
    U2(("(:User)\nid, username,\ncountry, plan"))
    M(("(:Movie)\nid, title, year,\nrating, distributor"))
    P(("(:Person)\nname, awards"))
    G(("(:Genre)\nname"))

    U1 -- "[:FOLLOWS {since}]" --> U2
    U1 -- "[:WATCHED {minutes_watched, completed}]" --> M
    U2 -- "[:RATED {score, rated_at}]" --> M
    P -- "[:DIRECTED]" --> M
    M -- "[:IN_GENRE]" --> G
```

### Resumen de Nodos, Restricciones y Relaciones Cargadas (`01_init_graph.cypher`)

| Elemento | Etiqueta / Tipo | Cantidad | Restricción / Propiedades clave |
| :--- | :--- | :---: | :--- |
| **Nodo** | `(:User)` | **10** | `CONSTRAINT user_id_unique` (`id`), `username`, `country`, `plan` |
| **Nodo** | `(:Movie)` | **10** | `CONSTRAINT movie_id_unique` (`id`), `title`, `year`, `rating`, `distributor` |
| **Nodo** | `(:Person)` | **8** | `CONSTRAINT person_name_unique` (`name`), `awards` |
| **Nodo** | `(:Genre)` | **13** | `CONSTRAINT genre_name_unique` (`name`) |
| **Relación** | `[:FOLLOWS]` | **18** | `{ since: date }` — red social dirigida entre usuarios |
| **Relación** | `[:WATCHED]` | **21** | `{ minutes_watched, completed }` — alineado con `playback_sessions` de MongoDB |
| **Relación** | `[:RATED]` | **19** | `{ score (1–5), rated_at: date }` — calificaciones explícitas de usuarios |
| **Relación** | `[:DIRECTED]` | **10** | Conecta directores `(:Person)` con sus películas `(:Movie)` |
| **Relación** | `[:IN_GENRE]` | **24** | Clasifica cada `(:Movie)` en sus nodos `(:Genre)` |

---

## 2. Justificación Arquitectónica (Resolución del Problema 3)

- **Adyacencia Libre de Índices (*Index-Free Adjacency*):** En una base relacional SQL, las recomendaciones colaborativas (`Usuario -> Amigo -> Calificación -> Película -> NOT Visto`) y los caminos de longitud variable (`shortestPath`) exigen múltiples `JOIN`s o CTEs recursivas cuyo costo crece con el tamaño global de las tablas. En Neo4j, cada nodo mantiene punteros físicos directos a sus relaciones incidentes: recorrer vecinos toma tiempo proporcional al **grado local del nodo**, no al total de registros de la base de datos.
- **Restricciones de unicidad como punto de entrada rápido:** Las 4 restricciones `CREATE CONSTRAINT ... IS UNIQUE` garantizan integridad de entidad y crean automáticamente índices únicos que permiten al planificador de Neo4j entrar directamente por `NodeUniqueIndexSeek` (solo **2 DB Hits** por nodo inicial).
- **Idempotencia total (`MERGE`):** Todo el script `01_init_graph.cypher` utiliza `CREATE CONSTRAINT ... IF NOT EXISTS` y `MERGE`, por lo que puede re-ejecutarse repetidamente sin crear duplicados (verificado con doble ejecución consecutiva).

---

## 3. Instrucciones de Reproducibilidad (Docker Desktop)

### 1. Levantar Neo4j 5 en Docker
```powershell
docker run -d --name cineverse-neo4j `
  -p 7474:7474 -p 7687:7687 `
  -e NEO4J_AUTH=neo4j/cineverse123 `
  neo4j:5
```

### 2. Cargar restricciones y datos (`01_init_graph.cypher`)
Desde la raíz del proyecto (`CineverseCloud/`):
```powershell
Get-Content -Raw -Encoding UTF8 neo4j/01_init_graph.cypher | docker exec -i cineverse-neo4j cypher-shell -u neo4j -p cineverse123
```

### 3. Ejecutar las consultas con `PROFILE` (`02_queries_profile.cypher`)
```powershell
Get-Content -Raw -Encoding UTF8 neo4j/02_queries_profile.cypher | docker exec -i cineverse-neo4j cypher-shell -u neo4j -p cineverse123 --format verbose
```

### 4. Exploración visual en Neo4j Browser (opcional para capturas)
1. Abrir `http://localhost:7474` en el navegador.
2. Iniciar sesión con usuario `neo4j` y contraseña `cineverse123`.
3. Ejecutar las consultas de `neo4j/02_queries_profile.cypher` y seleccionar la pestaña **Plan** para visualizar el árbol de operadores y sus *db hits*.

---

## 4. Evidencias de Ejecución y Análisis de `PROFILE`

### Consulta 1: Recomendación Social Colaborativa

**Objetivo:** Recomendar a `USR-01` (*Anita*) películas calificadas con `score >= 4` por usuarios a los que sigue (`USR-03`, `USR-05`, `USR-06`) y que aún no haya visto.

**Validación de reglas de negocio:**
- Excluye `MOV-07` (*Inception*) y `MOV-14` (*Whiplash*) porque `USR-01` ya tiene relación `[:WATCHED]` hacia ellas.
- Excluye `MOV-06` (*The Butterfly Effect*) porque `USR-06` la calificó con `score = 3` (`< 4`).
- Prioriza `MOV-10` (*Oppenheimer*) al ser recomendada por **2 amigos** (`ferchoso` con 5 y `renecito` con 4, promedio `4.5`).

**Salida real de `PROFILE` (`Neo4j 5.26.35` — `cypher-shell --format verbose`):**

```text
+-------------------------------------------------------------------------------------------------+
| movie_id | title         | avg_friend_score | recommended_by_friends | friends                  |
+-------------------------------------------------------------------------------------------------+
| "MOV-10" | "Oppenheimer" | 4.5              | 2                      | ["renecito", "ferchoso"] |
| "MOV-08" | "Parasite"    | 5.0              | 1                      | ["josuertareas"]         |
| "MOV-03" | "Toy Story"   | 4.0              | 1                      | ["renecito"]             |
+-------------------------------------------------------------------------------------------------+

+-------------------------------------------------------------------------------------------------+
| Plan      | Statement   | Version | Planner | Runtime   | Time | DbHits | Rows | Memory (Bytes) |
+-------------------------------------------------------------------------------------------------+
| "PROFILE" | "READ_ONLY" | "5"     | "COST"  | "SLOTTED" | 379  | 126    | 3    | 5840           |
+-------------------------------------------------------------------------------------------------+

+----------------------+----+------------------------------------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+----------------------------------------------------+
| Operator             | Id | Details                                                                                              | Estimated Rows | Rows | DB Hits | Memory (Bytes) | Page Cache Hits/Misses | Ordered by                                         |
+----------------------+----+------------------------------------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+----------------------------------------------------+
| +ProduceResults      |  0 | movie_id, title, avg_friend_score, recommended_by_friends, friends                                   |              0 |    3 |       0 |              0 |                    0/0 |                                                    |
| +Sort                |  1 | recommended_by_friends DESC, avg_friend_score DESC                                                   |              0 |    3 |       0 |           2768 |                    0/0 | recommended_by_friends DESC, avg_friend_score DESC |
| +Projection          |  2 | round(anon_2, $autoint_2) AS avg_friend_score                                                        |              0 |    3 |       0 |                |                    0/0 |                                                    |
| +EagerAggregation    |  3 | cache[m.id] AS movie_id, cache[m.title] AS title, collect(DISTINCT amigo.username) AS friends, ...   |              0 |    3 |       8 |           3776 |                    0/0 |                                                    |
| +CacheProperties     |  4 | cache[m.id], cache[m.title]                                                                          |              0 |    4 |       8 |                |                    0/0 |                                                    |
| +AntiSemiApply       |  5 |                                                                                                      |              0 |    4 |       0 |                |                    0/0 |                                                    |
| |\                   |    |                                                                                                      |                |      |         |                |                        |                                                    |
| | +Expand(Into)      |  6 | (u)-[anon_1:WATCHED]->(m)                                                                            |              0 |    0 |      49 |            904 |                    0/0 |                                                    |
| | +Argument          |  7 | u, m                                                                                                 |              0 |    6 |       0 |                |                    0/0 |                                                    |
| +Filter              |  8 | cache[r.score] >= $autoint_1 AND m:Movie                                                             |              0 |    6 |      13 |                |                    0/0 |                                                    |
| +Expand(All)         |  9 | (amigo)-[r:RATED]->(m)                                                                               |              0 |    7 |      31 |                |                    0/0 |                                                    |
| +Filter              | 10 | amigo:User                                                                                           |              0 |    3 |       3 |                |                    0/0 |                                                    |
| +Expand(All)         | 11 | (u)-[anon_0:FOLLOWS]->(amigo)                                                                        |              0 |    3 |      12 |                |                    0/0 |                                                    |
| +NodeUniqueIndexSeek | 12 | UNIQUE u:User(id) WHERE id = $autostring_0                                                           |              0 |    1 |       2 |                |                    0/0 |                                                    |
+----------------------+----+------------------------------------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+----------------------------------------------------+

Total database accesses: 126, total allocated memory: 5840
```

**Interpretación del plan:**
1. **`NodeUniqueIndexSeek` (2 DB Hits):** ubica inmediatamente a `USR-01` usando la restricción `user_id_unique`, sin escanear todos los usuarios.
2. **`Expand(All)` + `Filter`:** salta por punteros directos a los 3 amigos (`:FOLLOWS`) y sus 7 calificaciones (`:RATED`), filtrando las 6 con `score >= 4`.
3. **`AntiSemiApply` + `Expand(Into)`:** verifica la ausencia de `(u)-[:WATCHED]->(m)` directamente entre los dos nodos ya vinculados, descartando `MOV-07` y `MOV-14` y dejando las 4 recomendaciones válidas agrupadas en **3 películas** con solo **126 DB Hits** y **5.8 KB** de memoria.

---

### Consulta 2A: Camino Mínimo con `shortestPath()` — Usuario a Película

**Objetivo:** Encontrar la ruta de menor longitud entre `USR-01` (*Anita*) y `MOV-01` (*The Exorcist*), título que ni ella ni sus amigos directos han visto.

**Salida real de `PROFILE`:**

```text
+-------------------------------------------------------------------------------------------------+
| path_nodes                                             | path_relations                  | hops |
+-------------------------------------------------------------------------------------------------+
| ["Anita", "pedro_el_pelicano", "cayu", "The Exorcist"] | ["FOLLOWS", "FOLLOWS", "RATED"] | 3    |
+-------------------------------------------------------------------------------------------------+

+-------------------------------------------------------------------------------------------------+
| Plan      | Statement   | Version | Planner | Runtime   | Time | DbHits | Rows | Memory (Bytes) |
+-------------------------------------------------------------------------------------------------+
| "PROFILE" | "READ_ONLY" | "5"     | "COST"  | "SLOTTED" | 179  | 34     | 1    | 3040           |
+-------------------------------------------------------------------------------------------------+

+------------------------+----+----------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+
| Operator               | Id | Details                                                                    | Estimated Rows | Rows | DB Hits | Memory (Bytes) | Page Cache Hits/Misses |
+------------------------+----+----------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+
| +ProduceResults        |  0 | path_nodes, path_relations, hops                                           |              0 |    1 |       0 |              0 |                    0/0 |
| +Projection            |  1 | [n IN nodes(p) | coalesce(n.username, n.title, n.name)] AS path_nodes, ... |              0 |    1 |       5 |                |                    0/0 |
| +ShortestPath          |  2 | p = (u)-[anon_0*..6]-(m)                                                   |              0 |    1 |      25 |           2976 |                    0/0 |
| +CartesianProduct      |  3 |                                                                            |              0 |    1 |       0 |                |                    0/0 |
| |\                     |    |                                                                            |                |      |         |                |                        |
| | +NodeUniqueIndexSeek |  4 | UNIQUE m:Movie(id) WHERE id = $autostring_1                                |              0 |    1 |       2 |                |                    0/0 |
| +NodeUniqueIndexSeek   |  5 | UNIQUE u:User(id) WHERE id = $autostring_0                                 |              0 |    1 |       2 |                |                    0/0 |
+------------------------+----+----------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+

Total database accesses: 34, total allocated memory: 3040
```

---

### Consulta 2B: Camino Mínimo con `shortestPath()` — Entre Dos Usuarios

**Objetivo:** Calcular los grados de separación social dirigidos (`[:FOLLOWS]`) entre `USR-01` (*Anita*) y `USR-10` (*miguelito*).

**Salida real de `PROFILE`:**

```text
+-----------------------------------------------------------------------------------------------------------------+
| social_path                                                                             | degrees_of_separation |
+-----------------------------------------------------------------------------------------------------------------+
| ["USR-01 (Anita)", "USR-06 (renecito)", "USR-08 (maxvanderlind)", "USR-10 (miguelito)"] | 3                     |
+-----------------------------------------------------------------------------------------------------------------+

+-------------------------------------------------------------------------------------------------+
| Plan      | Statement   | Version | Planner | Runtime   | Time | DbHits | Rows | Memory (Bytes) |
+-------------------------------------------------------------------------------------------------+
| "PROFILE" | "READ_ONLY" | "5"     | "COST"  | "SLOTTED" | 133  | 34     | 1    | 3040           |
+-------------------------------------------------------------------------------------------------+

+------------------------+----+-----------------------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+
| Operator               | Id | Details                                                                                 | Estimated Rows | Rows | DB Hits | Memory (Bytes) | Page Cache Hits/Misses |
+------------------------+----+-----------------------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+
| +ProduceResults        |  0 | social_path, degrees_of_separation                                                      |              0 |    1 |       0 |              0 |                    0/0 |
| +Projection            |  1 | [n IN nodes(p) | ((n.id + $autostring_2) + n.username) + $autostring_3] AS social_path, |              0 |    1 |       8 |                |                    0/0 |
| +ShortestPath          |  2 | p = (u1)-[anon_0:FOLLOWS*..6]->(u2)                                                     |              0 |    1 |      22 |           2976 |                    0/0 |
| +CartesianProduct      |  3 |                                                                                         |              0 |    1 |       0 |                |                    0/0 |
| |\                     |    |                                                                                         |                |      |         |                |                        |
| | +NodeUniqueIndexSeek |  4 | UNIQUE u2:User(id) WHERE id = $autostring_1                                             |              0 |    1 |       2 |                |                    0/0 |
| +NodeUniqueIndexSeek   |  5 | UNIQUE u1:User(id) WHERE id = $autostring_0                                             |              0 |    1 |       2 |                |                    0/0 |
+------------------------+----+-----------------------------------------------------------------------------------------+----------------+------+---------+----------------+------------------------+

Total database accesses: 34, total allocated memory: 3040
```

**Interpretación de las consultas `shortestPath()`:**
En ambos casos, Neo4j localiza los dos extremos mediante `NodeUniqueIndexSeek` (2 DB Hits cada uno) y ejecuta una búsqueda bidireccional por anchura (`ShortestPath`) consumiendo únicamente **34 DB Hits** totales y **3 KB** de memoria, frente a la explosión combinatoria de una consulta recursiva SQL.

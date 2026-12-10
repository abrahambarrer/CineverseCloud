# Módulo 5: Integración Funcional End-to-End (`XML → MongoDB → Neo4j`)

Este módulo unifica los tres motores de **Persistencia Políglota** de **Cineverse Cloud** en un solo flujo reproducible en Python:

1. **XML (`xml/syndication_feed.xml`):** lee y parsea una película del catálogo fuente de distribuidoras (por defecto `MOV-11` *Barbie*, que fue excluida de `movies.json` al tener `rating = 6.8 <= 7.5`, permitiendo demostrar en vivo la ingesta de un título nuevo).
2. **MongoDB (`cineverse_db.media_catalog`):** transforma el nodo XML al esquema documental estándar y ejecuta `replace_one({"_id": movie_id}, doc, upsert=True)` de forma idempotente.
3. **Neo4j (`cineverse_graph`):** ejecuta `MERGE` para la película `(:Movie)`, su director `(:Person)-[:DIRECTED]->(:Movie)`, sus géneros `(:Movie)-[:IN_GENRE]->(:Genre)` y registra la interacción `[:WATCHED]` + `[:RATED {score}]` de un amigo seguido por `USR-01`.
4. **Recomendación Social en Consola:** consulta el grafo social para `USR-01` (películas calificadas con `score >= 4` por amigos que sigue y aún no ha visto) e imprime la tabla actualizada en vivo.

---

## 1. Requisitos Previos

- **Python 3.10+**
- **MongoDB** en ejecución (`cineverse_db` inicializada con `mongosh mongodb/01_init_cineverse.js`)
- **Neo4j 5** en ejecución (contenedor Docker `cineverse-neo4j` o AuraDB, inicializado con `neo4j/01_init_graph.cypher`)

---

## 2. Configuración e Instalación

1. Crear el archivo de credenciales local a partir de la plantilla (el archivo `.env` está protegido por `.gitignore`):
   ```powershell
   Copy-Item integration/.env.example integration/.env
   ```
   *(Ajusta `MONGO_URI`, `NEO4J_URI`, `NEO4J_USER` y `NEO4J_PASSWORD` en `integration/.env` si usas MongoDB Atlas o Neo4j AuraDB).*

2. Instalar las dependencias Python:
   ```powershell
   python -m pip install -r integration/requirements.txt
   ```

---

## 3. Ejecución

### Ejecución por defecto (`MOV-11` *Barbie*, usuario `USR-01`, amigo `USR-03`, calificación `5`)
Desde la raíz del repositorio (`CineverseCloud/`):
```powershell
python integration/sync_and_recommend.py
```

### Ejecución parametrizada (ej. otra película del XML)
```powershell
python integration/sync_and_recommend.py --movie-id MOV-12 --user-id USR-01 --friend-id USR-05 --score 4
```

Opciones disponibles:
- `--movie-id`: ID de la película en `xml/syndication_feed.xml` (por defecto `MOV-11`).
- `--user-id`: ID del usuario para el que se calculan recomendaciones (por defecto `USR-01`).
- `--friend-id`: ID del amigo que califica la nueva película en Neo4j (por defecto `USR-03`).
- `--score`: Calificación `1`–`5` (por defecto `5`).
- `--xml-path`: Ruta alternativa al archivo XML fuente.

---

## 4. Salida Real Verificada

```text
========================================================================
  CINEVERSE CLOUD — FLUJO INTEGRADOR END-TO-END (XML -> MongoDB -> Neo4j)
========================================================================

[1/4] Leyendo película 'MOV-11' desde syndication_feed.xml...
      -> Encontrada: Barbie (2023) | Director: Greta Gerwig | Rating XML: 6.8 | Géneros: Adventure, Comedy, Fantasy

[2/4] Sincronizando en MongoDB (cineverse_db.media_catalog)...
      -> Película 'MOV-11' INSERTADA (nueva).
      -> Total de películas en media_catalog: 11

[3/4] Sincronizando nodos y relaciones en Neo4j (bolt://localhost:7687)...
      -> MERGE completado para (MOV-11) 'Barbie' con director, géneros y calificación [:RATED {score: 5}] de 'ferchoso' (USR-03).

[4/4] Recomendaciones sociales colaborativas para 'USR-01' (score >= 4, no vistas):
+----------+-------------+-----------------+--------+--------------------+
| Movie ID | Título      | Promedio Amigos | Amigos | Recomendada por    |
+----------+-------------+-----------------+--------+--------------------+
| MOV-10   | Oppenheimer | 4.50            | 2      | renecito, ferchoso |
| MOV-08   | Parasite    | 5.00            | 1      | josuertareas       |
| MOV-11   | Barbie      | 5.00            | 1      | ferchoso           |
| MOV-03   | Toy Story   | 4.00            | 1      | renecito           |
+----------+-------------+-----------------+--------+--------------------+

Flujo políglota End-to-End ejecutado con éxito.
```

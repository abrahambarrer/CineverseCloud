#!/usr/bin/env python3
"""
Cineverse Cloud - Módulo 5: Script Integrador End-to-End (Persistencia Políglota)

Flujo unificado en una sola ejecución:
  1. Lee una película desde xml/syndication_feed.xml (XML).
  2. La inserta o actualiza (upsert) en MongoDB (cineverse_db.media_catalog).
  3. Crea/actualiza sus nodos (:Movie, :Person, :Genre) y relaciones
     (:DIRECTED, :IN_GENRE, :WATCHED, :RATED) en Neo4j (cineverse_graph).
  4. Ejecuta la consulta de recomendación social colaborativa en Neo4j
     y muestra los resultados formateados en consola.
"""

from __future__ import annotations

import argparse
import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

from dotenv import load_dotenv
from neo4j import GraphDatabase
from pymongo import MongoClient

# Rutas por defecto relativas a la raíz del repositorio
SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent
DEFAULT_XML_PATH = REPO_ROOT / "xml" / "syndication_feed.xml"


def parse_movie_from_xml(xml_path: Path, movie_id: str) -> tuple[dict[str, Any], str | None]:
    """Lee syndication_feed.xml y transforma la película indicada al esquema de movies.json."""
    if not xml_path.exists():
        raise FileNotFoundError(f"No se encontró el archivo XML: {xml_path}")

    tree = ET.parse(xml_path)
    root = tree.getroot()
    movie_el = root.find(f"./movies/movie[@id='{movie_id}']")

    if movie_el is None:
        available_ids = [el.attrib.get("id", "?") for el in root.findall("./movies/movie")]
        raise ValueError(
            f"No se encontró la película '{movie_id}' en {xml_path.name}. "
            f"IDs disponibles: {', '.join(available_ids)}"
        )

    director_el = movie_el.find("director")
    director_name = director_el.text.strip() if director_el is not None and director_el.text else ""
    director_awards = director_el.attrib.get("awards") if director_el is not None else None

    genres = [
        g.text.strip()
        for g in movie_el.findall("./genres/genre")
        if g.text and g.text.strip()
    ]

    cast = []
    for actor_el in movie_el.findall("./cast/actor"):
        name_el = actor_el.find("name")
        char_el = actor_el.find("./role/character")
        role_type_el = actor_el.find("./role/role_type")
        cast.append(
            {
                "name": name_el.text.strip() if name_el is not None and name_el.text else "",
                "role": {
                    "character": char_el.text.strip() if char_el is not None and char_el.text else "",
                    "role_type": role_type_el.text.strip() if role_type_el is not None and role_type_el.text else "",
                },
            }
        )

    specs_el = movie_el.find("tech_specifications")
    resolution = ""
    audio_tracks: list[str] = []
    subtitles: list[str] = []
    if specs_el is not None:
        res_el = specs_el.find("resolution")
        resolution = res_el.text.strip() if res_el is not None and res_el.text else ""
        audio_tracks = [
            a.text.strip()
            for a in specs_el.findall("./audio_tracks/audio")
            if a.text and a.text.strip()
        ]
        subtitles = [
            s.text.strip()
            for s in specs_el.findall("./subtitles")
            if s.text and s.text.strip()
        ]

    movie_doc: dict[str, Any] = {
        "_id": movie_el.attrib["id"],
        "title": movie_el.findtext("title", default="").strip(),
        "distributor": movie_el.attrib.get("distributor", "").strip(),
        "director": director_name,
        "year": int(movie_el.findtext("year", default="0").strip()),
        "classification": movie_el.findtext("classification", default="").strip(),
        "rating": float(movie_el.findtext("rating", default="0.0").strip()),
        "runtime": int(movie_el.findtext("runtime", default="0").strip()),
        "genres": genres,
        "cast": cast,
        "tech_specifications": {
            "resolution": resolution,
            "audio_tracks": audio_tracks,
            "subtitles": subtitles,
        },
    }
    return movie_doc, director_awards


def upsert_movie_mongodb(
    mongo_uri: str, db_name: str, movie_doc: dict[str, Any]
) -> tuple[str, int]:
    """Inserta o actualiza la película en cineverse_db.media_catalog de forma idempotente."""
    client = MongoClient(mongo_uri, serverSelectionTimeoutMS=5000)
    try:
        client.admin.command("ping")
        collection = client[db_name]["media_catalog"]
        result = collection.replace_one(
            {"_id": movie_doc["_id"]},
            movie_doc,
            upsert=True,
        )
        status = "INSERTADA (nueva)" if result.upserted_id is not None else "ACTUALIZADA (ya existía)"
        total_docs = collection.count_documents({})
        return status, total_docs
    finally:
        client.close()


def sync_movie_and_recommend_neo4j(
    neo4j_uri: str,
    neo4j_user: str,
    neo4j_password: str,
    neo4j_database: str,
    movie_doc: dict[str, Any],
    director_awards: str | None,
    user_id: str,
    friend_id: str,
    friend_score: int,
) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    """Sincroniza la película en Neo4j con MERGE y ejecuta la recomendación social."""
    sync_cypher = """
    MERGE (m:Movie {id: $id})
    SET m.title       = $title,
        m.year        = $year,
        m.rating      = $rating,
        m.distributor = $distributor
    MERGE (p:Person {name: $director})
    SET p.awards = coalesce($director_awards, p.awards)
    MERGE (p)-[:DIRECTED]->(m)
    WITH m
    UNWIND $genres AS genreName
    MERGE (g:Genre {name: genreName})
    MERGE (m)-[:IN_GENRE]->(g)
    WITH DISTINCT m
    MATCH (f:User {id: $friend_id})
    MERGE (f)-[w:WATCHED]->(m)
    SET w.minutes_watched = $runtime,
        w.completed       = true
    MERGE (f)-[r:RATED]->(m)
    SET r.score    = $score,
        r.rated_at = date()
    RETURN m.id AS movie_id,
           m.title AS title,
           f.username AS rated_by,
           r.score AS score
    """

    recommend_cypher = """
    MATCH (u:User {id: $user_id})-[:FOLLOWS]->(amigo:User)-[r:RATED]->(m:Movie)
    WHERE r.score >= 4
      AND NOT (u)-[:WATCHED]->(m)
    RETURN m.id AS movie_id,
           m.title AS title,
           round(avg(r.score), 2) AS avg_friend_score,
           count(DISTINCT amigo) AS recommended_by_friends,
           collect(DISTINCT amigo.username) AS friends
    ORDER BY recommended_by_friends DESC, avg_friend_score DESC, m.id ASC
    """

    driver = GraphDatabase.driver(neo4j_uri, auth=(neo4j_user, neo4j_password))
    try:
        driver.verify_connectivity()
        with driver.session(database=neo4j_database) as session:
            sync_record = session.run(
                sync_cypher,
                id=movie_doc["_id"],
                title=movie_doc["title"],
                year=movie_doc["year"],
                rating=movie_doc["rating"],
                distributor=movie_doc["distributor"],
                director=movie_doc["director"],
                director_awards=director_awards,
                genres=movie_doc["genres"],
                friend_id=friend_id,
                runtime=movie_doc["runtime"],
                score=friend_score,
            ).single()

            if sync_record is None:
                raise ValueError(
                    f"No existe el usuario amigo '{friend_id}' en Neo4j. "
                    "Asegúrate de haber ejecutado neo4j/01_init_graph.cypher primero."
                )

            rec_records = [
                record.data()
                for record in session.run(recommend_cypher, user_id=user_id)
            ]
            return sync_record.data(), rec_records
    finally:
        driver.close()


def print_table(headers: list[str], rows: list[list[str]]) -> None:
    """Imprime una tabla ASCII limpia sin dependencias externas."""
    widths = [len(h) for h in headers]
    for row in rows:
        for i, cell in enumerate(row):
            widths[i] = max(widths[i], len(cell))

    sep = "+-" + "-+-".join("-" * w for w in widths) + "-+"
    header_line = "| " + " | ".join(headers[i].ljust(widths[i]) for i in range(len(headers))) + " |"

    print(sep)
    print(header_line)
    print(sep)
    for row in rows:
        print("| " + " | ".join(row[i].ljust(widths[i]) for i in range(len(headers))) + " |")
    print(sep)


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Flujo End-to-End de Cineverse Cloud: XML -> MongoDB -> Neo4j -> Recomendaciones"
    )
    parser.add_argument(
        "--movie-id",
        default="MOV-11",
        help="ID de la película en xml/syndication_feed.xml (por defecto: MOV-11, Barbie)",
    )
    parser.add_argument(
        "--user-id",
        default="USR-01",
        help="ID del usuario objetivo para generar recomendaciones (por defecto: USR-01)",
    )
    parser.add_argument(
        "--friend-id",
        default="USR-03",
        help="ID del amigo que califica la nueva película en Neo4j (por defecto: USR-03)",
    )
    parser.add_argument(
        "--score",
        type=int,
        default=5,
        choices=[1, 2, 3, 4, 5],
        help="Calificación (1-5) registrada por el amigo en Neo4j (por defecto: 5)",
    )
    parser.add_argument(
        "--xml-path",
        type=Path,
        default=DEFAULT_XML_PATH,
        help=f"Ruta al archivo XML fuente (por defecto: {DEFAULT_XML_PATH})",
    )
    return parser


def main() -> int:
    # Carga variables de entorno desde integration/.env (o .env en raíz)
    load_dotenv(SCRIPT_DIR / ".env")
    load_dotenv(REPO_ROOT / ".env")

    args = build_arg_parser().parse_args()

    mongo_uri = os.getenv("MONGO_URI", "mongodb://localhost:27017")
    mongo_db = os.getenv("MONGO_DB", "cineverse_db")
    neo4j_uri = os.getenv("NEO4J_URI", "bolt://localhost:7687")
    neo4j_user = os.getenv("NEO4J_USER", "neo4j")
    neo4j_password = os.getenv("NEO4J_PASSWORD", "cineverse123")
    neo4j_database = os.getenv("NEO4J_DATABASE", "neo4j")

    print("=" * 72)
    print("  CINEVERSE CLOUD — FLUJO INTEGRADOR END-TO-END (XML -> MongoDB -> Neo4j)")
    print("=" * 72)

    try:
        # 1. Lectura desde XML
        print(f"\n[1/4] Leyendo película '{args.movie_id}' desde {args.xml_path.name}...")
        movie_doc, director_awards = parse_movie_from_xml(args.xml_path, args.movie_id)
        print(
            f"      -> Encontrada: {movie_doc['title']} ({movie_doc['year']}) | "
            f"Director: {movie_doc['director']} | Rating XML: {movie_doc['rating']} | "
            f"Géneros: {', '.join(movie_doc['genres'])}"
        )

        # 2. Inserción / Actualización en MongoDB
        print(f"\n[2/4] Sincronizando en MongoDB ({mongo_db}.media_catalog)...")
        mongo_status, total_movies = upsert_movie_mongodb(mongo_uri, mongo_db, movie_doc)
        print(f"      -> Película '{movie_doc['_id']}' {mongo_status}.")
        print(f"      -> Total de películas en media_catalog: {total_movies}")

        # 3. Creación de nodos/relaciones + 4. Recomendación en Neo4j
        print(f"\n[3/4] Sincronizando nodos y relaciones en Neo4j ({neo4j_uri})...")
        sync_info, recommendations = sync_movie_and_recommend_neo4j(
            neo4j_uri=neo4j_uri,
            neo4j_user=neo4j_user,
            neo4j_password=neo4j_password,
            neo4j_database=neo4j_database,
            movie_doc=movie_doc,
            director_awards=director_awards,
            user_id=args.user_id,
            friend_id=args.friend_id,
            friend_score=args.score,
        )
        print(
            f"      -> MERGE completado para ({sync_info['movie_id']}) '{sync_info['title']}' "
            f"con director, géneros y calificación [:RATED {{score: {sync_info['score']}}}] "
            f"de '{sync_info['rated_by']}' ({args.friend_id})."
        )

        print(f"\n[4/4] Recomendaciones sociales colaborativas para '{args.user_id}' (score >= 4, no vistas):")
        if not recommendations:
            print("      (Sin recomendaciones disponibles para este usuario.)")
        else:
            table_rows = [
                [
                    rec["movie_id"],
                    rec["title"],
                    f"{rec['avg_friend_score']:.2f}",
                    str(rec["recommended_by_friends"]),
                    ", ".join(rec["friends"]),
                ]
                for rec in recommendations
            ]
            print_table(
                ["Movie ID", "Título", "Promedio Amigos", "Amigos", "Recomendada por"],
                table_rows,
            )

        print("\nFlujo políglota End-to-End ejecutado con éxito.")
        return 0

    except Exception as exc:
        print(f"\n[ERROR] No se pudo completar el flujo End-to-End: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

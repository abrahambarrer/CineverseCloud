// ============================================================================
// CINEVERSE CLOUD - MÓDULO 3: CONSULTAS CYPHER Y PROFILING (cineverse_graph)
// ============================================================================

// ----------------------------------------------------------------------------
// CONSULTA 1: RECOMENDACIÓN SOCIAL COLABORATIVA (con PROFILE)
// Objetivo: Películas calificadas con score >= 4 por amigos que USR-01 sigue
//           y que USR-01 aún NO ha visto.
// Validación:
//   - Excluye MOV-07 y MOV-14 (USR-01 ya las vio).
//   - Excluye MOV-06 (USR-06 la calificó con score = 3 < 4).
//   - Devuelve MOV-10 (Oppenheimer), MOV-08 (Parasite) y MOV-03 (Toy Story).
// ----------------------------------------------------------------------------
PROFILE
MATCH (u:User {id: 'USR-01'})-[:FOLLOWS]->(amigo:User)-[r:RATED]->(m:Movie)
WHERE r.score >= 4
  AND NOT (u)-[:WATCHED]->(m)
RETURN m.id AS movie_id,
       m.title AS title,
       round(avg(r.score), 2) AS avg_friend_score,
       count(DISTINCT amigo) AS recommended_by_friends,
       collect(DISTINCT amigo.username) AS friends
ORDER BY recommended_by_friends DESC, avg_friend_score DESC;

// ----------------------------------------------------------------------------
// CONSULTA 2A: CAMINO MÍNIMO CON shortestPath() — USUARIO A PELÍCULA (con PROFILE)
// Objetivo: Encontrar la cadena más corta de conexiones entre USR-01 (Anita)
//           y MOV-01 (The Exorcist), película que ni ella ni sus amigos directos
//           han visto.
// ----------------------------------------------------------------------------
PROFILE
MATCH (u:User {id: 'USR-01'}), (m:Movie {id: 'MOV-01'}),
      p = shortestPath((u)-[*..6]-(m))
RETURN [n IN nodes(p) | coalesce(n.username, n.title, n.name)] AS path_nodes,
       [rel IN relationships(p) | type(rel)] AS path_relations,
       length(p) AS hops;

// ----------------------------------------------------------------------------
// CONSULTA 2B: CAMINO MÍNIMO CON shortestPath() — ENTRE DOS USUARIOS (con PROFILE)
// Objetivo: Calcular los grados de separación social (:FOLLOWS) entre
//           USR-01 (Anita) y USR-10 (miguelito).
// ----------------------------------------------------------------------------
PROFILE
MATCH (u1:User {id: 'USR-01'}), (u2:User {id: 'USR-10'}),
      p = shortestPath((u1)-[:FOLLOWS*..6]->(u2))
RETURN [n IN nodes(p) | n.id + ' (' + n.username + ')'] AS social_path,
       length(p) AS degrees_of_separation;

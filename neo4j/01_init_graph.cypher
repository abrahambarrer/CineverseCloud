// ============================================================================
// CINEVERSE CLOUD - MÓDULO 3: GRAFO DE PROPIEDADES (cineverse_graph)
// Script DDL/DML idempotente (CREATE CONSTRAINT + MERGE)
// IDs alineados con MongoDB (cineverse_db) y XML (xml/movies.json)
// ============================================================================

// ----------------------------------------------------------------------------
// 1. DDL: RESTRICCIONES DE UNICIDAD (crean índices únicos automáticamente)
// ----------------------------------------------------------------------------
CREATE CONSTRAINT user_id_unique IF NOT EXISTS
FOR (u:User) REQUIRE u.id IS UNIQUE;

CREATE CONSTRAINT movie_id_unique IF NOT EXISTS
FOR (m:Movie) REQUIRE m.id IS UNIQUE;

CREATE CONSTRAINT person_name_unique IF NOT EXISTS
FOR (p:Person) REQUIRE p.name IS UNIQUE;

CREATE CONSTRAINT genre_name_unique IF NOT EXISTS
FOR (g:Genre) REQUIRE g.name IS UNIQUE;

// ----------------------------------------------------------------------------
// 2. DML: CARGA DE USUARIOS (:User) — 10 usuarios alineados con MongoDB
// ----------------------------------------------------------------------------
UNWIND [
  {id: 'USR-01', username: 'Anita',             country: 'MX', plan: 'Free'},
  {id: 'USR-02', username: 'pedro_el_pelicano', country: 'MX', plan: 'Free'},
  {id: 'USR-03', username: 'ferchoso',          country: 'MX', plan: 'Premium'},
  {id: 'USR-04', username: 'cayu',              country: 'MX', plan: 'Free'},
  {id: 'USR-05', username: 'josuertareas',      country: 'MX', plan: 'Premium'},
  {id: 'USR-06', username: 'renecito',          country: 'MX', plan: 'Free'},
  {id: 'USR-07', username: 'chava',             country: 'MX', plan: 'Premium'},
  {id: 'USR-08', username: 'maxvanderlind',     country: 'US', plan: 'Free'},
  {id: 'USR-09', username: 'dmon',              country: 'MX', plan: 'Premium'},
  {id: 'USR-10', username: 'miguelito',         country: 'MX', plan: 'Premium'}
] AS row
MERGE (u:User {id: row.id})
SET u.username = row.username,
    u.country  = row.country,
    u.plan     = row.plan;

// ----------------------------------------------------------------------------
// 3. DML: CARGA DE PELÍCULAS (:Movie), DIRECTORES (:Person) Y GÉNEROS (:Genre)
//    10 películas provenientes de xml/movies.json (rating > 7.5)
// ----------------------------------------------------------------------------
UNWIND [
  {
    id: 'MOV-01', title: 'The Exorcist', year: 1973, rating: 8.1, distributor: 'Warner Bros',
    director: 'William Friedkin', director_awards: 'Oscar',
    genres: ['Horror']
  },
  {
    id: 'MOV-02', title: 'The Odyssey', year: 2026, rating: 8.5, distributor: 'Universal Pictures',
    director: 'Christopher Nolan', director_awards: 'Oscar',
    genres: ['Action', 'Adventure', 'Fantasy']
  },
  {
    id: 'MOV-03', title: 'Toy Story', year: 1995, rating: 8.3, distributor: 'Buena Vista Pictures',
    director: 'John Lasseter', director_awards: 'Oscar',
    genres: ['Animation', 'Adventure', 'Comedy']
  },
  {
    id: 'MOV-04', title: 'The Terminator', year: 1984, rating: 8.1, distributor: 'Orion Pictures',
    director: 'James Cameron', director_awards: 'Oscar',
    genres: ['Action', 'Sci-Fi']
  },
  {
    id: 'MOV-06', title: 'The Butterfly Effect', year: 2004, rating: 7.6, distributor: 'New Line Cinema',
    director: 'Eric Bress', director_awards: null,
    genres: ['Drama', 'Sci-Fi', 'Thriller']
  },
  {
    id: 'MOV-07', title: 'Inception', year: 2010, rating: 8.8, distributor: 'Warner Bros',
    director: 'Christopher Nolan', director_awards: 'Oscar',
    genres: ['Action', 'Adventure', 'Sci-Fi']
  },
  {
    id: 'MOV-08', title: 'Parasite', year: 2019, rating: 8.5, distributor: 'CJ Entertainment',
    director: 'Bong Joon-ho', director_awards: 'Oscar',
    genres: ['Drama', 'Thriller']
  },
  {
    id: 'MOV-10', title: 'Oppenheimer', year: 2023, rating: 8.3, distributor: 'Universal Pictures',
    director: 'Christopher Nolan', director_awards: 'Oscar',
    genres: ['Biography', 'Drama', 'History']
  },
  {
    id: 'MOV-13', title: 'Home Alone', year: 1990, rating: 7.7, distributor: '20th Century Fox',
    director: 'Chris Columbus', director_awards: null,
    genres: ['Comedy', 'Family']
  },
  {
    id: 'MOV-14', title: 'Whiplash', year: 2014, rating: 8.5, distributor: 'Sony Pictures Classics',
    director: 'Damien Chazelle', director_awards: 'Oscar',
    genres: ['Drama', 'Music']
  }
] AS row
MERGE (m:Movie {id: row.id})
SET m.title       = row.title,
    m.year        = row.year,
    m.rating      = row.rating,
    m.distributor = row.distributor
MERGE (p:Person {name: row.director})
SET p.awards = row.director_awards
MERGE (p)-[:DIRECTED]->(m)
WITH m, row
UNWIND row.genres AS genreName
MERGE (g:Genre {name: genreName})
MERGE (m)-[:IN_GENRE]->(g);

// ----------------------------------------------------------------------------
// 4. DML: RED SOCIAL [:FOLLOWS]
// ----------------------------------------------------------------------------
UNWIND [
  {from: 'USR-01', to: 'USR-03', since: '2025-04-01'},
  {from: 'USR-01', to: 'USR-05', since: '2025-06-10'},
  {from: 'USR-01', to: 'USR-06', since: '2025-07-15'},
  {from: 'USR-02', to: 'USR-01', since: '2025-03-20'},
  {from: 'USR-02', to: 'USR-04', since: '2025-08-01'},
  {from: 'USR-03', to: 'USR-01', since: '2025-04-02'},
  {from: 'USR-03', to: 'USR-05', since: '2025-05-18'},
  {from: 'USR-03', to: 'USR-07', since: '2025-08-12'},
  {from: 'USR-04', to: 'USR-02', since: '2025-08-05'},
  {from: 'USR-04', to: 'USR-06', since: '2025-09-01'},
  {from: 'USR-05', to: 'USR-03', since: '2025-05-20'},
  {from: 'USR-05', to: 'USR-07', since: '2025-09-10'},
  {from: 'USR-06', to: 'USR-05', since: '2025-07-22'},
  {from: 'USR-06', to: 'USR-08', since: '2025-10-01'},
  {from: 'USR-07', to: 'USR-09', since: '2026-01-20'},
  {from: 'USR-08', to: 'USR-10', since: '2025-11-05'},
  {from: 'USR-09', to: 'USR-02', since: '2026-02-01'},
  {from: 'USR-10', to: 'USR-04', since: '2025-12-01'}
] AS rel
MATCH (u1:User {id: rel.from}), (u2:User {id: rel.to})
MERGE (u1)-[f:FOLLOWS]->(u2)
SET f.since = date(rel.since);

// ----------------------------------------------------------------------------
// 5. DML: REPRODUCCIONES [:WATCHED] — alineadas con playback_sessions de MongoDB
// ----------------------------------------------------------------------------
UNWIND [
  {user: 'USR-01', movie: 'MOV-07', minutes: 148, completed: true},
  {user: 'USR-01', movie: 'MOV-02', minutes: 165, completed: true},
  {user: 'USR-01', movie: 'MOV-14', minutes: 106, completed: true},
  {user: 'USR-02', movie: 'MOV-13', minutes: 103, completed: true},
  {user: 'USR-02', movie: 'MOV-04', minutes: 107, completed: true},
  {user: 'USR-03', movie: 'MOV-10', minutes: 180, completed: true},
  {user: 'USR-03', movie: 'MOV-07', minutes: 148, completed: true},
  {user: 'USR-04', movie: 'MOV-06', minutes: 113, completed: true},
  {user: 'USR-04', movie: 'MOV-01', minutes: 122, completed: true},
  {user: 'USR-05', movie: 'MOV-14', minutes: 106, completed: true},
  {user: 'USR-05', movie: 'MOV-08', minutes: 132, completed: true},
  {user: 'USR-06', movie: 'MOV-10', minutes: 160, completed: false},
  {user: 'USR-06', movie: 'MOV-03', minutes: 81,  completed: true},
  {user: 'USR-06', movie: 'MOV-06', minutes: 113, completed: true},
  {user: 'USR-07', movie: 'MOV-02', minutes: 125, completed: false},
  {user: 'USR-07', movie: 'MOV-08', minutes: 120, completed: false},
  {user: 'USR-08', movie: 'MOV-07', minutes: 110, completed: false},
  {user: 'USR-08', movie: 'MOV-03', minutes: 75,  completed: false},
  {user: 'USR-09', movie: 'MOV-06', minutes: 50,  completed: false},
  {user: 'USR-09', movie: 'MOV-04', minutes: 70,  completed: false},
  {user: 'USR-10', movie: 'MOV-01', minutes: 65,  completed: false}
] AS w
MATCH (u:User {id: w.user}), (m:Movie {id: w.movie})
MERGE (u)-[r:WATCHED]->(m)
SET r.minutes_watched = w.minutes,
    r.completed       = w.completed;

// ----------------------------------------------------------------------------
// 6. DML: CALIFICACIONES [:RATED {score}]
//    Nota: USR-06 califica MOV-06 con score=3 para verificar que score >= 4 la filtre.
// ----------------------------------------------------------------------------
UNWIND [
  {user: 'USR-01', movie: 'MOV-07', score: 5, rated_at: '2026-11-01'},
  {user: 'USR-01', movie: 'MOV-02', score: 4, rated_at: '2026-11-10'},
  {user: 'USR-01', movie: 'MOV-14', score: 5, rated_at: '2026-11-18'},
  {user: 'USR-02', movie: 'MOV-13', score: 4, rated_at: '2026-11-02'},
  {user: 'USR-02', movie: 'MOV-04', score: 5, rated_at: '2026-11-12'},
  {user: 'USR-03', movie: 'MOV-10', score: 5, rated_at: '2026-11-03'},
  {user: 'USR-03', movie: 'MOV-07', score: 5, rated_at: '2026-11-14'},
  {user: 'USR-04', movie: 'MOV-06', score: 4, rated_at: '2026-11-04'},
  {user: 'USR-04', movie: 'MOV-01', score: 5, rated_at: '2026-11-15'},
  {user: 'USR-05', movie: 'MOV-14', score: 4, rated_at: '2026-11-05'},
  {user: 'USR-05', movie: 'MOV-08', score: 5, rated_at: '2026-11-16'},
  {user: 'USR-06', movie: 'MOV-10', score: 4, rated_at: '2026-11-06'},
  {user: 'USR-06', movie: 'MOV-03', score: 4, rated_at: '2026-11-17'},
  {user: 'USR-06', movie: 'MOV-06', score: 3, rated_at: '2026-11-18'},
  {user: 'USR-07', movie: 'MOV-02', score: 5, rated_at: '2026-11-07'},
  {user: 'USR-07', movie: 'MOV-08', score: 4, rated_at: '2026-11-19'},
  {user: 'USR-08', movie: 'MOV-07', score: 4, rated_at: '2026-11-08'},
  {user: 'USR-09', movie: 'MOV-04', score: 4, rated_at: '2026-11-21'},
  {user: 'USR-10', movie: 'MOV-01', score: 4, rated_at: '2026-11-22'}
] AS rt
MATCH (u:User {id: rt.user}), (m:Movie {id: rt.movie})
MERGE (u)-[r:RATED]->(m)
SET r.score    = rt.score,
    r.rated_at = date(rt.rated_at);

// ----------------------------------------------------------------------------
// 7. VERIFICACIÓN RÁPIDA DEL GRAFO CARGADO
// ----------------------------------------------------------------------------
MATCH (n)
RETURN labels(n)[0] AS etiqueta, count(n) AS total
ORDER BY etiqueta;

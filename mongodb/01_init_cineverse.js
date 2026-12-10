
print("=== INICIALIZANDO BASE DE DATOS: cineverse_db ===");
db = db.getSiblingDB("cineverse_db");

// Limpiar colecciones previas
db.users.drop();
db.media_catalog.drop();
db.playback_sessions.drop();

print(">> Colecciones limpiadas exitosamente.");

print(">> Insertando usuarios...");
db.users.insertMany([
    {
      "_id": "USR-01",
      "username": "Anita",
      "email": "ana@cineverse.com",
      "country": "MX",
      "plan": "Free",
      "created_at": new Date("2025-02-10T12:00:00Z"),
      "recent_searches": ["Inception", "Sci-Fi 4K", "Christopher Nolan"]
    },
    {
      "_id": "USR-02",
      "username": "pedro_el_pelicano",
      "email": "pedro@cineverse.com",
      "country": "MX",
      "plan": "Free",
      "created_at": new Date("2025-03-10T12:00:00Z"),
      "recent_searches": ["Home Alone", "Sci-Fi 4K", "Jim Carrey"]
    },
    {
      "_id": "USR-03",
      "username": "ferchoso",
      "email": "fer@cineverse.com",
      "country": "MX",
      "plan": "Premium",
      "created_at": new Date("2025-03-14T12:30:00Z"),
      "recent_searches": ["Oppenheimer", "Action", "Cillian Murphy"]
    },
    {
      "_id": "USR-04",
      "username": "cayu",
      "email": "erick@cineverse.com",
      "country": "MX",
      "plan": "Free",
      "created_at": new Date("2025-07-01T12:00:00Z"),
      "recent_searches": ["The Polar Express", "Drama", "Mel Gibson"]
    },
    {
      "_id": "USR-05",
      "username": "josuertareas",
      "email": "josue@cineverse.com",
      "country": "MX",
      "plan": "Premium",
      "created_at": new Date("2025-05-12T15:30:00Z"),
      "recent_searches": ["Whiplash", "Sci-Fi", "Jordan Peele"]
    },
    {
      "_id": "USR-06",
      "username": "renecito",
      "email": "rene@cineverse.com",
      "country": "MX",
      "plan": "Free",
      "created_at": new Date("2024-05-20T11:00:00Z"),
      "recent_searches": ["Oppenheimer", "Animation", "Miles Teller"]
    },
    {
      "_id": "USR-07",
      "username": "chava",
      "email": "salvador@cineverse.com",
      "country": "MX",
      "plan": "Premium",
      "created_at": new Date("2025-07-29T16:00:00Z"),
      "recent_searches": ["Barbie", "Fantasy", "Matt Damon"]
    },
    {
      "_id": "USR-08",
      "username": "maxvanderlind",
      "email": "max@cineverse.com",
      "country": "US",
      "plan": "Free",
      "created_at": new Date("2025-02-10T12:00:00Z"),
      "recent_searches": ["The Mask", "Comedy", "Chris Columbus"]
    },
    {
      "_id": "USR-09",
      "username": "dmon",
      "email": "montserrat@cineverse.com",
      "country": "MX",
      "plan": "Premium",
      "created_at": new Date("2026-01-15T18:00:00Z"),
      "recent_searches": ["Barbie", "Drama", "Margot Robbie"]
    },
    {
      "_id": "USR-10",
      "username": "miguelito",
      "email": "miguel@cineverse.com",
      "country": "MX",
      "plan": "Premium",
      "created_at": new Date("2025-04-19T12:00:00Z"),
      "recent_searches": ["The Exorcist", "Horror", "Leonardo DiCaprio"]
    }
]);

db.users.createIndex({ email: 1 }, { unique: true });

print(">> Insertando películas desde xml/movies.json...");
const moviesPath = fs.existsSync("xml/movies.json")
  ? "xml/movies.json"
  : "../xml/movies.json";
const rawData = fs.readFileSync(moviesPath, "utf8");
const documents = JSON.parse(rawData);
db.media_catalog.insertMany(documents);

print(">> Insertando sesiones de reproducción (playback_sessions)...");
db.playback_sessions.insertMany([
  {
    "_id": "SES-001",
    "user_id": "USR-01",
    "movie_id": "MOV-07",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-01T20:00:00Z"),
    "minutes_watched": 148,
    "completed": true
  },
  {
    "_id": "SES-002",
    "user_id": "USR-01",
    "movie_id": "MOV-02",
    "country": "MX",
    "device": "Web",
    "started_at": new Date("2026-11-10T21:15:00Z"),
    "minutes_watched": 165,
    "completed": true
  },
  {
    "_id": "SES-003",
    "user_id": "USR-01",
    "movie_id": "MOV-14",
    "country": "MX",
    "device": "Mobile",
    "started_at": new Date("2026-11-18T19:30:00Z"),
    "minutes_watched": 106,
    "completed": true
  },
  {
    "_id": "SES-004",
    "user_id": "USR-02",
    "movie_id": "MOV-13",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-02T18:00:00Z"),
    "minutes_watched": 103,
    "completed": true
  },
  {
    "_id": "SES-005",
    "user_id": "USR-02",
    "movie_id": "MOV-04",
    "country": "MX",
    "device": "Web",
    "started_at": new Date("2026-11-12T22:00:00Z"),
    "minutes_watched": 107,
    "completed": true
  },
  {
    "_id": "SES-006",
    "user_id": "USR-03",
    "movie_id": "MOV-10",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-03T20:30:00Z"),
    "minutes_watched": 180,
    "completed": true
  },
  {
    "_id": "SES-007",
    "user_id": "USR-03",
    "movie_id": "MOV-07",
    "country": "MX",
    "device": "Tablet",
    "started_at": new Date("2026-11-14T16:45:00Z"),
    "minutes_watched": 148,
    "completed": true
  },
  {
    "_id": "SES-008",
    "user_id": "USR-04",
    "movie_id": "MOV-06",
    "country": "MX",
    "device": "Web",
    "started_at": new Date("2026-11-04T21:00:00Z"),
    "minutes_watched": 113,
    "completed": true
  },
  {
    "_id": "SES-009",
    "user_id": "USR-04",
    "movie_id": "MOV-01",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-15T23:10:00Z"),
    "minutes_watched": 122,
    "completed": true
  },
  {
    "_id": "SES-010",
    "user_id": "USR-05",
    "movie_id": "MOV-14",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-05T19:00:00Z"),
    "minutes_watched": 106,
    "completed": true
  },
  {
    "_id": "SES-011",
    "user_id": "USR-05",
    "movie_id": "MOV-08",
    "country": "MX",
    "device": "Web",
    "started_at": new Date("2026-11-16T20:20:00Z"),
    "minutes_watched": 132,
    "completed": true
  },
  {
    "_id": "SES-012",
    "user_id": "USR-06",
    "movie_id": "MOV-10",
    "country": "MX",
    "device": "Mobile",
    "started_at": new Date("2026-11-06T17:40:00Z"),
    "minutes_watched": 160,
    "completed": false
  },
  {
    "_id": "SES-013",
    "user_id": "USR-06",
    "movie_id": "MOV-03",
    "country": "MX",
    "device": "Tablet",
    "started_at": new Date("2026-11-17T15:00:00Z"),
    "minutes_watched": 81,
    "completed": true
  },
  {
    "_id": "SES-014",
    "user_id": "USR-07",
    "movie_id": "MOV-02",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-07T21:00:00Z"),
    "minutes_watched": 125,
    "completed": false
  },
  {
    "_id": "SES-015",
    "user_id": "USR-07",
    "movie_id": "MOV-08",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-19T22:15:00Z"),
    "minutes_watched": 120,
    "completed": false
  },
  {
    "_id": "SES-016",
    "user_id": "USR-08",
    "movie_id": "MOV-07",
    "country": "US",
    "device": "Web",
    "started_at": new Date("2026-11-08T19:50:00Z"),
    "minutes_watched": 110,
    "completed": false
  },
  {
    "_id": "SES-017",
    "user_id": "USR-08",
    "movie_id": "MOV-03",
    "country": "US",
    "device": "Mobile",
    "started_at": new Date("2026-11-20T14:30:00Z"),
    "minutes_watched": 75,
    "completed": false
  },
  {
    "_id": "SES-018",
    "user_id": "USR-09",
    "movie_id": "MOV-06",
    "country": "MX",
    "device": "Tablet",
    "started_at": new Date("2026-11-09T20:00:00Z"),
    "minutes_watched": 50,
    "completed": false
  },
  {
    "_id": "SES-019",
    "user_id": "USR-09",
    "movie_id": "MOV-04",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-21T21:45:00Z"),
    "minutes_watched": 70,
    "completed": false
  },
  {
    "_id": "SES-020",
    "user_id": "USR-10",
    "movie_id": "MOV-01",
    "country": "MX",
    "device": "SmartTV",
    "started_at": new Date("2026-11-22T23:00:00Z"),
    "minutes_watched": 65,
    "completed": false
  }
]);

print("\n=== RESUMEN DE LA BASE DE DATOS CREADA ===");
print("Colección 'users':             " + db.users.countDocuments() + " documentos");
print("Colección 'media_catalog':     " + db.media_catalog.countDocuments() + " documentos");
print("Colección 'playback_sessions': " + db.playback_sessions.countDocuments() + " documentos");
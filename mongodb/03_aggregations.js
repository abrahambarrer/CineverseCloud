db = db.getSiblingDB("cineverse_db");

print("=== PIPELINES ===\n")
print("1. === Top 5 de contenidos por minutos totales reproducidos ===");

const pipeline1 = db.playback_sessions.aggregate([
    {
        $group: {
            _id: "$movie_id",
            total_minutes_watched: { $sum: "$minutes_watched" }
        }
    },
    {
        $sort: {total_minutes_watched: -1}
    },
    {
        $limit: 5
    },
    {
        $lookup: {
        from: "media_catalog",
        localField: "_id",
        foreignField: "_id",
        as: "movie"
        }
    },
    {
        $unwind: "$movie"
    },
    {
        $project: {
            _id: 0,
            title: "$movie.title",
            total_minutes_watched: 1
        }
    }
]).toArray();

printjson(pipeline1);

print("2. === Conteo y calificación promedio por género ===");

const aggregation2 = db.media_catalog.aggregate([
  {
    $unwind: "$genres"
  },
  {
    $group: {
      _id: "$genres",
      avg_rating: {$avg: "$rating"},
      total_movies: {$sum: 1}
    }
  },
  {
    $project: {
      _id: 0,
      genre: "$_id",
      avg_rating: {$round: ["$avg_rating", 2]},
      total_movies: 1
    }
  },
  {
    $sort: {avg_rating: -1}
  }
]).toArray();

printjson(aggregation2);
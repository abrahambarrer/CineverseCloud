declare option output:method "json";
declare option output:indent "yes";

let $result := array {  
  for $movie in //movies/movie
  let $specs := $movie/tech_specifications
  where xs:decimal($movie/rating) > 7.5
  order by xs:integer($movie/year) descending
  return map {
    "_id": string($movie/@id),
    "title": string($movie/title),
    "distributor": string($movie/@distributor),
    "director": string($movie/director),
    "year": xs:integer($movie/year),
    "classification": string($movie/classification),
    "rating": xs:decimal($movie/rating),
    "runtime": xs:integer($movie/runtime),
    "genres": array {$movie/genres/genre/string()},
    "cast": array {
      for $actor in $movie/cast/actor
      return map {
        "name": string($actor/name),
        "role": map {
          "character": string($actor/role/character),
          "role_type": string($actor/role/role_type)
        }
      }
    },
    "tech_specifications": map {
      "resolution": string($specs/resolution),
      "audio_tracks"  : array {$specs/audio_tracks/audio/string()},
      "subtitles": array { $specs/subtitles/string() }
    }
  }
}

return file:write(
  file:resolve-path("movies.json", file:base-dir()),
  $result,
  map { "method": "json", "indent": "yes" }
)
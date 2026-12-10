
db = db.getSiblingDB("cineverse_db");

print("1. === USO DE $elemMatch ===");
print("Consulta sin usar $elemMatch:");
print("Películas con Matt Damon como Lead (protagonista)");
const query1 = db.media_catalog.find(
    {
        "cast.name": "Matt Damon",
        "cast.role.role_type": "Lead"
    },
    {
        _id: 0,
        title: 1,
        cast: 1
    }
).toArray();

printjson(query1);

print("\nError: Matt Damon es Support en Oppenheimer");

print("\nAplicación de $elemMatch")
print("Matt Damon es Lead en The Odyssey")
const query2 = db.media_catalog.find(
  {
    cast: {
      $elemMatch: {
        name: "Matt Damon",
        "role.role_type": "Lead"
      }
    }
  },
  {
    _id: 0,
    title: 1,
    cast: 1
  }
).toArray();

printjson(query2);

print("2. === USO DE $push, $each y $slice ===");
print("Antes de actualizar: ");
const query3 = db.users.find(
    {
        _id: "USR-03"
    },
    {
        _id: 1,
        recent_searches: 1
    }
).toArray();

printjson(query3);

print("Actualizando...");
db.users.updateOne(
  {
    _id: "USR-03"
  },
  {
    $push: {
      recent_searches: {
        $each: ["Barbie", "Christopher Nolan", "Tom Hanks", "Toy Story"],
        $slice: -5
      }
    }
  }
)

const query4 = db.users.find(
    {
        _id: "USR-03"
    },
    {
        _id: 1,
        recent_searches: 1
    }
).toArray();

print("Después de actualización:")
printjson(query4)
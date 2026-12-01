
// Library Network — MongoDB catalog document model
// Person 2: collection validation and indexes

const catalogValidator = {
  $jsonSchema: {
    bsonType: "object",
    required: [
      "_id",
      "isbn",
      "name",
      "category",
      "authors",
      "keywords",
      "copies"
    ],
    properties: {
      _id: {
        bsonType: ["int", "long"],
        description: "PostgreSQL title_id"
      },
      isbn: {
        bsonType: "string"
      },
      name: {
        bsonType: "string"
      },
      publish_year: {
        bsonType: ["int", "long", "null"]
      },
      category: {
        bsonType: "object",
        required: ["category_id", "name"],
        properties: {
          category_id: { bsonType: ["int", "long"] },
          name: { bsonType: "string" }
        }
      },
      authors: {
        bsonType: "array",
        items: {
          bsonType: "object",
          required: ["author_id", "full_name"],
          properties: {
            author_id: { bsonType: ["int", "long"] },
            full_name: { bsonType: "string" }
          }
        }
      },
      keywords: {
        bsonType: "array",
        items: { bsonType: "string" }
      },
      copies: {
        bsonType: "array",
        items: {
          bsonType: "object",
          required: ["copy_id", "barcode", "status", "branch"],
          properties: {
            copy_id: { bsonType: ["int", "long"] },
            barcode: { bsonType: "string" },
            status: {
              bsonType: "string",
              enum: ["available", "loaned", "lost", "repair"]
            },
            branch: {
              bsonType: "object",
              required: ["branch_id", "name", "address"],
              properties: {
                branch_id: { bsonType: ["int", "long"] },
                name: { bsonType: "string" },
                address: {
                  bsonType: "object",
                  required: ["street", "city", "postal_code"],
                  properties: {
                    street: { bsonType: "string" },
                    city: { bsonType: "string" },
                    postal_code: { bsonType: "string" }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
};

// Create the collection if it does not exist.
// If it already exists, update its validator without deleting data.
const collectionExists =
  db.getCollectionInfos({ name: "catalog" }).length > 0;

if (!collectionExists) {
  db.createCollection("catalog", {
    validator: catalogValidator,
    validationLevel: "strict",
    validationAction: "error"
  });
} else {
  db.runCommand({
    collMod: "catalog",
    validator: catalogValidator,
    validationLevel: "strict",
    validationAction: "error"
  });
}

// Indexes for common catalog searches.
db.catalog.createIndex({ isbn: 1 }, { unique: true });
db.catalog.createIndex({ "category.name": 1 });
db.catalog.createIndex({ "authors.full_name": 1 });
db.catalog.createIndex({ keywords: 1 });
db.catalog.createIndex({ "copies.branch.branch_id": 1 });
db.catalog.createIndex({ "copies.status": 1 });

// Full-text search across book names, authors, and keywords.
db.catalog.createIndex({
  name: "text",
  "authors.full_name": "text",
  keywords: "text"
});

print("MongoDB catalog collection and indexes are ready.");

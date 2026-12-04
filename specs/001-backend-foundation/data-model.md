# Data Model: Backend Project Foundation

This feature defines no business entities (FR-013).

- `V1__baseline.sql` is a comment-only baseline that proves migrations run.
- Flyway's `flyway_schema_history` table records applied migrations.
- Hibernate schema generation is disabled apart from validation; only migrations change the schema.
- An applied migration is never edited; changes are added as new versions.

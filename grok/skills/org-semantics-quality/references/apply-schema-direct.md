<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Direct apply_schema: catalog snapshot, storage key and conflicts

Load this only when you must understand what an existing direct `apply_schema`
did to a product (catalog snapshot, `schema.key`, `DeclaredKeyConflictError`),
or when `get_definition_status` reports `storage_key_conflict`. To put a shape
on a product, use `define-data-product-shape` (`submit_shape_proposal` →
approve → `apply_definition_proposal`). A direct `apply_schema` on a product
returns an `advisory` with code `SCHEMA_AS_SHAPE` pointing at that path.

`apply_schema` to pin the shape on a data product. Apply writes
`data_product_schema_applications` and refreshes the catalog snapshot
`data_products.schema`, including `schema.key` from `fields[].is_primary_key`
on that data-product schema path. JSON Schema snapshots still drop
`is_primary_key` and `schema.key`. Postgres and MySQL source catalog field
lists keep `is_primary_key` (and `references_shape`) on the connector cache
for induction; Iceberg still reads the data-product schema snapshot. If both
`schema.key` and `is_primary_key` are present they must agree; semantic
bootstrap throws `DeclaredKeyConflictError` instead of unioning them.
Recovery: (a) if a shape is applied, `get_definition_status` reports a
`storage_key_conflict` blocker, and `apply_schema` or
`apply_definition_proposal` with matching keys fixes it; (b) if no shape is
applied, the only fix is `PUT /dataproducts/{id}` with a matching
`schema.key`. MCP `update_data_product` does not. `catalog_refresh` does not
repair that. See
[shape, application, and catalog snapshot](../../../../docs/concepts/shape-application-catalog-snapshot.md).

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# How induction finds identifiers and references

Load this when induction or inference marks (or fails to mark) a field as an
identifier or reference, DEFERs for a Postgres / MySQL source, or a source FK is
refused (`AMBIGUOUS_CATALOG_FK`). Keys for a product are declared on its shape
through `define-data-product-shape`.

Induction does **not** guess identifiers or relations from a `_id` column name.
A field becomes an identifier property when it is a declared key
(`fields[].is_primary_key` or `schema.key`) on the **data-product schema** path
(`data_products.schema`), or when Postgres / MySQL source catalog fields carry
`is_primary_key` from the table PRIMARY KEY. Those catalog flags are stored on
`connectors.metadata.entity_field_schemas` and become `declared_key` /
`is_declared_key` in induction (tier B). JSON Schema snapshots still drop
`is_primary_key` and `schema.key`. MongoDB, REST, and other connectors do not
emit catalog keys. A shape field declares a reference with `references_shape`, a
non-empty string (target shape name or canonical key). REST `ShapeFieldSchema`,
MCP `SchemaFieldSchema`, proposal accept, `apply_definition_proposal`,
data-product schema normalize, and schema cache sync keep it. An object, array,
or empty string is HTTP 400, not dropped. The target shape does not have to
exist. The SDK still has no `references_shape` or `is_primary_key` field. Studio
has no picker. On a field with `references_shape`, set `reference_cardinality`
to `one`, `zero_or_one`, `one_or_more`, or `zero_or_more`. MCP
`SchemaFieldSchema` accepts it. **Meaning → Shapes** and **Edit shape** write
**References** and **Cardinality**. Cardinality is a suggestion at In Progress
and blocks Ready at the standard tier and above unless the org turns
`reference-cardinality` off. Graph sync reads `references_shape` as the target
node scope and does not resolve it to a data product. Postgres and MySQL source
foreign keys are still read from the database catalog as `references_shape` on
the connector cache. Bootstrap induction tables are single-table, so a declared
`references_shape` whose target is not in the same batch still resolves as not
in the induction batch.

Field-list cache (and therefore catalog-key induction) is only for `postgres`,
`postgresql`, `mysql`, and `mysql-source`. When those types have no usable
`entity_field_schemas` entry, induction **DEFERs** — it does not fall through to
sample inference. Databricks, Snowflake, Redshift, BigQuery, and Athena still
infer from samples. A column with FOREIGN KEY constraints to two tables is
refused at Test / listing / sync (`AMBIGUOUS_CATALOG_FK`); drop or fix the
duplicate constraint, then Test again so the cache can populate.

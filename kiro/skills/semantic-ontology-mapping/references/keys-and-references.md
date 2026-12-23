<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Keys and references (do not infer from `*_id` names)

Load this when you decide whether a field is an identifier or a reference, or a source catalog FK is refused (`AMBIGUOUS_CATALOG_FK`).

**Do not infer keys or relations from `*_id` names.** Semantic connect /
ontology induction treats a field as an identifier when it is a declared key
on the data-product schema path, or when Postgres / MySQL catalog PRIMARY KEY
flags are cached on the connector (`postgres`, `postgresql`, `mysql`,
`mysql-source`). Those four types DEFER without samples when the cache is
missing or stale. Databricks, Snowflake, Redshift, BigQuery, and Athena keep
sample inference. On the semantic connect path only, high-confidence bindings
still stay `needs_review` when any field mapping needs review. Org-wide
inference auto-accepts on threshold plus override conflict only. Declare
`references_shape` as a non-empty string. REST and MCP shape schemas, proposal
accept, apply, normalize, and schema cache sync keep it; an object, array, or
empty string is HTTP 400. The target shape does not have to exist. The SDK
still has no reference field, and Studio has no picker. Set
`reference_cardinality` (`one`, `zero_or_one`, `one_or_more`, or
`zero_or_more`) on every `references_shape` field. **Meaning → Shapes** and
**Edit shape** write it. Graph sync reads `references_shape` as the target
node scope and does not resolve it to a data product. Postgres and MySQL
source FKs are read from the database catalog. Duplicate FKs on one column
fail Test / listing / sync (`AMBIGUOUS_CATALOG_FK`); fix the source
constraint.

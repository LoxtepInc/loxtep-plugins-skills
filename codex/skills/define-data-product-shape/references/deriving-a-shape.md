<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Deriving a shape: types, nullability, identifiers, references

Load this when you decide required vs nullable, mark identifiers
(`is_primary_key`, `schema.key`), declare `references_shape`, or hit
`DeclaredKeyConflictError` / `AMBIGUOUS_CATALOG_FK`.

## How to derive a shape

- Nested fields, JSON types, required vs optional, and nullability. Optional is
  not the same as nullable. Schema inference
  (`platform-backend/dataproducts/lib/schema-inference.ts`) counts a missing key
  (`undefined`) against the 90% presence rule for `is_required`. A null value
  counts as present, sets `nullable` when any sample is null, and does not by
  itself clear `is_required`. A null-only field's JSON Schema type is
  `["string","null"]`. Output-contract `ContractField.nullable` is optional.
  Omitted, a null required value is violation kind `missing`. `false` reports
  kind `null`. `true` accepts null. An absent required key is kind `missing`. A
  null on a field with `required: false` is accepted. Definition status
  (`get_definition_status`, `run_definition_batch` with `action: status`,
  `GET /semantic-layer/product-definition?data_product_id=`) projects those
  flags onto `effective_shape.fields[]` only for names in
  `definition.properties`. `required` is true when that name is also in
  `effective_shape.definition.required` (the key must be present). A field
  already in `fields` but missing from `properties` keeps the stored flags.
  `nullable` is true when the property schema admits null: `type` as a string or
  array that includes `null`, an `anyOf` / `oneOf` null branch, or a `const` /
  `enum` that includes null. Required and nullable are independent: a required
  key may hold null. An empty property schema or one that only has annotations
  such as `description` does not say whether the value may be null. Status omits
  `nullable` on that field, keeps a stored `type` when one is already on the
  field row, and lists the property in `insufficient_constraints` (`field`,
  `path`) with blocker `insufficient_constraint`. Properties in
  `definition.properties` that are not already in `fields` are appended, with a
  type label such as `integer|null` when the property schema names a type. The
  stored definition object is unchanged. Shape apply and canonical-shape
  materialize persist the same flags. Inferred source shapes use the same
  summary. Those writers still throw when a property schema does not say whether
  the value may be null. When a field row includes `nullable`, it must be a
  boolean or apply/accept returns HTTP 400
  `nullable on field <name> must be a boolean`.
- Identifiers: mark those fields `is_primary_key` on the **data-product schema**
  path (`data_products.schema`, including REST/MCP shape `fields[]` that apply
  writes onto that snapshot). JSON Schema snapshots still drop `is_primary_key`
  and `schema.key`. Postgres and MySQL source catalog field lists (`postgres`,
  `postgresql`, `mysql`, `mysql-source`) keep `is_primary_key` (from the PRIMARY
  KEY constraint) and `references_shape` (from catalog foreign keys) on
  `connectors.metadata.entity_field_schemas`; those feed ontology induction
  (tier B) and, when promoted, write `schema.key` on the data product. Induction
  DEFERs without samples when that cache is missing for those types. Databricks,
  Snowflake, Redshift, BigQuery, and Athena still infer from samples. MongoDB,
  REST, and other connectors are unchanged. Declare a reference with
  `references_shape` (non-empty string: target shape name or canonical key).
  REST ShapeFieldSchema, MCP SchemaFieldSchema, proposal accept,
  apply_definition_proposal, data-product schema normalize, and schema cache
  sync keep it. An object, array, or empty string is HTTP 400. The target shape
  does not need to exist. The SDK still has no `references_shape` or
  `is_primary_key` field. Studio has no picker. Graph sync reads
  `references_shape` as the target node scope and does not resolve it to a data
  product. Also set `reference_cardinality` (`one`, `zero_or_one`,
  `one_or_more`, or `zero_or_more`) on every `references_shape` field. **Meaning
  → Shapes** and **Edit shape** write **References** and **Cardinality**. Do not
  treat a `_id` suffix as a key or foreign key. Postgres and MySQL source FKs
  are read from the database catalog. A column with FOREIGN KEY constraints to
  two tables is refused (`AMBIGUOUS_CATALOG_FK`); drop or fix the duplicate
  constraint before Test / listing / sync. If both `schema.key` and
  `is_primary_key` are present they must name the same fields; semantic
  bootstrap throws `DeclaredKeyConflictError` instead of unioning them.
  Recovery: (a) if a shape is applied, `get_definition_status` reports a
  `storage_key_conflict` blocker, and `apply_definition_proposal` or
  `apply_schema` with matching keys fixes it; (b) if no shape is applied, the
  only fix is `PUT /dataproducts/{id}` with a matching `schema.key`. MCP
  `update_data_product` does not accept `schema` and does not fix it.
  `catalog_refresh` does not repair `DeclaredKeyConflictError`. Tombstones and
  delete markers are their own record variants, not missing fields.
- Descriptions and sensitive-data classifications only when evidence supports
  them. Say so in `uncertainty` when it does not.
- Canonical targets, source-to-target field bindings, concept URIs
  (`urn:patch:…` is valid; a shape id `schema:{uuid}` is not), and relationship
  types. List unresolved gaps instead of inventing alignments.
- Record evidence refs. Structural similarity does not establish semantic
  equivalence. `concept_matches` ranks prior bindings and optional fold-in
  neighbours; it does not bind a field.

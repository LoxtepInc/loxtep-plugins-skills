<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Map one field on an unapplied org Shape (`shape_field_term`)

Load this when a published term should be proposed against one field of an org-level domain Shape before any product exists. For a product's own field meaning use `define-data-product-shape` (`submit_semantic_bindings_proposal`).

## Map one field on an unapplied Shape

A published term can be proposed against one field of the current domain Shape
version before any product exists. Call `loxtep_meaning` operation
`create_semantic_proposal`. Omit `data_product_id`.

```json
{
  "operation": "create_semantic_proposal",
  "proposal_type": "shape_field_term",
  "proposal_payload": {
    "schema_id": "<domain schema uuid>",
    "schema_version_id": "<current domain schema version uuid>",
    "field_path": "operation",
    "term_id": "<published term id>"
  }
}
```

`term_uri` may be sent instead of `term_id`, or with it when both name the same
published term. The draft stays `pending`. It does not publish the Shape, apply
it to a product, or bind the term. Read `mapping` and `disposition` on the
response, or list the same row with `list_semantic_proposals` and
`proposal_type` `shape_field_term`. A schema version that is not current is
refused. The REST body is the same on `POST /semantic-layer/semantic-proposals`.
The organization is the caller session.

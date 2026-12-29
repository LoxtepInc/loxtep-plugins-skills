<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# concept_matches (shape match and fold-in)

Load this when you read `concept_matches` from `get_definition_evidence` and
need how matches are ranked or why `fold_in` is unavailable.

### concept_matches

`get_definition_evidence` and `run_definition_batch` with `action: evidence`
include `concept_matches`. Status and proposal submit do not. REST
`GET /semantic-layer/product-definition` does not.

**Shape match (`fields`).** Unbound leaves from the applied Shape, else the
latest source schema. A declared container path is not listed. Ranked against
other products' `field_glossary_map` by name (full path score 1, last segment
0.7; `Customer_Email` equals `customerEmail`) and type (disagreement halves the
score). Support: one product 0.6, two 0.8, three or more 1. Up to five concepts
per field. Bound fields and fields with no match are omitted. `provenance` is
`prior_field_bindings`.

**Fold-in (`fold_in`).** `provenance` is `structural_fold_in`. Unbound field
leaves are resolved to glossary/thesaurus nodes, then
`POST /graph/organizations/{organization_id}/structural/fold-in` ranks
`ontology_class` neighbours (`catalog:read`, `ontology:read`). Suggestions only.
`available: false` with named `coverage_limitations` is expected when there are
no unbound fields, no field-match nodes, no API base URL, the graph POST fails,
`BITMAP_BUCKET_NAME` is unset, or the org has no structural index. Shape-match
`fields` still apply. Do not treat `available: true` as a binding.

A ranked fold-in against a live structural index was **not run**. See
[define-data-product-agent-session.md](../../../../docs/mcp/define-data-product-agent-session.md#concept_matches).

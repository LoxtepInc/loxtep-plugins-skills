<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Read glossary terms in Vocabulary (projections, ids, 409)

Load this when `list_terms` / `get_term` returns glossary projections
(`scheme: custom`, `glossary_term_id`, `linked_schema_fields`), a 404
`Thesaurus term not found`, or a 409 about a shared `canonical_key`.

## Flow — Read glossary terms in Vocabulary

`list_terms` (`GET /graph/organizations/{organization_id}/thesaurus`) returns
system field terms plus the organization's glossary projections.

- An org glossary term with no linked thesaurus row is listed as scheme
  `custom`. Its `term_id` is the glossary term id. The row includes `synonyms`
  (strings) and `linked_schema_fields` (objects with `schema_id` and
  `field_name`). Each synonym is also an alias with `system` `glossary_synonym`.
- A thesaurus row linked to that glossary term keeps its own `term_id` and
  carries the glossary `synonyms` and `linked_schema_fields`.
- `get_term` accepts a thesaurus `term_id` or a glossary term id. For a linked
  pair, both ids return the thesaurus row, and the row can include
  `glossary_term_id`, `synonyms`, and `linked_schema_fields`. An unlinked
  glossary term id returns the scheme `custom` projection above. An id that is
  neither a visible thesaurus row nor an org glossary term returns 404
  `Thesaurus term not found`.
- A `domain` filter, or a `scheme` other than `custom`, omits unlinked glossary
  projections. Deprecated glossary terms are omitted.
- An org thesaurus row that shares the glossary term's canonical key and is not
  linked to it fails the request with **409** when that row is already linked to
  a different glossary term, or when the definitions differ. The message names
  both ids and the canonical key:
  `glossary term <glossary term id> and thesaurus term <thesaurus term id> share canonical_key "<canonical_key>" and are not linked`.
  When that thesaurus row has no glossary link and its definition is blank or
  equal to the glossary definition, the read keeps the thesaurus `term_id` and
  attaches the glossary fields.
- A blank glossary name, malformed glossary `synonyms` or
  `linked_schema_fields`, or malformed thesaurus `aliases` fails the request. A
  glossary term with no `created_at` or `updated_at` fails the request. The
  error names the glossary or thesaurus term.

Example shape asserted by the glossary projection unit test for an unlinked
glossary term. These are fixture values from that test, not a live API response:

```json
{
  "term_id": "33333333-3333-4333-8333-333333333333",
  "glossary_term_id": "33333333-3333-4333-8333-333333333333",
  "canonical_key": "customer lifetime value",
  "scheme": "custom",
  "synonyms": ["CLV"],
  "linked_schema_fields": [
    {
      "schema_id": "44444444-4444-4444-8444-444444444444",
      "field_name": "clv"
    }
  ],
  "aliases": [{ "system": "glossary_synonym", "path": "CLV" }]
}
```

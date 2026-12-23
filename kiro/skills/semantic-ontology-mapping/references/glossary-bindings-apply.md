<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# apply_glossary_bindings resolution and errors

Load this when a person runs `apply_glossary_bindings` and it returns HTTP 422 `Unresolvable glossary target` or a 500, or you need how targets resolve. Agents get `needs_person_review` for this call.

`apply_glossary_bindings` uses `target_identifiers[0]` on
`metadata.semantic_mapping.entries` where `target_kind` is `glossary_term` and
`source_path` is set. A UUID matches the glossary term name or `term_id`. A
plain name matches the name. A miss of either creates a glossary term named that
key. An absolute IRI (`scheme:`, including `urn:patch:term:v1:*`) resolves
through the thesaurus (`term_uri`, then the SKOS canonical key; soft-deleted
rows are ignored) and must link a glossary term in the same organization.
Otherwise the call is HTTP 422 `Unresolvable glossary target: <key>`
(`error.details.term_key`; `WebError.kind` is `unprocessable`) and nothing is
written. That 422 is raised while resolving targets, before any write. When
every target resolves, the glossary term create, the annotation insert, and the
schema cache update commit in one database transaction. A failure in any of
those three rolls all three back and surfaces a `WebError` (HTTP 500, kind
`internal`) whose message is the failed step. The trust-mutation audit and the
`glossary_bindings_completed` event run only after that transaction commits.
`process-glossary-bindings-requested` uses the same function.

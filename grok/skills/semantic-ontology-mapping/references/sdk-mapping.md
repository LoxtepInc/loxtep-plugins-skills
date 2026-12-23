<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# SDK mapping (semantic-ontology-mapping)

Load this when you call the SDK instead of MCP for terms, shapes, ontology, proposals or bundles.

| Concern                           | SDK                                                                      |
| --------------------------------- | ------------------------------------------------------------------------ |
| Terms / sync / overrides          | `client.meaning.thesaurus.*`                                             |
| Domain shapes                     | `client.define.shapes.*` (`create` / `list` / `get` / `apply` / `align`) |
| Ontology concepts / relationships | `client.meaning.ontology.*` (`node_type: 'entity'`, not `'Entity'`)      |
| Proposal review                   | `client.meaning.proposals.*`                                             |
| Bundle import                     | `client.meaning.bundles.import`                                          |

Do not claim full MCP↔SDK parity for namespace mappings or
`resolve_semantic_gap` (still MCP-only).

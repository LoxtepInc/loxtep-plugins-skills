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


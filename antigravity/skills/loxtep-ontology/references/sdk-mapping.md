<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# SDK mapping (`client.meaning` / `client.define.shapes`)

Load this when you call the SDK instead of MCP for terms, concepts, overrides, namespaces or org shapes.


Prefer Phase D namespaces. Thesaurus CRUD + sync + enterprise overrides are on
`client.meaning.thesaurus`. Ontology concepts/relationships are on
`client.meaning.ontology`. Domain shapes (canonical schemas) are on
`client.define.shapes` (distinct from `client.define.schemas` data-product
schemas). Proposal review: `client.meaning.proposals`. Bundle import:
`client.meaning.bundles.import`.

| MCP `operation`                                                              | SDK                                                                         |
| ---------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| `list_terms` / `get_term` / `create_term` / `update_term` / `delete_term`    | `client.meaning.thesaurus.*` (same verb names)                              |
| `sync_vocabulary`                                                            | `client.meaning.thesaurus.sync_vocabulary({ … })`                           |
| `create_enterprise_override`                                                 | `client.meaning.thesaurus.create_enterprise_override({ … })`                |
| `list_ontology_concepts`                                                     | `client.meaning.ontology.list_concepts()`                                   |
| `get_ontology_concept`                                                       | `client.meaning.ontology.get_concept(concept_id)`                           |
| `create_ontology_concept`                                                    | `client.meaning.ontology.create_concept({ name, namespace, node_type, … })` |
| `update_ontology_concept`                                                    | `client.meaning.ontology.update_concept(concept_id, { … })`                 |
| `delete_ontology_concept`                                                    | `client.meaning.ontology.delete_concept(concept_id)`                        |
| `create_ontology_relationship`                                               | `client.meaning.ontology.create_relationship({ … })`                        |
| `get_ontology_relationships`                                                 | `client.meaning.ontology.get_relationships({ … })`                          |
| `create_schema` / `list_schemas` / `apply_schema` / align via `patch_schema` | `client.define.shapes.create` / `.list` / `.apply` / `.align`               |
| pack activate / status                                                       | `client.meaning.packs.*`                                                    |

MCP-only (no SDK method yet): `list_enterprise_overrides`,
`resolve_semantic_gap`, namespace-mapping CRUD.

```ts
const term = await client.meaning.thesaurus.create_term({
  canonical_key: 'customer_id',
  scheme: 'field',
  aliases: [{ path: 'customer.id' }],
});
const shape = await client.define.shapes.create({
  name: 'PersonIdentity',
  format: 'json-schema',
  fields: [{ name: 'email', type: 'string' }],
});
await client.define.shapes.align({
  schema_id: shape.schema_id,
  aligned_to_concept_uri: 'https://example.org/Person',
});
const concept = await client.meaning.ontology.create_concept({
  name: 'Customer',
  namespace: 'org.example',
  node_type: 'entity',
  description: 'Paying account holder',
});
await client.meaning.ontology.create_relationship({
  source_entity_type: 'org.example.Customer',
  target_entity_type: 'org.example.Order',
  relation_type: 'places',
});
```

Do **not** market a governed metrics/cube layer from this skill — meaning here
is terms, shapes, ontology graph types, namespace mappings, and packs.

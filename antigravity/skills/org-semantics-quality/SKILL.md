---
name: org-semantics-quality
description:
  Use when the user wants to define schemas, tag PII fields, manage quality
  rules, or govern data definitions at the organization level. Works across
  Products and Meaning. Not for catalog search — use discover-govern-lineage for
  that.
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/org-semantics-quality/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Schemas and quality rules

Define and manage schemas, PII classifications, and quality rules at the
organization level.

## When to use

- “Create/update **schema**”, “**list schema versions**”, “**tag PII**”
- “**Quality rule**”, “**test quality rule**”, “list quality rules”

## Prerequisites

- MCP auth. Operations are **organization**-scoped (no `project_id` for these
  facades in MCP scope map).

## Happy-path flows

### Flow — Schema lifecycle (domain shapes)

1. `create_schema` with `name`, `version`, `format`, `fields[]`, `definition`
   (optional `domain_id`) → returns shape ids. This authors a **domain shape**,
   not a data-product schema blob. Put `grain` (what one row is) and
   `temporal_mode` (`current_state`, `event`, `scd2`, or `as_of_snapshot`;
   `scd2` also needs `valid_from_field` and `valid_to_field`) on `definition`.
   On every `references_shape` field, set `reference_cardinality` to `one`,
   `zero_or_one`, `one_or_more`, or `zero_or_more`. A version update accepts
   `fields`, `definition`, or `status`.
   `PUT /semantic-layer/schemas/{schema_id}/versions/{schema_version_id}`
   refuses `fields` or `definition` on a non-draft version with HTTP 409
   `Only a draft version's fields and definition can change; this version is <status>. Open a new draft.`
   unless the only change is renaming misspelled JSON Schema keywords (for
   example `additional_properties` to `additionalProperties`) on `definition`,
   with no `fields` in the body. That spelling fix keeps the version id. A
   status-only change is allowed: `draft` to `active`, `active` to `deprecated`,
   and `deprecated` to `archived`. An update that omits `fields`, `definition`,
   and `status` is rejected with `fields, definition, or status is required`.
   `update_schema` writes that exact `schema_version_id` and writes
   `description` onto the Shape summary. `get_schema`, `list_schema_versions`,
   and `list_schemas` return that summary. `patch_schema` edits the other
   summary fields (name, lifecycle, owner, and alignment). A description-only
   `update_schema` leaves fields, concept bindings, and the JSON Schema
   definition unchanged. `add_schema_version` copies field concept bindings from
   the latest version onto the new one. A field with the same name and type
   keeps `concept_id` and `concept_status`, and `get_schema` on that version
   returns them. The field input has no `concept_id` or `concept_status`, and
   leaving them out does not clear a binding. A renamed field, or a field whose
   type changed, does not keep the previous binding. A new field has none.
   **Meaning → Shapes** Binding and **Edit shape** write the same fields.
2. `apply_schema` to pin the shape on a data product. Apply writes
   `data_product_schema_applications` and refreshes the catalog snapshot
   `data_products.schema`, including `schema.key` from `fields[].is_primary_key`
   on that data-product schema path. JSON Schema snapshots still drop
   `is_primary_key` and `schema.key`. Postgres and MySQL source catalog field
   lists keep `is_primary_key` (and `references_shape`) on the connector cache
   for induction; Iceberg still reads the data-product schema snapshot. If both
   `schema.key` and `is_primary_key` are present they must agree; semantic
   bootstrap throws `DeclaredKeyConflictError` instead of unioning them.
   Recovery: (a) if a shape is applied, `get_definition_status` reports a
   `storage_key_conflict` blocker, and `apply_schema` or
   `apply_definition_proposal` with matching keys fixes it; (b) if no shape is
   applied, the only fix is `PUT /dataproducts/{id}` with a matching
   `schema.key`. MCP `update_data_product` does not. `catalog_refresh` does not
   repair that. See
   [shape, application, and catalog snapshot](../../../docs/concepts/shape-application-catalog-snapshot.md).
3. Align the shape to a concept URI via `patch_schema` /
   `client.define.shapes.align({ aligned_to_concept_uri })`.
4. `tag_pii_fields` with `schema_version_id` and `field_names[]` before exposure
   rules.
5. `delete_schema` only when policy allows destruction.

### Flow — Data contract

1. `create_data_contract` on `loxtep_build` with `data_product_id`, `name`, and
   `schema_version_id` from the applied shape version.
2. `schema_version_id` is stored as `schema_ref`. It names the shape version. It
   does not write `schema.key`.

### Flow — Quality on definitions

1. `list_quality_rules` with `view: "owned"` (default) to see rows this Data
   Council / domain / product **owns**. Pass `view: "effective"` and
   `data_product_id` for the live merged set. `view=effective` requires
   `data_product_id`.
2. `create_quality_rule` / `update_quality_rule`. Create takes exactly one of
   `data_product_id` or `domain_id`. Product rows are additions, overrides, or
   suppressions — parents are not copied onto the product. `update_quality_rule`
   replaces `metadata` as a whole. To open Inbox tasks for recurring field
   findings from a workflow `single_value` node, include `metadata.inbox_task`
   (`enabled` default true, `threshold` 1–1000000, `window_minutes` 1–43200,
   optional `assignee_user_id`, `reopen_policy` `on_threshold` | `on_recurrence`
   | `never`). Invalid `inbox_task` is rejected. See
   [Quality & Governance](../../../platform-frontend/src/content/docs/guides/quality-rules.mdx).
3. `test_quality_rule` takes `quality_rule_id` only (no product filter). It
   reads the rule from `data_quality_rules` for the caller's organization and
   evaluates it against the latest live `quality_metrics` measurement for that
   rule's `data_product_id` (matched by `rule_id` or `metadata.rule_key`, never
   `metric_type` or `rule_name`). It returns `passed` (`score >= threshold`),
   `failed` (`score < threshold`), or `missing_measurement` when no live
   measurement exists yet or the rule is not product-owned (Council/domain
   rules). It does not dry-run sample records before deployment — deploy the
   `quality-rules/{id}.json` evaluator node and let live data flow first.

Catalog rules are definitions, not runtime evaluators. To measure them on live
data, the workflow that produces the data product must include and deploy one
`quality-rules/{id}.json` node for that product. The node reads the product's
output queue and evaluates the effective inherited and product-owned rules;
without it, `get_quality_score` remains unmeasured and the Quality tab shows
**Never**. Follow **`data-workflows` → Quality evaluation node (required for
live quality)**, deploy, send a batch, and confirm a measured score.

### Flow — Live inheritance and the quality-rules gate

Rules inherit live **Data Council → domain ancestors → product**.

- Override or suppress needs `allow_exceptions` on the inherited rule.
  `suppressed` requires `overrides_rule_id`.
- Empty `applies_to` on a Council-owned rule is org-wide. Empty `applies_to` on
  a domain-owned rule is that domain's subtree, not org-wide. A domain rule
  cannot replace a no-exception Council gate.
- The `quality-rules` promotion gate uses the effective set: each
  `blocks_promotion` rule is checked against **its own** `threshold`. Zero
  blocking rules is satisfied / `not_applicable`. Unmeasured blocking rules pass
  with `awaiting_live_measurement`. Seeded freshness windows: `flexible` = none
  (`freshness_hours` is `null`); `standard` = 48 hours; `strict` = 4 hours.
  Timeliness threshold is 95 on standard and strict.
- A failed effective-rules lookup throws. Readiness does not substitute a 3-rule
  or 80% gate.
- `awaiting_live_measurement` does not prove an evaluator is deployed. Check the
  producing workflow for `quality-rules/{id}.json`; catalog or Council rules
  alone never run.

## MCP mapping

| Area    | Tool            | `operation`                                                                                                                        | Scope        |
| ------- | --------------- | ---------------------------------------------------------------------------------------------------------------------------------- | ------------ |
| Shapes  | `loxtep_define` | `create_schema`, `list_schemas`, `get_schema`, `apply_schema`, `patch_schema`, `list_schema_versions`, `tag_pii_fields`, …         | organization |
| Quality | `loxtep_define` | `create_quality_rule`, `update_quality_rule`, `delete_quality_rule`, `list_quality_rules`, `get_quality_rule`, `test_quality_rule` | organization |

## SDK mapping

| Concern                    | SDK                                                                    |
| -------------------------- | ---------------------------------------------------------------------- |
| Domain shapes              | `client.define.shapes.create` / `.list` / `.get` / `.apply` / `.align` |
| Data-product schemas / PII | `client.define.schemas.get` / `.list` / `.tag_pii_fields`              |
| Quality                    | `client.define.quality.*`                                              |
| Terms (define meaning)     | `client.meaning.thesaurus.*`                                           |
| Ontology graph types       | `client.meaning.ontology.*` (`node_type` lowercase)                    |

**Define meaning** = terms + shapes. Ontology concepts are for graph types and
relationships — not the primary path for field vocabulary.

## Pitfalls

- **Shape → product and shape → concept — never product → concept.**
  `create_schema` authors a **shape**. `apply_schema` / Apply definition applies
  that shape to a product. Align the shape to a pack/org **concept** in Meaning.
  Do **not** bind Schema.org Product (or another concept) onto the data product
  — that is the wrong edge. See
  [docs/concepts/type-vs-pack-alignment.md](../../../docs/concepts/type-vs-pack-alignment.md).
- **`create_schema` creates a shape** — Meaning/Bind lists those authored Define
  schemas (`list_schemas` / `domain_schemas`) and pins them with `apply_schema`.
  The product row `data_products.schema` is the catalog snapshot Iceberg reads,
  including `schema.key`. It is not a second shape registry.
  `data_product_schemas` is gone. Pack concepts stay on Align (shape → concept).
  SDK: `client.define.shapes.*`.
- **Ontology relationships / thesaurus** for entity intelligence live under
  **`loxtep_meaning`** / graph APIs, not as a second schema store. SDK:
  `client.meaning.thesaurus` + `client.meaning.ontology`
  (`node_type: 'entity'`).
- **Catalog discovery** is **`loxtep_query`** (`discover-govern-lineage`
  Agent-Scope Skill).
- **403 / permission denied** — Schema and quality tools enforce RBAC
  (`schemas:*`, `quality:*`); session may be valid but role may not allow the
  operation.

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/org-semantics-quality.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/org-semantics-quality.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Fail-closed: this skill's facades are RBAC-governed and carry no data-mesh resource scope.
name: org-semantics-quality
description: Org schema and quality-rule governance — RBAC-governed; no data-mesh resource scope.
scope:
  data_products: []
  connectors: []
  workflows: []
  domains: []
  queues: []
permissions: {}
```

<!-- END loxtep skill-scope (skill-package-v1) -->

## Skill attribution (required)

MCP tool calls need a resolvable skill name. Prefer
`_metadata: { "skill_name": "org-semantics-quality" }`; otherwise the server
infers from the operation map or `X-Skill-Name`. Unresolvable calls are denied
(`MISSING_SKILL_ATTRIBUTION`). The skill name also drives scope checks.

## Auth

`loxtep-auth` / reconnect MCP for OAuth.

## References

- [User story catalog](../../../docs/skills-user-stories.md)

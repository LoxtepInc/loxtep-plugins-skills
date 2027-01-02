---
name: promote-data-product
description:
  Use when a data product should move along the semantic medallion axis (Raw →
  In Progress → Ready), not when changing lifecycle status (draft/active) or
  promoting CDLC/memory candidates. Runs the readiness checklist, remediates
  gates, and applies promote_data_product. Final Products readiness step before
  trusted cross-domain use.
license: MIT
metadata:
  platform: loxtep
  category: catalog
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/promote-data-product/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Promote data product medallion (Raw → In Progress → Ready)

## Vocabulary (do not conflate)

| Axis                                | Field / API                 | Values                                            | User words                   |
| ----------------------------------- | --------------------------- | ------------------------------------------------- | ---------------------------- |
| **Semantic medallion** (this skill) | `medallion` / `target_tier` | `bronze` → `silver` → `gold`                      | Raw → In Progress → Ready    |
| **Lifecycle status**                | `status`                    | `draft` \| `active` \| `deprecated` \| `archived` | Live / deprecated / archived |
| **CDLC / memory promotion**         | `list_promotion_candidates` | candidate review queue                            | Context artifact promotion   |

`active` ≠ Ready. A product can be **active** and still **Raw** (bronze).
"Promote to Ready" always means `promote_data_product` with `target_tier: gold`.

## When to use

- "Promote to Ready" / "In Progress → Ready" / "Silver → Gold"
- "Run the readiness check" / "what's blocking promotion"
- After definitions and data standards are in place. An outbound delivery
  workflow is optional for Ready.
- The Ready gate itself — last step before agents consume across domains

## When NOT to use

- Lifecycle `draft` → `active` (use data product update / Studio status)
- Memory/CDLC candidates (`list_promotion_candidates` / `promote_candidate`)
- CDLC artifact states (`transition_lifecycle`)

## Steps

1. Find products — `list_data_products`; read **`medallion`**, not only `status`
2. Run readiness checklist — `get_promotion_readiness` with the **same**
   `target_tier` you intend to promote to (`silver` or `gold`). Default is
   `silver`; Ready / `lineage-exists` only appears for `target_tier: gold`.
3. Remediate **required** (blocking) gates first — each unsatisfied prerequisite
   carries `guidance` pointing at the PKO step/skill that clears it
   - If readiness reports `no_quality_evaluator_deployed`, deploy the producing
     workflow so synthesis can add an evaluator in that deployment. Follow
     **`data-workflows` → Quality evaluation node**. Declare and deploy
     `quality-rules/{id}.json` only when deploy warns that it could not add one,
     or when you want to choose the node. If an older response only reports
     `awaiting_live_measurement: true`, do not call quality done. **No live
     quality evaluator yet** applies when deploy warned that it could not add
     one, or when the producing workflow has not been deployed again. A missing
     workspace file after synthesis has run is expected: the synthesized
     evaluator exists only in the deployment. Confirm a measured score after the
     next batch. An existing evaluator with no metrics is deployed and waiting
     for traffic.
4. Offer **advisory** gates as suggestions. They improve AI-readiness. Grain,
   cardinality, and temporal mode are suggestions at In Progress and block Ready
   when the org policy blocks them. `metric-grain-alignment` stays advisory. A
   grain mismatch is unsatisfied and does not block Ready.
5. Route to domain owner for approval when HITL applies — MCP `loxtep_review`
   (`list_pending`, `resolve`) or SDK `client.review.approvals.*` / CLI
   `loxtep approvals`
6. Apply — `promote_data_product` with `target_tier: silver` (→ In Progress) or
   `gold` (→ Ready), **once**. It only queues (`status: queued`) and records
   `metadata.promotion_request` on the product. The tool message says the
   promotion is queued. While that request is in flight, `get_journey_state`
   waits on `runtime` (`PROMOTION_QUEUED`); after 15 minutes with no tier change
   and no rejection it waits on a person (`PROMOTION_STALLED`: report it). Never
   promote again while it is queued.
7. Confirm — poll `get_data_product` (read-only) and verify **`medallion`** is
   `silver` or `gold` (not that `status` changed). A rejection is an active
   promotion alert (`PROMOTION_REJECTED`); a person clears its cause

## Pitfalls

- An empty `schema.fields` list fails Schema Version, Field Descriptions, and
  PII Classification. `metadata.schema_version` and product-level `pii_fields`
  are not a schema. Do not recommend a primary key, glossary binding, quality
  rules, or `promote_data_product` until `get_data_product` shows a non-empty
  `schema.fields`. The next step is **`define-data-product-shape`**
  (`submit_shape_proposal` → approve → apply), then re-read the product.
- When the org policy blocks them, Ready requires Shape waist fields: `grain`
  (seeded blocking from flexible), plus `temporal_mode` and
  `reference_cardinality` on every `references_shape` field (seeded blocking
  from standard). They are suggestions at In Progress. Clear them via
  `define-data-product-shape` (`submit_shape_proposal` or
  `revise_shape_proposal`, then apply) before `promote_data_product` with
  `target_tier: gold`.
- Ready also requires `concept-key-binding` at standard and strict: a primary
  key plus a glossary term, shape concept alignment, or enterprise overrides on
  divergent fields. Vacuous override coverage is not meaning.
- `metric-grain-alignment` is always advisory, so it never blocks Ready even
  when unsatisfied. It does not require metrics. The gate is satisfied only when
  no metrics are attached. Readiness compares each attached active metric's
  grain to the product Shape grain (same text, ignoring letter case and
  surrounding spaces). The gate is unsatisfied in three cases:
  - An attached metric id has no active definition in this organization
    (deleted, inactive, or unknown). Remediation:
    `Attached metric definition(s) not found or not active: <comma-separated ids>. Remove stale attached metric ids from this product (PUT attached-metrics with the ids to keep).`
    Stale ids do not hard-fail the readiness load or the data product list.
    Remove them with
    `PUT /dataproducts/dataproducts/{data_product_id}/attached-metrics` and body
    field `metric_definition_ids` set to the ids to keep. Leave stale ids out of
    that list; an empty list clears them. A stale id in the body is refused with
    400 `One or more metrics are not servable for this data product`
    (`metric not found or not active`) and the attached list is not changed. Any
    other id that is not servable for this product is refused the same way.
  - Active metrics are attached and the product grain is missing. Remediation:
    "Product grain is undeclared while metrics are attached. Declare Shape grain
    so metric grains can be verified."
  - An attached active metric has no grain or a different grain (including after
    the Shape grain changes). Remediation:
    `Attached metric grain must match product grain "<product grain>". Mismatched: <metric names>.`

  The readiness response then has `required: false`, `satisfied: false`, and
  remediation text. Report it as an advisory warning.

  Attaching a metric is separate. When the product Shape grain is declared, a
  metric with no grain or a differing grain is not servable and the attach is
  refused. A missing product grain is flagged `product_grain_missing` and does
  not by itself refuse the attach. Save the attached set with
  `PUT /dataproducts/dataproducts/{data_product_id}/attached-metrics` and body
  `metric_definition_ids` (`data_products:update`). List metrics the product can
  save with `GET /dataproducts/dataproducts/{data_product_id}/servable-metrics`.
  Those routes are the attach path. Quote the remediation sentences above as the
  warning. Leave this prerequisite's `guidance.api_ref` unused.

- Corrupt stored `semantic_metrics` makes `get_promotion_readiness` and
  `promote_data_product` error instead of counting as no attached metrics. The
  `metric-grain-alignment` gate is not silently satisfied. A REST 500 on those
  tools is `error_class` `execution` (tools/call HTTP 500), including when the
  message contains `must be` or `Expected `. A REST 503
  `Graph service temporarily unavailable` is `error_class` `unavailable`
  (tools/call HTTP 503). `promote_data_product` REST 422 (prerequisites not met)
  is a failed tool result with `error_class` `validation`. Missing or null
  `semantic_metrics`, or missing ids, still means no attached metrics.

- `get_definition_status` `identifier_present` means the applied shape marked
  `is_primary_key`. Iceberg reads `schema.key` on the catalog snapshot
  (`data_products.schema`). When `catalog_refresh` is set, re-apply that shape.
  A semantic binding, a contract `schema_ref`, or `query_trigger.primary_key`
  does not write the storage key.
- Definitions must be reviewed before running this — use
  `semantic-ontology-mapping` first
- Quality rules and the data contract are cleared by
  `procedure#establish-data-standards`, not here. Field descriptions and PII
  classification are read from the applied shape: clear them with a shape
  proposal (**`define-data-product-shape`**,
  `procedure#define-data-product-semantics`), not `enrich_schema_descriptions`
  (saves nothing) or `tag_pii_fields` (sets no classification).
- Semantic completeness (Ready): readiness scores it live when the stored score
  is missing or below the threshold. With no score, read readiness again; submit
  a bindings proposal only when a score is below the threshold. A failed
  effective-rules lookup throws. Readiness does not substitute a 3-rule or 80%
  gate.
- Ready gate `delivery-endpoint` (Consumption methods) is satisfied by the
  baseline data product trigger (`event_stream`). An outbound delivery workflow
  is optional and is **not** required to reach Ready.
- The Ready decision and a workflow deployment are separate. Promote when
  `get_promotion_readiness` shows the required gates satisfied. Step 3 deploys
  the producing workflow when readiness reports `no_quality_evaluator_deployed`,
  so synthesis can add an evaluator in that deployment. Declare a file only when
  deploy warns that it could not add one. That deploy starts measurement. It is
  not a Ready gate.
- `awaiting_live_measurement: true` leaves the quality gate satisfied. **No live
  quality evaluator yet** applies when deploy warned that it could not add one,
  or when the producing workflow has not been deployed again. A missing
  workspace file is expected once synthesis has run, because the synthesized
  evaluator exists only in the deployment. An evaluator with no metrics is
  waiting for traffic: the score arrives after the deployed workflow processes a
  batch, and readiness then reads it. A measured score below that rule's
  threshold blocks Ready.
- Which gates block is **per organization** (governance tier + per-policy
  `blocks_promotion`). Never assume the full checklist is mandatory; read
  `required` on each prerequisite
- Approval routes to the **domain owner**, not a generic admin
- Never call `list_promotion_candidates` for data-product Ready/In Progress —
  that tool is memory/CDLC only
- A replay of the same request (same data product, `target_tier`, and
  `requested_at`), including two writes at the same time, records one Promotion
  history row for a readiness re-check, an entity-IRI failure, invalid Ready
  bindings, a lost stage save, an In Progress catalog registration failure, a
  named completeness override that can't be used, a deprecated or archived
  product, an ontology validation block, or too few defined fields when the
  request did not name a completeness override. The request key is
  `medallion_promotion:{data_product_id}:{target_tier}:rejected:{requested_at}`.
  `GET /graph/promotions/{data_product_id}/audit` shows that key at
  `prerequisites[].details.idempotency_key` when the product was deprecated or
  archived, when ontology validation blocks the promotion, when too few fields
  are defined and the request did not name a completeness override, when the
  named override can't be used, or when In Progress catalog registration fails.
  A different `requested_at` is a different request.
- Ready gate `lineage-exists` needs an active catalog edge. Deploying a workflow
  with upstream wiring writes the edge (`derives_from`: `source_id` = the derived
  registration, `target_id` = the upstream registration; a connection uses
  `produces`) on the product's registration in the deployment instance's
  environment. That registration is the same id when the environment matches,
  and the sibling id after a cross-environment deploy. Check readiness and
  lineage on that registration. Writing JSON into
  `update_data_product.lineage` does **not** satisfy the gate. When readiness
  names a missing edge (source type, source id, relationship, and data product),
  redeploy that workflow or run the catalog-lineage-backfill migration. When a
  deployment after the wiring carries the warning
  `Catalog lineage was not recorded …` (`LINEAGE_EDGE_WRITE_FAILED`), do not
  redeploy: report it and let a person run the backfill once the cause is fixed.
  A manual edge is still `POST /dataproducts/lineage`. If the remediation says
  the wiring lookup failed, the lookup did not succeed. Do not treat that as
  "there is no wiring". Re-check with `get_promotion_readiness` +
  `target_tier: gold`.

## References

- Gate registry: `platform-backend/_core/src/medallion/promotion-gates.json`
- Concept: Semantic Medallion (Raw / In Progress / Ready)
- Previous step: **`data-product-modeling`** (register delivery interface)
- Full journey: **`loxtep-journey-orchestrator`**

## Implementation notes

- PKO: `procedure#promote-data-product-medallion` (P4)
- Follows `procedure#register-delivery-interface`, precedes
  `procedure#enable-agent-mcp-access`
- `hitl_gate: approval` — audience: `domain_owner`
- PKO graph:
  `platform-backend/graph/platform-pko/promote-data-product-medallion.jsonld`

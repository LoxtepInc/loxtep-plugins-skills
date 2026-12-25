<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# PKO procedure chain and engine detail

Load this when you need the platform procedure behind a journey stage, the
promotion-gate registry, how approval steps park, or the CDLC cross-track. For
"what do I do next", call `get_journey_state` (**`onboard-customer`**) instead.

## Procedure chain

| Stage | PKO procedure                              | Skill                                   |
| ----- | ------------------------------------------ | --------------------------------------- |
| P0    | `procedure#agent-session-bootstrap`        | `loxtep-auth`, `loxtep-mcp-session`     |
| P1    | `procedure#connect-external-system`        | `connect-external-system`               |
| P1    | `procedure#capture-connector-samples`      | `connect-external-system`               |
| P2    | `procedure#design-ingestion-workflow`      | `data-workflows`                        |
| P2    | `procedure#deploy-ingestion-workflow`      | `loxtep-deployments`, `data-workflows`  |
| P3    | `procedure#define-data-product-semantics`  | `define-data-product-shape`             |
| P3    | `procedure#materialize-iceberg-table`      | `loxtep-analytics`                      |
| P3    | `procedure#establish-data-standards`       | `org-semantics-quality`                 |
| P4    | `procedure#register-delivery-interface`    | `data-product-modeling`                 |
| P4    | `procedure#promote-data-product-medallion` | `promote-data-product`                  |
| P5    | `procedure#enable-agent-mcp-access`        | `loxtep-mcp-session`, `mcp-integration` |
| P6    | `procedure#govern-data-access`             | `governance-policies`                   |
| P7    | `procedure#maintain-ai-ready-asset`        | `discover-govern-lineage`               |

**Step → journey mapping:** P0–P2 = Connect and Products · P3–P4 = Products ↔
Meaning · P5 = Use enablement · P6–P7 = Organization governance and ongoing
Observe evidence. Inbox supplies human decisions across all phases.

Shared-meaning work (vocabulary, concepts, relationships) without a product uses
**`semantic-ontology-mapping`**, **`loxtep-semantic-layer`** and
**`loxtep-ontology`**; it is not a P3 step.

## Promotion gates

`procedure#establish-data-standards` and `procedure#register-delivery-interface`
run **before** promotion because their outputs are Ready (Gold) gates. Steps
that clear a gate declare `metadata.satisfies_gates`; whether a gate blocks is
per-org (`governance_policies.blocks_promotion`, seeded from the governance
tier). Registry: `platform-backend/_core/src/medallion/promotion-gates.json`.
Blocking gates come first; non-blocking ones are always still offered as
suggestions.

Ready is `get_promotion_readiness` plus `promote_data_product`. Clear gates
whose `required` is true. Unmeasured blocking quality rules do not block Ready.
A measured score below the rule's threshold blocks. Lineage is a catalog edge: a
deployment may record it, and a direct lineage write may record it. Deployment
policy is a separate decision and stays independent of Ready. Medallion (Raw/In
Progress/Ready = bronze/silver/gold) is orthogonal to lifecycle `status`.

## Approval steps

`hitl_gate: approval` steps are parked as `approval_request` records by the PKO
execution engine. Resolve via `loxtep_review` (`list_pending`, `resolve`) or
`client.review.approvals.*` in the SDK (`@loxtep/sdk@0.9.7+`; CLI:
`loxtep approvals`). Semantic proposals, product definition revisions, and
semantic packages have their own typed review operations; do not route them
through `list_pending` + `resolve`. After each approval,
`record_decision_trace`.

## CDLC cross-track

P3 feeds `procedure#bridge-dp-semantics-to-cdlc` and
`procedure#cdlc-memory-promotion-intake`. New-source semantics must **not**
`dependsOn` `procedure#cdlc-approve-and-deploy-artifact` (that gate deadlocks
first-source Inbox approval). Deployed glossary for promote is a P4
readiness/policy concern after the bridge, not a P3 start gate.

## Authoring surfaces

- **Bundle authoring (P2):** hosted projects use `save_workflow_bundle`.
  GitHub-linked projects commit → push → sync, with `save_workflow_bundle`
  `dry_run: true` as a validator only. Never `patch_workflow_graph` for new
  flows. Handoff from P1 = `connector_id` + samples → `data-workflows` Flow E.
  Delivery (P5) = Flow D (`data-product-trigger` head + Target at tail + grant,
  `workflow_type: "delivery"`).
- **CLI (code-first):** `ingest create` → `transform create` → `delivery create`
  → `lint` → commit + push → `push` / sync → `deploy`.
- **Platform graph:** loaded via the `graph-seed-platform-pko` bot for the
  system org; tenants read via `query_context` / federated `get_procedure`.
- **Master graph:**
  `platform-backend/graph/platform-pko/loxtep-data-to-ai-ready.jsonld`.

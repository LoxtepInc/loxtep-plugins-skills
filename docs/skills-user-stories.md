# User stories → Customer MCP (Loxtep monorepo index)

> **Product skill prose** in this repo is `.agents/skills/<slug>/SKILL.md`.
> `POST /ai/mcp/stream` publishes the 31 skills in `PLATFORM_SKILL_DEFINITIONS`
> (Skills over MCP, SEP-2640) from the AgentCore mirror of those files. Clients
> that do not load skills from the server install the same prose from
> `loxtep-plugins-skills` (`cursor/skills/`, `claude/skills/`, and the other
> client directories). Sync that checkout with
> `PLUGINS_SKILLS_ROOT=/path/to/loxtep-plugins-skills node scripts/sync-skills-to-plugins-skills.mjs`
> (`PLUGINS_SKILLS_ROOT` is required; there is no default sibling path).
>
> **Cross-tool workflow authoring (all MCP clients):**
> [loxtep-plugins-skills/docs/agent-workflow-authoring.md](../loxtep-plugins-skills/docs/agent-workflow-authoring.md)

Hosted endpoint: `https://mcp.loxtep.io/ai/mcp/stream` (dev:
`https://mcpdev.loxtep.io/ai/mcp/stream`).

Each story lists **primary skill** (where the narrative lives) and **supporting
skills**. Full operation index and MCP test harness live in
**`loxtep-plugins-skills/docs/skills-user-stories.md`**.

Platform PKO procedures: `platform-backend/graph/platform-pko/` · architecture:
`docs/architecture/agent-first-process-catalog.md`.

---

## Story index

### Connect

| ID  | Story                                                     | Primary skill                 |
| --- | --------------------------------------------------------- | ----------------------------- |
| S0  | Know who I am and which org I am in                       | `loxtep-mcp-session`          |
| S1  | Connect a SaaS store or API and bring data into a project | **`connect-external-system`** |
| S11 | Provision or list runtime instances                       | `loxtep-instances`            |
| S12 | Recover from auth failures on MCP                         | `loxtep-auth`                 |

### Products

| ID  | Story                                                      | Primary skill              |
| --- | ---------------------------------------------------------- | -------------------------- |
| S2  | Build a **data product** that unifies data across channels | `data-workflows`           |
| S4  | Define schemas, PII, and quality rules                     | `org-semantics-quality`    |
| S14 | Deploy projects and workflows to runtime instances         | `loxtep-deployments`       |
| S17 | Publish a data product as trusted after readiness checks   | **`promote-data-product`** |

### Meaning

| ID  | Story                                                          | Primary skill           |
| --- | -------------------------------------------------------------- | ----------------------- |
| S8  | Entity and decision intelligence and unified context retrieval | `loxtep-process-intel`  |
| S9  | Process graphs — CRUD, import/export, dependencies             | `loxtep-procedures`     |
| S13 | Manage ontology, vocabulary, and namespace mappings            | `loxtep-ontology`       |
| S15 | Search semantic layer, retrieve artifacts, check completeness  | `loxtep-semantic-layer` |

### Use

| ID  | Story                                            | Primary skill            |
| --- | ------------------------------------------------ | ------------------------ |
| S3  | Send data product updates to an external webhook | `data-workflows`         |
| S6  | Query mesh data with SQL / analytics             | `loxtep-analytics`       |
| S10 | Agent issues/goals/workstreams                   | `loxtep-agent-workspace` |

### Observe and Organization

| ID  | Story                                                          | Primary skill             |
| --- | -------------------------------------------------------------- | ------------------------- |
| S5  | Discover assets, lineage, evidence, governance                 | `discover-govern-lineage` |
| S7  | Snapshots, compare versions, reindex workspace, inspect queues | `loxtep-workspace`        |

### Cross-cutting

| ID  | Story                                                                  | Primary skill                                                          |
| --- | ---------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| S16 | Orchestrate Connect → Products ↔ Meaning → Use, with Inbox and Observe | **`onboard-customer`** (routed from **`loxtep-journey-orchestrator`**) |

---

## S1 — Connect external system (PKO P1)

| Field             | Detail                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Persona**       | Data engineer, integrator                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| **PKO**           | `procedure#connect-external-system` → `procedure#capture-connector-samples` → `procedure#design-ingestion-workflow`                                                                                                                                                                                                                                                                                                                                                                                                         |
| **Preconditions** | MCP auth; optional `project_id` for templates only (not required for org connector)                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| **Happy path**    | `list_connector_types` → inspect instance runtime when private → OAuth or `create_connector` → `test_connector` (no ingest) → optional `capture_samples` (authorized) → hand off to **`data-workflows`**                                                                                                                                                                                                                                                                                                                    |
| **MCP**           | `loxtep_connect` (`list_connector_types`, `create_connector`, `get_oauth_url`, `test_connector` + optional `instance_id`, `capture_samples`, `list_templates`, `apply_template`); runtime inspect: `list_instances`, `list_observe_bots`; MongoDB backfill reset: pause the runner bot first (MCP has no pause for that runner; Observe → Catalog → select the bot → Actions → Pause Bots), then `loxtep_build` `reset_backfill` or REST `POST /workflows/projects/{project_id}/connections/{connection_id}/reset-backfill` |
| **CLI**           | `loxtep connectors list`; `loxtep connectors test <id>`; `loxtep connectors capture-samples <id> --entity-type <name> [--limit N]` (never invent `loxtep connector test` or `loxtep connectors create`). MongoDB backfill restart: pause the runner in Observe, then `loxtep triggers reset-backfill <connection_id>`                                                                                                                                                                                                       |
| **Primary skill** | **`connect-external-system`** (private path also **`loxtep-instances`**, **`loxtep-deployments`**)                                                                                                                                                                                                                                                                                                                                                                                                                          |

---

## S2 — Design ingestion workflow (PKO P2 / Flow E)

| Field             | Detail                                                                                                                                                 |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Persona**       | Data engineer building an omnichannel data product                                                                                                     |
| **PKO**           | `procedure#design-ingestion-workflow` after P1 handoff (`connector_id` + samples)                                                                      |
| **Preconditions** | MCP auth; `project_id`; optional `connector_id` from S1 for SDK connection nodes in bundle                                                             |
| **Happy path**    | `get_entity_schemas` (`pattern: ingestion`) → compose `files` → `save_workflow_bundle` (`dry_run: true`) → fix errors → `save_workflow_bundle` persist |
| **MCP**           | `loxtep_build` (`get_entity_schemas`, `save_workflow_bundle`, `list_workflows`, `get_workflow`, `get_workflow_graph`, `create_data_product`, …)        |
| **Primary skill** | **`data-workflows`** (Flow E)                                                                                                                          |

---

## S16 — Journey orchestrator (Connect → Products ↔ Meaning → Use)

| Field             | Detail                                                                                                                                                 |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Persona**       | Agent or power user driving a data goal end-to-end                                                                                                     |
| **PKO**           | Master graph `loxtep-data-to-ai-ready.jsonld`                                                                                                          |
| **Happy path**    | Loop: `get_journey_state` → do `next_operation` with its skill → read state again. Stages: project → connect → ingest → define → quality → ready → use |
| **Cross-track**   | P3 hands off to CDLC via `procedure#bridge-dp-semantics-to-cdlc` and `procedure#cdlc-memory-promotion-intake`                                          |
| **Primary skill** | **`onboard-customer`** (router: **`loxtep-journey-orchestrator`**)                                                                                     |
| **Supporting**    | `connect-external-system`, `data-workflows`, `loxtep-deployments`, `define-data-product-shape`, `promote-data-product`, `governance-policies`          |

---

## S17 — Publish data product as trusted

| Field             | Detail                                                                                             |
| ----------------- | -------------------------------------------------------------------------------------------------- |
| **Persona**       | Data product owner, catalog steward                                                                |
| **PKO**           | `procedure#promote-data-product-medallion`                                                         |
| **Preconditions** | P3 semantics applied; domain owner available for HITL                                              |
| **Happy path**    | Readiness checklist → quality/glossary checks → domain-owner approval → MCP `promote_data_product` |
| **MCP**           | `loxtep_build`: `get_promotion_readiness`, `promote_data_product`; `loxtep_review` for approvals   |
| **Primary skill** | **`promote-data-product`**                                                                         |
| **Related**       | S4 (quality), S5 (lineage), **`loxtep-journey-orchestrator`**                                      |

---

## S18 — Verify a source-to-destination integration

Primary skill: **`loxtep-integration-verification`**. Use the named endpoints,
declared mapping/identity and complete or explicitly bounded coverage. Report
missing, extra, different and uncomparable records; retain snapshot limitations.
Count parity, samples and deployment status do not replace destination evidence.

## S19 — Recover or replay an existing integration

Primary skill: **`loxtep-replay-and-recovery`**. Choose native runner
resumption, selective repull, intentional rewind or table rebuild. Preserve
unrelated capture/consumer state, observe accepted jobs without duplicate
submissions, and verify the authorized destination outcome. Mutations hand off
explicitly to existing native execution skills.

## S20 — Diagnose stale data or failed materialization

Primary skill: **`loxtep-data-operations`**. Resolve runtime mappings and
inspect relevant errors and per-node progress. Separate stream delivery, Iceberg
materialization and endpoint correctness. An incomplete observation stays
unknown; follow queue pagination and actual native recovery contracts.

For usage, permissions and behavioral evaluation, see
[Data engineering playbooks](https://github.com/LoxtepInc/loxtep/blob/development/docs/data-engineering-playbooks.md).

## Skill clusters

| Skill `name`                      | Stories |
| --------------------------------- | ------- |
| **`connect-external-system`**     | S1      |
| **`loxtep-journey-orchestrator`** | S16     |
| **`onboard-customer`**            | S16     |
| **`promote-data-product`**        | S17     |

For the full S0–S15 narrative detail and MCP operation → skill index, see
**`loxtep-plugins-skills/docs/skills-user-stories.md`**.

---

## MCP operation → skill

| `operation`                                                                                          | Primary skill                 |
| ---------------------------------------------------------------------------------------------------- | ----------------------------- |
| `list_connector_types`, `create_connector`, `get_oauth_url`, `test_connector`, `capture_samples`     | **`connect-external-system`** |
| `list_connections`, `get_connection`, `test_connection`, `update_connection`                         | **`data-workflows`**          |
| `get_entity_schemas`, `save_workflow_bundle`, `list_workflows`, `get_workflow`, `get_workflow_graph` | **`data-workflows`**          |
| `deploy_project`, `deploy_workflow`, `list_deployments`, `get_deployment`                            | `loxtep-deployments`          |
| `get_promotion_readiness`, `promote_data_product`                                                    | **`promote-data-product`**    |
| `import_process_graph`, `export_process_graph`                                                       | `loxtep-procedures`           |

---
name: data-workflows
description:
  Use when the user wants to build, deploy, or operate data workflows and data
  products. Covers Connect (wiring sources into workflows), Products (building
  and deploying), and the handoff to Meaning. Always use save_workflow_bundle
  for new flows.
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/data-workflows/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Data mesh studio (Customer MCP)

> **Customer install surface:** clients that support Skills over MCP (SEP-2640)
> load this skill from `POST /ai/mcp/stream`. Other clients install it from
> [loxtep-plugins-skills](https://github.com/LoxtepInc/loxtep-plugins-skills)
> (`<client>/skills/data-workflows/`). Cross-tool authoring contract:
> [agent-workflow-authoring.md](https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/docs/agent-workflow-authoring.md).

End-to-end playbooks for **projects**, **workflow graphs**, **connections**
(**Triggers** at ingest head, **Targets** at delivery tail), **data products**,
and **delivery workflows** (`workflow_type: "delivery"`), plus **session**
context. Pair with **`connect-external-system`** for SaaS/API ingest (Shopify,
etc.) or **SDK connector** for programmatic ingestion, and
**`loxtep-workspace`** for runtime provisioning.

## Methodology (CRITICAL — two surfaces, one model)

| Surface              | Happy path                                                                                                  |
| -------------------- | ----------------------------------------------------------------------------------------------------------- |
| **CLI / code-first** | `loxtep ingest create` → `transform create` → `delivery create` → `lint` → `push` → `deploy`                |
| **MCP (primitives)** | `get_entity_schemas` → compose `files` → `save_workflow_bundle` (`dry_run: true` first) → `deploy_workflow` |

Outbound delivery happy path: `save_workflow_bundle` with
`workflow_type: "delivery"` and a **Target** connection
(`connections/{id}.json` + `connector_id`), then `deploy_workflow`. List
delivery workflows with `list_workflows`.

### Trigger vs Target

| Role        | Where                              | Bundle entity                               |
| ----------- | ---------------------------------- | ------------------------------------------- |
| **Trigger** | Connector at the **ingest head**   | `connections/{id}.json` with `connector_id` |
| **Target**  | Connector at the **delivery tail** | `connections/{id}.json` with `connector_id` |

`workflow_type` for outbound flows is **`delivery`** — never `consumption`.

## Agent authoring decision tree (CRITICAL — read first)

```
New flow / ingestion setup / "connect and ingest"?
  → get_entity_schemas (pattern: ingestion|enrichment|delivery)
  → Compose full files map (workflow.json + connections/ + transformations/ + data-products/)
  → save_workflow_bundle dry_run=true → fix errors → save_workflow_bundle dry_run=false
  → NEVER: patch_workflow_graph node-by-node for new flows

User editing open flow in Studio UI (tiny incremental change)?
  → patch_workflow_graph only

User wants a person to decide before the flow continues?
  → Existing flow: `loxtep approval add --workflow <id> --after <entity-id> --name <n> --channel inbox --timeout-hours 24`
    or `patch_workflow_graph` `add_node` (`entity_type: "approvals"`) plus `connect_nodes_labeled` label `approved`
  → New flow: `approvals/{approval_node_id}.json` inside `save_workflow_bundle`, after another node
  → Decide the waiting event in Inbox: `loxtep approvals list|approve|reject`
  → `requireApproval` on `defineDataWorkflow` prompts only during `loxtep test`

After connect-external-system (Connect)?
  → Require a passing `test_connector` and **user authorization** before ingest.
    `test_connector` is not ingest. `capture_samples` retrieves source rows.
  → list_connector_entities after Test: rest-api, file-transfer, mongodb-source,
    postgres (`postgresql` / `postgres-source`), mysql-source (`mysql`).
  → rest-api / file-transfer: apply_template (workflow / connector-ingestion) →
    set entities + schedule + how → save_workflow_bundle → deploy_workflow.
    Or `confirm_connector_entity_selection` (PKO fan-out per entity).
    Assessor fires the trigger. Do not add a scheduler. Do not pull without a workflow.
  → catalog packages with `workflow_runtime: "catalog_sync"` (today
    `audience-view` in unit tests): one concrete `sync_entity` on the
    connection (not `all` / `*`), then save + deploy. Deploy registers LeoCron.
    `run_trigger` can force a tick. See **`connect-external-system`** scheduled
    catalog sources. Packages that omit the flag stay connection-test only.
  → mongodb-source / postgres: `confirm_connector_entity_selection` (PKO fan-out).
    Postgres: prefer this over the database-cdc template.
  → mysql-source / mysql: confirm is not a MySQL path — start at
    get_entity_schemas, compose bundle
  → Other types: connector_id + samples — start at get_entity_schemas, compose bundle
  → Put the connector on a Trigger connection at the ingest head
  → Private-network connections keep `network_binding` on the org connector.
    Unset ingest stays on `connectors-private-512`. A set `runtime_memory_mb`
    selects `connectors-private-256`, `512`, `1024`, `2048`, or `custom`
    (**`loxtep-deployments`**, and Tune below)

User asks to "create a source/consumer data product"?
  → Design schema first (data-product-modeling) — NO create_data_product MCP call
  → Embed data-products/{id}.json in save_workflow_bundle files → deploy_workflow
  → Verify get_data_product shows workflow_id + deployment_bindings after deploy

User asks to deliver / push data out?
  → Delivery workflow: workflow_type "delivery" + Target connection at the tail
  → save_workflow_bundle → deploy_workflow; list with list_workflows

Starting any new flow?
  → create_project (or list_projects + reuse) FIRST — all workflow ops need project_id
  → Write workflows/{workflow_id}/... JSON files to disk in the repo
  → THEN save_workflow_bundle (reads files map built from local paths — not inline-only)
  → If GitHub-attached: local repo is source of truth; sync local → Loxtep project
```

**Data products are created by workflow design + deploy — not by
`create_data_product`.** Standalone MCP `create_data_product` produces orphan
design-time records without `workflow_id`, queues, or `deployment_bindings`.
Correct DPs carry `managed_by: "design-time"` and
`deployed_by: "workflow-deployment"` after deploy.

**Connection nodes** are slots (`key`, type, sync). Bind credentials per
environment with `bindings[]` (prefer `environment_key`; optional `instance_id`
for geo) and/or project `.loxtep/connection-bindings.json` — not two connectors
in one scalar `connector_id`. Legacy `connector_id` is the home-instance default
only. See ADR 0013 §5 / #4876.

Per-instance **source** policy (CDC, collection filters, and other
non-credential fields) is `configuration.source_settings`, not `bindings[]`.
Exact `instance_id` wins over `environment_key`. Entries cannot override
`custom_settings`, credentials, TLS CA, execution, or checkpoints. MongoDB `cdc`
in a source-settings entry is a top-level `configuration` field. Deploying a
consuming definition requires a platform release that includes the resolver. See
[`docs/workflows/instance-source-settings.md`](../../../docs/workflows/instance-source-settings.md).

**Data-product runtime slots** declare expected queues/bots/storage per env as
`runtime_slots[]` on the data-product entity (prefer `environment_key`; optional
`instance_id` for geo) and/or `.loxtep/data-product-runtime-slots.json`. Deploy
upserts `data_product_runtime_bindings` from those declarations and **fails
closed** if the target env is undeclared — do not treat DB-only bindings as the
package. See ADR 0013 §5 / #4877.

**Catalog sibling environments** declare which envs a logical product exists in
as `sibling_environments[]` on `data-products/{id}.json` (`environment_key`
only) and/or `.loxtep/data-product-siblings.json`. Same `logical_key` +
different `environment_key` are sibling catalog products (new UUIDs). Deploy
applies a matching env and **fails closed** if the target env is undeclared — do
not treat a catalog row created only at promote time as the package, and do not
copy stage runtime bindings onto prod. A product with no `sibling_environments`
keeps the legacy catalog path. Same-env geo stays on `runtime_slots[]`, not
`instance_id` here. See ADR 0013 §5 / #4878.

**Delivery-grant destination overlays** declare per-env destinations as
`destination_overlays[]` on `grants/{grant_id}.json` (prefer `environment_key`;
optional `instance_id` for geo) and/or
`.loxtep/delivery-grant-instance-overlays.json`. Each `destination_config` is
non-empty. `grant_id` is the subscriber id. Deploy upserts
`delivery_grant_instance_overlays` from those declarations and **fails closed**
if the target env is undeclared — do not treat DB-only overlays as the package,
and do not copy a stage destination onto prod. A grant with no declaration keeps
the existing resolve path. See ADR 0013 §5 / #4880.

**Webhook ingress bindings** declare per-env ingress as
`webhook_ingress_bindings[]` on a webhook-catch `connections/{id}.json` (prefer
`environment_key`; optional `instance_id` for geo) and/or
`.loxtep/webhook-ingress-bindings.json`. Optional `bot_id`, `output_queue`, and
`container_id` pin known handles; omit them when deploy fills them from
topology. A present empty pin is refused. Deploy upserts
`webhook_ingress_bindings` from those declarations and **fails closed** if the
target env is undeclared — do not treat DB-only rows as the package, and do not
copy a stage bot onto prod. A connection with no declaration keeps the topology
persist path. See ADR 0013 §5 / #4879.

**Connection nodes** reference org **connectors** via `connector_id` (legacy) or
`bindings[]` inside the bundle (`connections/{connection_id}.json`) — Trigger at
ingest head, Target at delivery tail.

### Quality evaluation node (required for live quality)

Catalog and Data Council quality rules are definitions; they do not execute by
themselves. Every workflow that produces a data product with effective quality
rules needs one `quality-rules/{id}.json` evaluation node for that product. That
single node covers the product's effective inherited and product-owned rules.

The node identifies the product with `data_product_id` and the producing
workflow with `workflow_id`, `project_id`, and `organization_id`. Set
`upstream_entity_id` to the node that writes the product's output queue and
`upstream_entity_type` to its entity folder (`connections`, `transformations`,
or `validations`). Deploy uses that relationship to subscribe the evaluator bot
to the live stream. The evaluator writes `quality_metrics`; `get_quality_score`
reads those measurements.

Without this workflow node, catalog rules may satisfy Ready as configured while
the Quality tab remains **Never** and no pass rate exists. Adding rules alone is
not activation: add the node, save the bundle, deploy the workflow, send a
batch, then confirm `get_quality_score` contains a measured metric.

## Project and local bundle files (CRITICAL — before building in Products)

**Every flow starts with a Loxtep project.** Workflows, connections, and data
products are **project-scoped** — you need `project_id` on all workflow MCP
calls.

| Step                  | Action                                                                                                                                                                   |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 0a                    | `list_projects` / `get_project` — reuse an existing project when appropriate                                                                                             |
| 0b                    | `create_project` when none exists — `{ "operation": "create_project", "name": "..." }`. Add `instance_id` when the organization has two or more live dedicated instances |
| 0c (optional)         | **Attach GitHub** — `update_project` with `github_*` fields (or `github_action` on `create_project`) so the Loxtep project links to the repo                             |
| 0d (code-first repos) | CLI bootstrap: `loxtep init` → `loxtep attach` — see **`loxtep-sdk`**                                                                                                    |

### Write bundles to disk — do not author inline-only

`save_workflow_bundle` writes to the resolved instance workspace bucket. Object
keys are
`organizations/{organization_id}/projects/{project_id}/workflows/{workflow_id}/`.
That is **server-side state** — not a substitute for files in the user's repo.
Optional `instance_id` (UUID) selects the bucket: explicit argument, then
session instance, then the canonical project resolve (the one live dedicated
instance with a deployment row, else stored `projects.instance_id`, else the
oldest live dedicated instance). A refused target fails the call and writes
nothing, including on `dry_run` (no fallback to the platform bucket).

| Correct                                                                                                               | Wrong                                                                                         |
| --------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- |
| Write JSON under `workflows/{workflow_id}/` locally → build the `files` map from those paths → `save_workflow_bundle` | Compose the entire `files` map only inside the MCP tool-call argument with **no local files** |

**Local layout** (repo root or code-first project root):

```
workflows/{workflow_id}/
  workflow.json
  connections/{connection_id}.json
  transformations/{transformation_id}.json
  validations/{validation_id}.json
  quality-rules/{quality_rule_id}.json
  data-products/{data_product_id}.json
  approvals/{approval_node_id}.json
```

An approval sits on an existing flow, after another node. The file needs `name`,
`approval_channel` (a label such as `inbox`), `timeout_hours` (1–168),
`workflow_id`, and `upstream_entity_id` pointing at the previous node. The next
node sets `upstream_entity_id` to the approval id, `upstream_entity_type` to
`approvals`, and `upstream_label` to `"approved"`. One approved edge is enough.
A rejected edge stays unset until someone adds it. An approval cannot be the
head of the flow. `remove_files` may list `approvals/{id}.json` or
`quality-rules/{quality_rule_id}.json`. New flows put that file in
`save_workflow_bundle`. `patch_workflow_graph` is only for a small edit on a
flow already open in Studio (`add_node` with `entity_type: "approvals"` and
`connect_nodes_labeled` with label `approved`).

When the project is **GitHub-attached**, the **repo is source of truth**: edit
locally, commit, then sync to the Loxtep project (`save_workflow_bundle` and/or
`loxtep` CLI — not API-only authoring). GitHub sync events use the
`workflows-github-sync-requested` queue (see **`loxtep-queue-tracing`**).

**Agent sequence:** project → write local files → dry-run save → fix → persist →
deploy.

## When to use

- **S0:** Confirm user and org (`get_current_user`, `get_current_organization`).
- **S2:** Create an **omnichannel** or unified **data product** across multiple
  sources in a project.
- **S3:** Author a **delivery workflow** (`workflow_type: "delivery"`) with a
  **`data-product-trigger` head**, a **Target** connection at the tail, and a
  **delivery grant** (Flow D) via `save_workflow_bundle` → `deploy_workflow`;
  list with `list_workflows`.
- User asks for **projects**, **flows**, **templates**, **data products**,
  **Triggers** / **Targets**, or composing/saving workflow bundles.
- The product did the wrong thing, or a command or operation should work
  differently: submit that with **`report-product-issue`**.
- **SDK / programmatic ingestion:** If the user wants to write events from their
  own code (not a SaaS connector), use the **`connect-external-system`** skill's
  **SDK Connector flow** (`connector_type: "sdk"`) to create the connector, then
  **`loxtep-sdk`** for SDK client usage. This Agent-Scope Skill handles the
  workflow graph and data products that receive those events.

## Prerequisites

- MCP login (`loxtep-auth` if JWT errors). For **permissions / 403** questions,
  use the **`loxtep-mcp-session`** Agent-Scope Skill (`get_current_user` →
  `permissions`).
- **Project-scoped** calls require `project_id` in the same payload as
  `operation`.
- **Org-scoped** data products: use `data_product_id` as required by each
  operation.

## How MCP calls work

1. **Tool name** — one of `loxtep_session`, `loxtep_connect`,
   `loxtep_workspace`, `loxtep_build` (primary for this skill), or
   `loxtep_observe` for deployment status.
2. **`operation`** — flat tool id (e.g. `list_workflows`).
3. **Other fields** — API args at top level next to `operation`.

## Happy-path flows

### Flow A — Session before work (S0)

1. `loxtep_session` → `{ "operation": "get_current_user" }`
2. `loxtep_session` → `{ "operation": "get_current_organization" }`

### Flow B — Project bootstrap (mandatory before any flow)

**Do this before connect, bundle authoring, or deploy.** Skip only when
`project_id` is already known and the project exists.

Treat domains and projects as consequential boundaries, not folders:

- Reuse the same project when ownership, repository/deployment lifecycle, and
  runtime changes are shared.
- Create another project in the same domain when execution or code lifecycle
  needs isolation but business vocabulary and semantic ownership remain shared.
- Create another domain only when semantic ownership, governance authority, or
  accountability genuinely differs. Cross-domain consumption requires a Ready
  upstream; In Progress is sufficient between projects in the same domain.
- When uncertain, recommend one domain and one project. Split only when a real
  boundary emerges.

Before creating anything, list existing domains and projects, recommend a
placement with a short rationale, and ask for confirmation before creating a new
domain. Never silently choose among multiple domains.

1. `loxtep_session` → `get_current_user` (confirm RBAC + org).
2. `loxtep_query` → `list_domains`, then `loxtep_workspace` → `list_projects`.
   Reuse when the user names an existing mesh project. Rows include
   `github_state` / `next_action` (hosted MCP cannot see local disk —
   `local_present` stays false).
3. If a distinct semantic/governance boundary is confirmed and does not exist,
   `loxtep_workspace` → `create_domain`; record `domain_id`.
4. If no suitable project exists: `create_project` with `name`, `domain_id`, and
   an optional `description`. When multiple domains exist, `domain_id` must
   reflect the user's explicit choice. When the organization has two or more
   live dedicated instances, also send `instance_id` for the instance that
   should own the project workspace. Omitting it does not create the project.
   Over hosted MCP, tools/call is HTTP 400 with `error_class` `validation`.
   Wrapper `error.details.code` stays `tool_failed`. Forwarded `details.code` is
   `ambiguous_instance`. REST `POST /workflows/projects` is HTTP 409 with
   `error.details.code` `ambiguous_instance`. One dedicated instance, or none,
   does not need `instance_id`. The value is stored once; `update_project` does
   not change it. An id that is not a live instance of the organization is HTTP
   404 `target_instance_missing` on hosted MCP tools/call (`error_class`
   `not_found`; wrapper `error.details.code` stays `tool_failed`; forwarded
   `details.code` is `target_instance_missing`) and on REST POST.
5. **Layer status before deep work:** `get_project_workspace_status` (or CLI
   `loxtep projects list` + `loxtep status`). If `next_action` is `clone` /
   `link`, run `plan_project_materialization` / plan `cli_commands` on the agent
   FS — hosted MCP never writes local paths.
6. **Optional — GitHub attach:** `update_project` with `project_id` and
   `github_*` fields (or pass `github_action` on `create_project`) to link the
   Loxtep project to the customer's GitHub repo. Required for repo ↔ platform
   sync workflows.
7. **Code-first repos:** run `loxtep init` and `loxtep attach` in the repo root
   (see **`loxtep-sdk`**) instead of hand-rolling paths when the CLI is
   available. After attach: **`projects list` + `status`**, then clone/link
   before ingest/deploy.
8. Record `project_id` — every subsequent workflow MCP call in this session uses
   it.

Optional template bootstrap (after project exists):

1. `loxtep_connect` → `list_templates` / `get_template`.
2. `apply_template` with `project_id`, `template_type`, `template_slug` — writes
   a starter bundle (still materialize/sync locally when GitHub-attached). After
   rest-api or file-transfer Test, use `template_type: workflow` and
   `template_slug: connector-ingestion`, then set entities / schedule / how,
   `save_workflow_bundle`, and `deploy_workflow`. Assessor decides fire time.

### Flow B2 — GitHub-attached repo (local → Loxtep sync)

When the project is linked to GitHub (step 4 above):

1. **Author locally** under `workflows/{workflow_id}/` — never inline-only MCP
   payloads.
2. **Commit** to Git when the user expects version control.
3. **Sync to Loxtep** — `loxtep lint` then
   `loxtep push --workflow-id <workflow_id>` (or `save_workflow_bundle` built
   from those files, dry-run first). This uploads local state to the org
   workspace store.
4. **Scoped deploy** — `deploy_workflow` for that `workflow_id` only. See
   **Display names** below. Do not use `deploy_project` or `loxtep deploy` for a
   one-workflow change.

The platform store and the repo are two copies; **GitHub-attached projects
expect the repo to lead** and sync pushes local → Loxtep.

### Display names (GitHub-backed projects)

The checked-in workflow package is the source of truth for every deployable
display name. Change a label only by editing those files, then lint, push,
scoped deploy, and read the names back.

| Label        | Declared in the package                                                                                                                                                                                                                                                                  |
| ------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Workflow     | `name` on `workflow.json`                                                                                                                                                                                                                                                                |
| Bot          | `name` on `connections/{id}.json`, `transformations/{id}.json`, `validations/{id}.json`, or `approvals/{id}.json`                                                                                                                                                                        |
| Product      | `name` on `data-products/{id}.json`                                                                                                                                                                                                                                                      |
| Output queue | `output_queue_display_name` on the node that owns the queue (`connections`, `transformations`, `validations`, `quality-rules`, `agents`, `approvals`). A data product may set it for its upstream writer's output queue when that writer leaves the field unset. The writer's value wins |
| Error queue  | `error_queue_display_name` on the same owning node. Approvals use it for the rejected queue. Agents keep `error_queue_name` as the queue id                                                                                                                                              |

Required path:

1. Edit the package files.
2. `loxtep lint --workflow <workflow_id>`
3. `loxtep push --workflow-id <workflow_id>`
4. `loxtep_build` → `deploy_workflow` with that `project_id`, `workflow_id`, and
   `instance_id`. `loxtep deploy` and `deploy_project` redeploy every workflow
   in the project. Do not use them to rename one flow.
5. Read back design-time names from the files (`get_workflow`,
   `get_data_product`) and runtime ids from `get_runtime_mapping` (`bot_ids`,
   `queue_ids`, `deployment_bindings`). A runtime label that is not in the
   package is not done.

Do not rename with `update_workflow`, `update_data_product` (`name`), or Observe
event-settings save. Those leave the runtime label out of source control.

When `output_queue_display_name` or `error_queue_display_name` is set, scoped
deploy writes that label onto the existing queue id (`overwrite_name`) and
leaves bindings, checkpoints, and bot pause state unchanged. When the field is
unset, deploy keeps the generated label (`{entity name} (output)`,
`(transformed)`, `(ingested)`, `(validated)`, `(approved)`, or `(error)`) and
does not replace a label already stored.

A data-product-trigger entry does not register a relay bot. A LeoCron row left
from an earlier relay is not part of the workflow. Scoped deploy does not rename
or remove it.

If the running platform rejects these fields or a scoped deploy does not apply a
declared label, stop and report that gap. Do not rename the queue through an
API.

**Regression.** After a scoped redeploy, the declared bot, product, and queue
labels are still the names in the package, queue ids and `deployment_bindings`
are unchanged, checkpoints are unchanged, and no other workflow has a new
deployment or an unpaused bot. `list_deployments` filtered to other
`workflow_id`s must not show a deployment started by this change. The unit check
is `scoped redeploy preserves declared labels` in
`platform-backend/_core/src/observe/registration-metadata.test.ts`.

### Flow C — Omnichannel data product (S2)

1. Ensure **project** exists (**Flow B**); ensure **connectors** exist per
   channel (see **`connect-external-system`**).
2. **Write** workflow bundle files locally under `workflows/{workflow_id}/`.
3. **`get_entity_schemas`** with `pattern: "ingestion"` (or enrichment/export as
   needed).
4. Compose / validate the **`files`** map from on-disk JSON. For every produced
   data product with effective quality rules, include one
   `quality-rules/{id}.json` node pointed at the product's upstream writer.
5. **`save_workflow_bundle`** (`dry_run: true` first, then persist).
6. `get_data_product` / `get_lexicon` to verify; `update_data_product` as
   needed.

### Flow D — Delivery workflow with Target connection (S3)

Outbound flows use **`workflow_type: "delivery"`** (never `consumption`). Author
a **Target** connection in `save_workflow_bundle`, then `deploy_workflow`. List
delivery workflows with `list_workflows`.

**CLI methodology (code-first):**

```bash
loxtep ingest create …        # Trigger at ingest head
loxtep transform create …     # optional reshape
loxtep delivery create …      # Target at delivery tail (writes local package)
loxtep lint
loxtep push                   # sync local → workspace (or save_workflow_bundle)
loxtep deploy
```

**MCP methodology (primitives):**

1. Ensure source data product exists and is deployed (`get_data_product` /
   `list_data_products`).
2. Ensure destination **connector** exists (`connect-external-system` →
   `connector_id`).
3. `get_entity_schemas` with `pattern: "delivery"`.
4. Compose delivery bundle locally under `workflows/{workflow_id}/`:
   - `workflow.json` with `"workflow_type": "delivery"`
   - Head: a **`data-product-trigger`** connection that references the published
     product (`source_data_product_id`: data product id (UUID); a name is
     rejected). Do **not** put a `data-products` entity at the head — that would
     take ownership of the publisher's product node.
   - Tail: **Target** `connections/{id}.json` with `connector_id`,
     `connector_mode: "outbound"`, and write policy on **`delivery_config`**
     (`table` or alias `destination_table`, `write_mode`, upsert `primary_key`,
     `insert_batch_size`, stream-read `batch_size`, `conflict_update`, optional
     `write_concurrency` / `pool_size`, optional `column_bind_kinds`, optional
     `source_operation_field`). Postgres outbound does **not** read `dest_table`
     (that alias is for other providers). Unset `insert_batch_size` defaults to
     **1000**; stream-read `batch_size` is not applied to SQL INSERT chunking on
     this path. INSERT statements are also capped at
     `floor(65535 / column count)` rows. Auth/transport stay on the org
     connector — do **not** put write-policy keys under `configuration`. Omitted
     `write_mode` defaults to `upsert`. An unrecognized `write_mode` is refused
     at save (`invalid_write_mode`, allowed values `append`, `upsert`,
     `replace`) and throws at delivery — it does not write rows.
     `insert_batch_size` is an integer from 1 to 10000. When it is unset, save
     writes the documented default **1000**. A value outside that range,
     including 0, is refused at save (`invalid_insert_batch_size`) and throws at
     delivery. The same resolver serves the org-connector insert action
     (`custom_settings.insert_batch_size`) and this Target. A per-call
     `options.batch_size` is an insert override with the same rules. Stream-read
     `batch_size` is never the INSERT size. For a Postgres destination with
     stream `batch_size` greater than 1, the reader also stops at a fixed **~2
     MiB** byte budget (whichever first); that budget is not user-configurable.
     `write_concurrency` is an integer 1–32 (unset is **1** at delivery; save
     does not fill this default). Out of range is refused at save and throws at
     delivery. Unset `pool_size`, or a value that is not a number, is **max(2,
     write_concurrency)**; an explicit number that is not an integer, or a value
     smaller than `write_concurrency`, throws at delivery (not range-checked at
     save). Per-destination `primary_key` lanes keep per-key order /
     last-write-wins; each lane commits on its own. `column_bind_kinds` maps
     destination columns to `sql_array`, `json`, or `scalar`. When set it is
     used on every batch and the catalog lookup is skipped; unlisted columns
     bind as scalar; unset keeps the catalog lookup. An invalid map is refused
     at save and throws at delivery. Optional `source_operation_field` values
     are `insert`/`backfill`/`update`/`replace`/`delete` (untagged = insert).
     The field is stripped from SQL and is not allowed in `primary_key`. It
     requires `write_mode` upsert, a `primary_key`, and no `column_mapping` /
     `conflict_update` / `stale_guard_column` / `update_columns` (throws at
     delivery; save only checks a nonempty string). Tombstones delete;
     `update`/`replace` update then insert missing keys; other live rows insert
     and refresh changed conflicts; a `delete` that still carries a live
     document is written.
   - **`mongodb-destination`** (alias `mongodb_destination`) is an outbound
     Target: `connector_type: "mongodb-destination"`,
     `connector_mode: "outbound"`. It runs in the customer VPC on
     `connectors-private`. Credentials are SSM refs
     (`custom_settings.connection_string`, optional `custom_settings.tls.ca`).
     Set `configuration.custom_settings.database`. `delivery_config` keys:
     `collection` (required); `key_fields` (default `["_id"]`; any other key
     needs a unique non-partial index on exactly those fields, checked on every
     batch); `revision_field` (default `"_loxtep_revision"`, cannot be a key
     field); `soft_delete_field` (default `"_deleted"`, cannot be a key field);
     `delivery_enabled` (default `false` — the reader registers paused until
     `true`; if it is resumed while `false`, events fail to the error queue and
     nothing is written). Execution is `single` or unset, or `partitioning` with
     one instance per partition, `dynamic_fanout` off, and `key.fields` under
     `key.` whose `on_missing` is not `"event_id"`. Deploy refuses every other
     layout (`NodeExecutionValidationError`). Extended JSON event contract
     (`upsert`, `patch`, `soft_delete`, `delete`), handoff via
     `set_node_checkpoint`, rollback, and Stage verification:
     [`docs/connectors/mongodb-destination.md`](../../../docs/connectors/mongodb-destination.md).
   - Optional transforms between head and Target. When present, the Target’s
     `upstream_entity_id` / `upstream_entity_type` must point at the last
     transform (not the trigger). Deploy registers source connections, then
     mid-graph producers by upstream order, then the Target (and any other
     consumer connection) reading that producer’s output queue. Delivery grant
     embedding walks that chain back to the trigger’s `source_data_product_id` —
     do not expect the transform id itself to be the grant key.
5. `save_workflow_bundle` (`dry_run: true` → fix → persist).
6. **Delivery grants (required for outbound writers):** declare
   `grants/{grant_id}.json` (or `project_files` / `save_delivery_grant`) with
   `data_product_id`, consumer (`party_subject_type` + party id — e.g. domain,
   or `consuming_project_id` when the principal is one consuming project; that
   id differs from the containing `project_id`), `access_method` (e.g.
   `export`), and destination `connection_id`. Per-env destinations are
   `destination_overlays[]` on that grant (prefer `environment_key`) and/or
   `.loxtep/delivery-grant-instance-overlays.json`. Save materializes the
   subscriber into `data_product_subscribers`. Deploy upserts the overlay that
   matches the target env and fails closed when a declared grant omits that env.
   Prefer MCP `list_delivery_grants` / `get_delivery_grant` /
   `save_delivery_grant` / `update_delivery_grant` over direct REST grant calls.
7. `deploy_workflow` (Flow H) — embeds the active grant into outbound Target
   writers (D6). Grant changes need a redeploy to refresh the writer snapshot.

**Copy-paste MCP (`dry_run: true` first).** Paths are relative to
`workflows/{workflow_id}/`. Do not prefix `files` keys with `workflows/{id}/`.
Do not set top-level `role: "Target"`.

```json
{
  "operation": "save_workflow_bundle",
  "project_id": "44444444-4444-4444-8444-444444444444",
  "dry_run": true,
  "files": {
    "workflow.json": {
      "workflow_id": "11111111-1111-4111-8111-111111111111",
      "organization_id": "33333333-3333-4333-8333-333333333333",
      "project_id": "44444444-4444-4444-8444-444444444444",
      "name": "Customer webhook delivery",
      "template_id": "990e8400-e29b-41d4-a716-446655440000",
      "workflow_type": "delivery",
      "domain_id": "55555555-5555-4555-8555-555555555555",
      "status": "active",
      "created_at": "2026-10-26T00:00:00.000Z",
      "updated_at": "2026-10-26T00:00:00.000Z"
    },
    "connections/11111111-1111-4111-8111-111111111201.json": {
      "connection_id": "11111111-1111-4111-8111-111111111201",
      "organization_id": "33333333-3333-4333-8333-333333333333",
      "project_id": "44444444-4444-4444-8444-444444444444",
      "workflow_id": "11111111-1111-4111-8111-111111111111",
      "key": "from-customer-360",
      "name": "From customer_360",
      "type": "data-product-trigger",
      "status": "active",
      "upstream_entity_id": null,
      "configuration": {
        "source_data_product_id": "66666666-6666-4666-8666-666666666666"
      },
      "created_at": "2026-10-26T00:00:00.000Z",
      "updated_at": "2026-10-26T00:00:00.000Z"
    },
    "connections/11111111-1111-4111-8111-111111111202.json": {
      "connection_id": "11111111-1111-4111-8111-111111111202",
      "organization_id": "33333333-3333-4333-8333-333333333333",
      "project_id": "44444444-4444-4444-8444-444444444444",
      "workflow_id": "11111111-1111-4111-8111-111111111111",
      "key": "customer-webhook-target",
      "name": "Customer webhook target",
      "type": "webhook",
      "status": "active",
      "connector_id": "77777777-7777-4777-8777-777777777777",
      "connector_mode": "outbound",
      "upstream_entity_id": "11111111-1111-4111-8111-111111111201",
      "upstream_entity_type": "connections",
      "configuration": {
        "method": "POST",
        "headers": { "X-Source": "loxtep" }
      },
      "delivery_config": {
        "endpoint_url": "https://app.example.com/hooks/customer-update"
      },
      "created_at": "2026-10-26T00:00:00.000Z",
      "updated_at": "2026-10-26T00:00:00.000Z"
    }
  }
}
```

Then grant (`data_products:manage`) and deploy:

```json
{
  "operation": "save_delivery_grant",
  "project_id": "44444444-4444-4444-8444-444444444444",
  "grant_id": "11111111-1111-4111-8111-111111111203",
  "data_product_id": "66666666-6666-4666-8666-666666666666",
  "party_subject_type": "domain",
  "domain_id": "55555555-5555-4555-8555-555555555555",
  "access_method": "webhook",
  "connection_id": "11111111-1111-4111-8111-111111111202",
  "status": "active"
}
```

```json
{
  "operation": "deploy_workflow",
  "project_id": "44444444-4444-4444-8444-444444444444",
  "workflow_id": "11111111-1111-4111-8111-111111111111"
}
```

### Flow F — Enrich/stage from an existing data product (enrichment workflow)

To build a **derived/staging** data product whose source is **another data
product** (e.g. dbt-style staging over an ingested product), the workflow is
`workflow_type: "enrichment"` and its **head node must be a
`data-product-trigger` connection**.

Canonical reference:
[`docs/workflows/cross-workflow-enrichment.md`](../../docs/workflows/cross-workflow-enrichment.md).

**Required configuration (trigger connection only):**

| Field                                  | Required | Notes                                      |
| -------------------------------------- | -------- | ------------------------------------------ |
| `type` / `connector_type`              | yes      | `data-product-trigger`                     |
| `configuration.source_data_product_id` | yes      | data product id (UUID); a name is rejected |

**Anti-patterns (do not use):**

- **`configuration.source_queue`** — ignored at deploy; validation rejects it.
- **Plain `data-products` head node** — logical only; no runtime queue feeds
  transforms.
- **`sdk` connection as source** — producer only; does not read another
  product's stream.
- **Deploy enrichment before source DP** — bound queue comes from the producing
  workflow's deploy.
- **Inline multi-supplier fan-in inside ingestion** — ingestion allows one tail;
  use Flow I instead.

1. **Deploy the producing (ingestion) workflow first** and confirm the source
   data product has `deployment_bindings.queue_name` (`get_data_product` or
   `get_runtime_mapping` on the ingestion workflow).
2. **`get_entity_schemas`** with `pattern: "enrichment"`.
3. Compose enrichment bundle: `data-product-trigger` connection + transforms +
   sink `data-products` node; wire `upstream_entity_id` chain. When the sink has
   effective quality rules, include one `quality-rules/{id}.json` node pointed
   at the node that writes the sink's output queue.
4. **`save_workflow_bundle`** (`dry_run: true` then persist).
5. **Deploy enrichment** (`deploy_workflow`).

The **`data-product-enrichment`** workflow template scaffolds this exact shape:
https://github.com/LoxtepInc/loxtep-project-template
(`templates/workflows/data-product-enrichment/`) (default transform: built-in
`derived_columns`).

**`zip_arrays`** — use when a source (e.g. Open-Meteo) returns parallel arrays
under one object (`daily.time`, `daily.temperature_2m_max`, …) and the product
needs one event per index. Config: `source_path`, `index_field`, optional
`index_as`, `include_fields`, `carry_fields`, and optional `primary_key` (a
non-empty list of unique field names). `source_path` may be dotted
(`hourly.data`); runtime and schema inference both walk that path. Schema
inference refuses instead of inventing `{type:'string'}` columns when the path
is missing or not an object, a carry field is missing, or a listed field is
missing, not an array, or an array without an `items` schema
(`SOURCE_PATH_MISSING`, `SOURCE_PATH_NOT_OBJECT`, `CARRY_FIELD_MISSING`,
`FIELD_MISSING`, `FIELD_NOT_ARRAY`, `SCHEMA_ITEMS_MISSING`). A deployed
transformer whose stored `input_schema` is stale fails on those codes (event
goes to the error path) instead of passing a bogus schema. `primary_key` names
output fields (`carry_fields`, `index_as`, or a zipped array) whose values, in
list order, are joined with `|` into `lx__id` on each emitted event (latitude +
longitude + `obs_date` → `40.71|-74.01|2026-01-01`). Key parts may be any
scalar: string, finite number, boolean or bigint. Objects and arrays are
refused, and so are missing, blank, non-finite and `|`-containing parts. A null
carry field is refused as `CARRY_FIELD_NULL` before key stamping — even when
that field is listed in `primary_key` (not `PRIMARY_KEY_PART_MISSING`). A null
on a zipped array used as a key part is still `PRIMARY_KEY_PART_MISSING`. If an
upstream event already carries `lx__id`, you must declare `primary_key` —
without it the split is refused (`LX_ID_WITHOUT_PRIMARY_KEY`). Carrying or
zipping `lx__id` itself is refused (`LX_ID_CARRIED`). With `primary_key` it also
refuses a listed field that is not an output field, and duplicate stamped keys
across emitted events. An incoming `lx__id` is accepted when it equals the
stamped key. It is refused only when it disagrees. All of those refusals, plus
mismatched lengths, missing/non-array fields, an empty index, null or duplicate
index values, mixed-type index values (`INDEX_MIXED_TYPES`), and a
present-but-null carry field (`CARRY_FIELD_NULL`), go to the error queue — no
silent drop. Preview (`loxtep_build` `preview_transform` and
`POST /workflows/projects/{project_id}/preview/transformation`) returns those
labelled refusals as `transformed_event: null` and
`errors: [{ message, code, field }]` (REST HTTP 200) instead of a generic
failure or 500. MCP `preview_transform` takes optional `instance_id` and, when
`transform_config` is omitted, reads the saved node from that instance workspace
(the same workspace `get_workflow_graph` reads). Omit `instance_id` to use the
session or project binding; an ambiguous dedicated instance is refused. REST
preview has no instance selection. `explode_array` cannot zip parallel arrays:
it splits one array field and copies the others whole.

**`explode_array`** — one event per element of a single array field. Set
`operation_config.on_empty` (`drop` | `keep_original` | `error`); it is required
and has no default. Missing or unknown `on_empty` is refused at validation
(`INVALID_CONFIG` from `validateTransformConfig`, `save_workflow_bundle`,
`TransformService.execute`) and at runtime (`ON_EMPTY_REQUIRED` from
`explodeArray`). `drop`: empty array emits no events (`dropped: 1`,
`drop_reason: 'empty_array'`; transformer logs `Transformer dropped events`).
`keep_original`: the source event passes through unchanged. `error`: refused
with `EMPTY_ARRAY` (event goes to the error path). A non-array `field` fails the
event (`INVALID_TYPE`); it does not pass through with `errors[]`.
`preview_transform` (MCP optional `instance_id`; REST preview has no instance
selection): `drop` on empty → `transformed_events: []`, `event_count: 0`;
`keep_original` → the source event as the one `transformed_events` item;
`error`, `INVALID_TYPE`, and missing `on_empty` throw (`success: false`; REST
422). `TransformService` wraps those runtime `ExplodeArrayError` codes as
`EXECUTION_ERROR`. Minimal config:

```json
{
  "transform_type": "explode_array",
  "operation_config": { "field": "items", "on_empty": "drop" }
}
```

See `get_entity_schemas` → transformation `transform_type` enum and GET
`/workflows/transforms/types`.

Scenario 2 runbook (transform derivation → queryable sink):
[`docs/runbooks/transform-enrichment-scenario-2.md`](../../docs/runbooks/transform-enrichment-scenario-2.md).

#### Flow F+ — SQL derivation (`query_trigger`, D14)

For **on-demand / scheduled SELECT** over warehouse catalog views (not per-event
transforms, not Store projections):

**Shape:** enrichment workflow with `trigger.query_trigger` (no
`data-product-trigger`, no `sql_materialize` transform — that type was removed).
Deploy registers the instance producer; rows land on the first-hop / sink queue
and follow the normal rstreams → transform-to-iceberg path. Pin every current
product the SELECT reads: `data_product_id` plus optional
`input_data_product_ids` (unique UUIDs; must not include `data_product_id`).
Scheduled materialize and `run_query_trigger` withdraw sink keys the SELECT no
longer returns. Preview does not write.

**Unique identifier (refuse the call):** `preview_query_trigger` and
`run_query_trigger` concatenate the source values named by `primary_key` with
`|` into `lx__id` (city + obs_date → `Austin|2024-06-15`). They refuse when any
of those values is missing, empty, `null`, or an object. Do not concatenate
blanks into a fake `lx__id` (`Austin|`). `query_trigger.primary_key` is that
source-field list for the SQL trigger. It does not set the product storage key.

The product storage key is one identity. Fields marked `is_primary_key`,
`schema.key` (that same list, in field order), and the primary entity
`natural_key` (those names joined with commas) name the same fields. Applying a
shape writes `schema.key`. A semantic binding or a contract does not. The
Iceberg writer joins those source values with `|` and stores the row under
`lx__id`. `lx__id` is not a field to pick. When `schema.key` is absent, the
`is_primary_key` flags are the key. A fielded schema with neither fails PUT,
Iceberg enable, sync, and rebuild. A `schema.key` that disagrees with those
flags is rejected. Do not invent a uniqueness column, fill in a missing value,
or coerce an empty date to `1970-01-01` / unix 0.

1. Author an enrichment workflow with
   `trigger.query_trigger: { data_product_id, input_data_product_ids?: [other current product UUIDs the SELECT reads], query: "SELECT city, obs_date, temp_max FROM ...", primary_key: ["city","obs_date"], schedule?: "rate(1 hour)" }`.
   `primary_key` names source values concatenated into `lx__id`. Do not SELECT
   an `id` column as the key. `_eid` is only the queue event id — never the
   business key. `input_data_product_ids` must not include `data_product_id` or
   duplicates. At registration/deploy every warehouse table the SQL reads must
   be pinned (`data_product_id` or `input_data_product_ids`), else
   `Warehouse table "<name>" is data product <id> and was not pinned. Include <id> in input_data_product_ids.`
   An unused pin fails:
   `Pinned data product <id> is not read by the SQL. Remove <id> from input_data_product_ids or reference its warehouse table.`
   The primary product must be read:
   `Primary data product <id> is not read by the SQL.` Deploy records
   `derives_from` lineage from the sink to each pinned input.
2. Template: https://github.com/LoxtepInc/loxtep-project-template
   (`templates/workflows/sql-query-enrichment/`).
3. Sink is a normal queue-backed data product. Deploy binds the queue only.
   Iceberg is a separate enable: `loxtep_observe` → `enable_iceberg_table` with
   `_metadata.skill_name: "data-workflows"` after the storage identity is set
   (`schema.key` / `is_primary_key`). Omit `backfill_from` to skip history
   replay. Do not `POST …/iceberg`. Writers skip until config sync succeeds.
4. **`save_workflow_bundle`** → **`deploy_workflow`** (registers query_trigger
   producer, not shared `transformers-*`). Enable Iceberg on each source you
   will scan before running the query. Existing query-trigger workflows must be
   redeployed after this release so the sink is baked into `warehouse_tables`.
5. **`preview_query_trigger`** (dry SELECT sample) then **`run_query_trigger`**
   (emit rows to the sink queue) or wait for the cron schedule. Both read the
   workflow from the selected instance workspace. Optional `instance_id` picks
   it; omitted uses the session or project binding. Load failure:
   `Failed to load workflow <id> on instance <id|(none)>`. Both refuse unless
   every source value that would go into `lx__id` is already a non-empty scalar
   on each row. Both also refuse a warehouse read whose `status` is not
   `completed`: a parquet-fallback **partial** Iceberg read is
   `SQL preview refused a partial Iceberg read` (preview) or
   `Query trigger inspect refused a partial Iceberg read` (run) — the bot is not
   triggered. Other non-completed statuses (failed timeout, DuckDB
   `memory limit exceeded` as `query_error`, cancelled) return
   `SQL preview failed` / `Query trigger inspect failed` with the warehouse
   `error` string as `message`. Preview does not write. Scheduled materialize
   and `run_query_trigger` add or update rows by `lx__id` and withdraw sink keys
   the SELECT no longer returns (`deleted: true`). An empty SELECT withdraws
   every sink key. Withdrawal is refused after skipped rows
   (`refusing to withdraw sink keys after an incomplete identity set`). The run
   does not wipe Iceberg and does not reload the sink queue. If the sink is not
   a queryable table in the baked catalog:
   `sql_materialize sink <id> is not a queryable table in the baked warehouse catalog; redeploy the workflow`
   or
   `sql_materialize withdrawal for sink <id> requires warehouse_tables baked at deploy`.
6. Verify with **`execute_query`** on the sink data product. Keys the SELECT no
   longer returns are withdrawn, not left in place.

Glossary: **Projection** (entity Store) ≠ **SQL derivation** (`query_trigger`) ≠
**per-event transform** (`filter` / `map` / …).

Runbook:
[`docs/runbooks/sql-materialize-scenario-3.md`](../../docs/runbooks/sql-materialize-scenario-3.md).

### Flow I — Multi-supplier fan-in (one enrich workflow per supplier)

When multiple external suppliers feed a shared consumer data product:

1. **One ingestion workflow per supplier** (connector → … → raw/source DP).
2. **One enrichment workflow per supplier** with its own `data-product-trigger`
   reading that supplier's source DP (`source_data_product_id` only).
3. **Separate projection/merge workflow or consumer DP** for the unified view —
   do not add multiple tails or inline fan-in inside a single ingestion graph.

See
[`docs/workflows/cross-workflow-enrichment.md`](../../docs/workflows/cross-workflow-enrichment.md)
for bound-queue semantics and deploy order.

### Flow E — Compose and save a workflow JSON bundle (CRITICAL — preferred agent path)

Agents **must not** build new flows with sequential `patch_workflow_graph`
calls. The studio is **S3-first composable JSON**: write the full flow, validate
on save.

**Step 1 — Read types:**

```json
{
  "operation": "get_entity_schemas",
  "project_id": "<project_id>",
  "pattern": "ingestion"
}
```

**Step 2 — Write local files, then build `files` map:**

Create JSON on disk under `workflows/{workflow_id}/` (see layout above). Read
those files into the `files` argument — **do not** skip writing to disk.

**Step 3 — Validate then save** (`dry_run: true` first):

```json
{
  "operation": "save_workflow_bundle",
  "project_id": "<project_id>",
  "dry_run": true,
  "files": {
    "workflow.json": {
      "workflow_id": "<uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "name": "SDK Orders Ingestion",
      "template_id": "990e8400-e29b-41d4-a716-446655440000",
      "workflow_type": "ingestion",
      "domain_id": "<domain_id>",
      "status": "active",
      "configuration": {},
      "metadata": {},
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    },
    "connections/<connection_id>.json": {
      "connection_id": "<uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "workflow_id": "<workflow_uuid>",
      "connector_id": "<connector_uuid>",
      "key": "sdk-input",
      "name": "SDK Input",
      "type": "sdk",
      "status": "active",
      "configuration": { "sdk_type": "nodejs", "event_type": "orders" },
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    },
    "quality-rules/<quality_rule_id>.json": {
      "quality_rule_id": "<uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "workflow_id": "<workflow_uuid>",
      "data_product_id": "<data_product_uuid>",
      "name": "Evaluate orders quality",
      "rule_type": "completeness",
      "rules": {},
      "severity": "warning",
      "upstream_entity_id": "<connection_uuid>",
      "upstream_entity_type": "connections",
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    },
    "data-products/<data_product_id>.json": {
      "data_product_id": "<data_product_uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "workflow_id": "<workflow_uuid>",
      "upstream_entity_id": "<connection_uuid>",
      "upstream_entity_type": "connections",
      "domain_id": "<domain_id>",
      "name": "orders",
      "status": "draft",
      "owner": {},
      "governance": {
        "classification": "internal",
        "pii_fields": [],
        "compliance_requirements": [],
        "tags": []
      },
      "metadata": {},
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    }
  }
}
```

**Step 4 — Validate then save:** run with `dry_run: true`; fix
`validation_errors`, `relationship_errors`, or `topology_errors`; then
`dry_run: false`.

The example's one quality evaluation node covers the `orders` product's
effective rules. It reads the same connection output queue named by the product
and records live measurements; do not create one workflow node per inherited
catalog rule.

**Rules:**

- Pre-assign all UUIDs; wire nodes with **`upstream_entity_id`** (not separate
  connect steps).
- `workflow_id` must be a fresh UUID or one this project already owns. Copying
  another project's `workflow.json` (and its `workflow_id`) is refused
  (`WORKFLOW_ID_OWNED_BY_OTHER_PROJECT`), including on `dry_run: true`. Generate
  a new `workflow_id` and new entity ids when copying.
- File keys use workflow-scoped paths: `connections/{id}.json`,
  `transformations/{id}.json`, etc.
- **`patch_workflow_graph`** is for **Studio UI incremental edits only**.
- **`apply_template`** remains valid for catalog starter templates (also writes
  a bundle internally).

### Flow H — Deploy before SDK ingestion (CRITICAL for runtime)

Design-time configuration (Flows A–E above) creates the **graph definition**
only. **Queues and bots do not exist until the project is deployed to an
instance.** If the user wants to write events via the SDK, they must deploy
first.

Studio has one instance selector. The selected instance is where you edit,
deploy and observe: each instance holds its own copy of the project workspace,
and deploy reads the copy on the target instance. With no instance selected,
deploy and Observe are refused with `Select an instance to deploy and observe.`
Pass the instance you are deploying to as `instance_id`. See
**`loxtep-deployments`**, Studio instance selector.

**Deploy via MCP (`loxtep_build` facade):**

| Step | Action                           | Tool               | `operation`           | Key args                                                     |
| ---- | -------------------------------- | ------------------ | --------------------- | ------------------------------------------------------------ |
| 1    | Ensure instance exists           | `loxtep_workspace` | `list_instances`      | —                                                            |
| 2a   | Deploy full project              | `loxtep_build`     | `deploy_project`      | `project_id`, `instance_id`                                  |
| 2b   | Deploy single workflow           | `loxtep_build`     | `deploy_workflow`     | `project_id`, `workflow_id`, `instance_id`                   |
| 3    | Poll status                      | `loxtep_observe`   | `get_deployment`      | `deployment_id` (from step 2)                                |
| 4    | Resolve queues                   | `loxtep_build`     | `get_runtime_mapping` | `workflow_id`, `project_id`                                  |
| 5    | Archive (decommission) when done | `loxtep_build`     | `archive_workflow`    | `project_id`, `workflow_id`, optional `instance_id`, `force` |

**Choosing `deploy_project` vs `deploy_workflow`:**

| Use case                          | Operation                                                   | Why                                                                                                                                                                                                                              |
| --------------------------------- | ----------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| First deploy to an instance       | `deploy_project`                                            | Snapshots entire workspace and deploys atomically with a version for rollback.                                                                                                                                                   |
| Promote stage → prod              | `deploy_project` / `deploy_workflow` to a **prod** instance | **Promote the flow with rebinding** — sibling products (`logical_key` + `environment_key`) and per-instance connection bindings. Never treat “deploy the same product runtime across stage and prod” as promotion. See ADR 0013. |
| Iterating on a single workflow    | `deploy_workflow`                                           | Faster — targets one workflow without snapshotting the full project. Ideal during development.                                                                                                                                   |
| After changing multiple workflows | `deploy_project`                                            | Ensures all changes deploy together with a consistent snapshot.                                                                                                                                                                  |
| Redeploying after a graph change  | `deploy_workflow`                                           | Quick redeploy of just the affected workflow.                                                                                                                                                                                    |

**Design-time vs runtime vs global (ADR 0013):**

| Layer            | What lives there                                                                                                                                      |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Global (org)** | Meaning, RBAC, billing, connector catalog                                                                                                             |
| **Design-time**  | Project / workflow graph, stable Connection / DP keys, declared catalog sibling environments (`sibling_environments[]`), and webhook ingress bindings |
| **Runtime**      | Per-instance bindings (connector, queues/storage, webhook ingress). Results are instance-scoped                                                       |

**Environment ≠ instance:** `environment_key` is an open string (franchise,
location, `stage`, `prod`, `dev`, or any other lowercase slug), not a closed
set. Same `logical_key` + different `environment_key` are sibling products. Geo
/ HA is the same key on multiple instances (one logical product, N runtime
binding rows). Unset or blank on the instance is **env missing** (empty Products
peer list; do not invent `prod`). Aliases only: `staging`→`stage`,
`production`→`prod`. Deploy fails closed when connection bindings, product
`environment_key`, a declared catalog sibling environment, or a declared webhook
ingress binding disagree with the target instance’s `environment_key`, except
the already-applied runtime-binding case in **`loxtep-deployments`**
(Cross-environment consumption).

### Set / clear environment_key

Set or clear the instance key with the REST PUT in **`loxtep-instances`** (Set /
clear environment_key). Hosted MCP `update_instance` on this tree rejects
`metadata` and `environment_key`. Do not invent an MCP argument. CLI
`loxtep instances update <id> --environment-key <slug>` (empty clears) and SDK
`instances.update` `environment_key` are
[loxtep-sdk#127](https://github.com/LoxtepInc/loxtep-sdk/pull/127) (open;
published npm not checked — unverified). Configure Instance has a free-text
Environment key field. Blank clears (stores `""`). The dialog lowercases and
applies the two aliases before the PUT. HTTP create stores `dev` when the key is
omitted. That default is a convenience, not a closed vocabulary.

**Example — deploy_project (full project):**

```json
{
  "operation": "deploy_project",
  "project_id": "<project_id>",
  "instance_id": "<instance_id>",
  "force_redeploy": false
}
```

**Example — deploy_workflow (single workflow):**

```json
{
  "operation": "deploy_workflow",
  "project_id": "<project_id>",
  "workflow_id": "<workflow_id>",
  "instance_id": "<instance_id>",
  "force_redeploy": false,
  "skip_validation": false
}
```

**`deploy_workflow` parameters:**

- `project_id` (required) — UUID of the project containing the workflow.
- `workflow_id` (required) — UUID of the specific workflow to deploy.
- `instance_id` (required) — UUID of the target runtime instance.
- `expected_workspace_revision` (optional) — `sha256:` plus 64 hex digits. Pass
  `workspace_revision` from `get_workflow_graph` for this same instance. Do not
  pass `deployment.workspace_revision` (the previously deployed definition).
  When set, the tool skips its own “already in progress” pre-check;
  `POST /workflows/deployments` owns revision checks and conflicts. A
  `success: false` body from that POST is a tool error.
- `force_redeploy` (optional, default `false`) — Override an existing
  in-progress deployment for this workflow on the target instance.
- `skip_validation` (optional, default `false`) — Skip code bundle validation
  (use during development only).

**What deployment does:**

Deploy materializes the executable bundle from the selected instance workspace
(not a stale generated bundle or project-wide transformations). Unpinned shared
legacy workflows with no workspace root stay on the legacy path and do not claim
a verified revision.

1. Creates a **microservice identifier** (namespace):
   `{instance_id_8}-{project_id_8}-{workflow_id_8}` (first 8 chars of each UUID,
   hyphens stripped)
2. For each connection/transformation/data product in the graph, derives a
   **container_id**: `{prefix}-{entity_uuid_8}` (prefixes: `conn`, `xfm`, `val`,
   `dp`, `exp`, `pipe`)
3. Registers **bots**: `{msId}-bot-{container_id}-{role}` (e.g.
   `a1b2c3d4-e5f6g7h8-i9j0k1l2-bot-conn-e5f6g7h8-handler`)
4. Registers **queues**: `{msId}-queue-{container_id}-{direction}` where
   direction = `in`|`out`|`err`
5. Stores a **`runtime_mapping`** on the deployment record (containers →
   entity_id, bot_ids, queue_ids)

**Versioning behavior:**

- `deploy_project` — When `version_id` is omitted (default via MCP),
  automatically creates a project snapshot before deploying. This snapshot is
  immutable and can be used for rollback via `restore_version`. Each deployment
  also creates a `deployment_version` record tracking validation, approval, and
  deployment history per workflow.
- `deploy_workflow` — Creates a `deployment_version` record for the targeted
  workflow (version_number auto-increments per workflow+instance). Does **not**
  create a full project snapshot — use `create_snapshot` manually if you need a
  restore point.

**After deployment**, use the SDK to write events — **not** HTTP directly. The
agent must resolve the runtime configuration so the SDK client knows which bot
and queue to target:

1. `loxtep_build` → `get_runtime_mapping` with `workflow_id` + `project_id`
2. From the response, identify the **connection entity's container** (match by
   `entity_id`)
3. Extract the `bot_ids[0]` (the deployed bot) and `queue_ids` (input queue) for
   that container
4. Configure the `@loxtep/sdk` client with `instance_id`, `bot_id`, and the
   resolved queue — then write events via the SDK's stream bus

**Recommended agent sequence for SDK ingestion:**

1. Complete Flows B/C/E (project + workflow + graph with connection + data
   product). If the product has effective quality rules, include its one
   `quality-rules/{id}.json` evaluation node before saving.
2. Ensure user has an instance (`loxtep_workspace` → `list_instances`)
3. Deploy:
   - **Quick iteration:** `loxtep_build` → `deploy_workflow` with `project_id` +
     `workflow_id` + `instance_id`
   - **Production release:** `loxtep_build` → `deploy_project` with
     `project_id` + `instance_id`
4. Poll `get_deployment` until status is `deployed` or `failed`. Follow
   **`loxtep-deployments`**, Deployment status polling rules, including
   `never_started_pending` and `superseded_in_batch`. MCP `get_deployment` and
   `list_deployments` apply the 15-minute never-started check on that read and
   return the failed row. `list_deployments` checks every `pending` or
   `in_progress` row in the caller's organization plus any `project_id`,
   `workflow_id`, `instance_id`, and `orphaned` filters, persists the flips,
   then applies `status`, the total, and pagination. A `status=pending` or
   `status=in_progress` list omits rows this read stored as `failed`. A
   `status=failed` list includes them. `get_runtime_mapping` applies the check
   to the latest deployment row only, then reports the deploy as failed. A
   LeoCron bot (`sweep-never-started-deployments`, every 5 minutes) also marks
   those stale rows without a poll. Poll paths still apply the same check on
   read. REST `POST /workflows/deployments` (and MCP `deploy_workflow` when
   `expected_workspace_revision` is set) also applies that never-started check
   to conflicting `pending` or `in_progress` rows for this workflow on the
   target instance, then accepts the new deploy. A live row in that scope
   returns error code `DEPLOYMENT_IN_PROGRESS` with the blocking
   `deployment_id`. MCP `deploy_workflow` with `force_redeploy` false and no
   `expected_workspace_revision` returns the existing row as already in progress
   and does not fail stale never-started rows. A pending or in_progress
   deployment of the same workflow on another instance does not block.
5. `loxtep_build` → `get_runtime_mapping` with `workflow_id` + `project_id` —
   returns the deployed bot ID and queue names
6. Use the **`loxtep-sdk`** Agent-Scope Skill to bootstrap the SDK client with
   the resolved `bot_id` and queue, then write events via the stream bus
7. After the first batch, call `get_quality_score` and confirm at least one
   metric has a measured pass rate. **Never** means the evaluator is not
   producing measurements; do not report quality activation as complete.

**Runtime naming convention reference:** See the **`loxtep-sdk`** Agent-Scope
Skill for the full naming hierarchy and how to resolve queue/bot names from the
runtime-mapping API.

### Flow J — Ingestion data product (workflow-first — mandatory)

When the user asks to **create**, **provision**, or **stand up** a source (or
consumer) data product — including demand-driven / output-first design — follow
this sequence. Do **not** call `create_data_product`.

| Step          | Action                                         | Skill / tool                                                                                                                                                                                   |
| ------------- | ---------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0             | Create or select project                       | **Flow B** — `create_project` / `list_projects`                                                                                                                                                |
| 0b (optional) | Attach GitHub + local layout                   | **Flow B2** — `update_project` `github_*`; write `workflows/{id}/` locally                                                                                                                     |
| 1             | Connect external system (if needed)            | `connect-external-system` → `connector_id` + samples                                                                                                                                           |
| 2             | Design desired output schema + provenance      | `data-product-modeling` (design only — no MCP create)                                                                                                                                          |
| 3             | Read entity types                              | `get_entity_schemas` (`pattern`: `ingestion` \| `enrichment` \| `delivery`)                                                                                                                    |
| 4             | Compose full `files` map **from on-disk JSON** | `workflow.json`, Trigger `connections/`, `transformations/`, `data-products/{id}.json`, and one `quality-rules/{id}.json` node when the product has effective rules                            |
| 5             | Validate + persist bundle                      | `save_workflow_bundle` (`dry_run: true` → fix → `dry_run: false`)                                                                                                                              |
| 6             | Deploy to instance                             | `deploy_workflow` or `deploy_project` (Flow H)                                                                                                                                                 |
| 7             | Verify runtime DP and quality                  | `get_data_product` — expect `workflow_id`, `deployment_bindings`, `managed_by: "design-time"`; after the first batch, `get_quality_score` must show a measured metric when rules are effective |

For **outbound** consumer/delivery products, use Flow D
(`workflow_type: "delivery"` + Target connection) instead of a separate
delivery-interface API.

Put the designed schema on the **`data-products/{id}.json`** node (governance,
metadata, or schema fields per `get_entity_schemas`). Use `update_data_product`
**after deploy** for medallion, lineage, or schema revisions — not for initial
provisioning.

### Flow G — Build your own SDK-ingestion data product (end to end)

When a customer wants to write events from their own code into a new data
product, this is the complete happy path. The data product is fed by an **SDK
connection** node; **deploy** provisions the queue + bot and the data product's
runtime bindings; then the SDK resolves everything from the data product
**name**.

1. **Read schemas** — `get_entity_schemas` with `pattern: "ingestion"`.
2. **Compose bundle** — SDK connection + data product in `files` (Flow E), plus
   one `quality-rules/{id}.json` evaluation node when the product has effective
   quality rules.
3. **`save_workflow_bundle`** — dry run then persist.
4. **Deploy** — `deploy_workflow` (Flow H).
5. **Write / read via SDK** (see **`loxtep-sdk`**) — resolve by data product
   name.

   ```js
   const writer = await client.get_writer('<name>');
   writer.write({ id, timestamp, payload }); // payload = your event body
   await writer.close();

   const reader = await client.get_reader('<name>');
   for await (const event of reader) {
     /* ... */
   }
   ```

Notes:

- `get_writer` / `get_reader` resolve by **name** (or UUID) and only **after
  deploy** — they read the deployment bindings created at deploy time.
  Pre-deploy resolution fails by design.
- Authentication is handled automatically via OAuth when you connect the MCP
  server. If auth expires, reconnect the server to re-trigger the flow. See
  **`loxtep-auth`**.
- Simplest model: one workflow per event type, with the connection's
  `event_type` equal to the data product name.

## MCP mapping (operations and scope)

| Step | User intent                                 | Tool               | `operation`                                                                                                                                                                                                                       | Scope                                           | Key args                                                                                                                                 |
| ---- | ------------------------------------------- | ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | Who am I?                                   | `loxtep_session`   | `get_current_user`                                                                                                                                                                                                                | organization                                    | —                                                                                                                                        |
| 2    | Which org?                                  | `loxtep_session`   | `get_current_organization`                                                                                                                                                                                                        | organization                                    | —                                                                                                                                        |
| 3    | List/create/update/delete projects + status | `loxtep_workspace` | `list_projects`, `get_project`, `create_project`, `update_project`, `delete_project`, `get_project_workspace_status`, `list_project_changes`, `plan_project_materialization`                                                      | organization                                    | `name`, `instance_id` when two or more dedicated instances exist, ids, materialization_plan                                              |
| 4    | Templates                                   | `loxtep_connect`   | `list_templates`, `get_template`, `apply_template`                                                                                                                                                                                | organization / **project** for `apply_template` | `apply_template`: `project_id`, `template_type`, `template_slug`                                                                         |
| 5    | Workflows                                   | `loxtep_build`     | `get_entity_schemas`, `save_workflow_bundle`, `list_workflows`, `get_workflow`, `get_workflow_graph`, `preview_transform`, `create_workflow`, `update_workflow`, `delete_workflow`, `patch_workflow_graph` (Studio UI edits only) | **project**                                     | `project_id`; `save_workflow_bundle`, `preview_transform`, and `get_workflow_graph` also take optional `instance_id`                     |
| 6    | Existing Trigger/Target connections         | `loxtep_build`     | `list_triggers`/`list_targets`, `get_*`, `update_*`, `delete_*`, `test_*`                                                                                                                                                         | **project**                                     | `project_id` — new tails via bundle, not create\_\* ops                                                                                  |
| 7    | Data products (inspect/update after deploy) | `loxtep_build`     | `list_data_products`, `get_data_product`, `get_lexicon`, `update_data_product`, `delete_data_product`, `archive_data_product`                                                                                                     | **project** or org per op                       | **Do not** `create_data_product` — author via bundle `data-products/{id}.json`                                                           |
| 8    | Delivery (outbound)                         | `loxtep_build`     | `get_entity_schemas` (`pattern: "delivery"`), `save_workflow_bundle`, `list_workflows`, `list_delivery_grants` / `get_delivery_grant` / `save_delivery_grant` / `update_delivery_grant`, `deploy_workflow`                        | **project** (grants list/get are org-scoped)    | DPT head + Target `connections/{id}.json` + `connector_id` + `delivery_config`; grant before deploy; list workflows via `list_workflows` |
| 9    | Deploy project                              | `loxtep_build`     | `deploy_project`                                                                                                                                                                                                                  | **project**                                     | `project_id`, `instance_id`, optional `force_redeploy`                                                                                   |
| 9b   | Deploy single workflow                      | `loxtep_build`     | `deploy_workflow`                                                                                                                                                                                                                 | **project**                                     | `project_id`, `workflow_id`, `instance_id`, optional `force_redeploy`, `skip_validation`, `expected_workspace_revision`                  |
| 10   | List/get deployments                        | `loxtep_observe`   | `list_deployments`, `get_deployment`                                                                                                                                                                                              | **organization**                                | `get_deployment`: `deployment_id`. Live `list_deployments`: **require** `instance_id` (plus `workflow_id` / `project_id`)                |
| 11   | Runtime mapping                             | `loxtep_build`     | `get_runtime_mapping`                                                                                                                                                                                                             | **project**                                     | `workflow_id`, `project_id`                                                                                                              |
| 12   | Save a node source checkpoint               | `loxtep_observe`   | `set_node_checkpoint`                                                                                                                                                                                                             | **organization**                                | `instance_id`, `bot_id`, `confirm: true`, MongoDB `expected_revision` + `position`, or one queue `position` + `expected_checkpoint`      |
| 12b  | Pause / unpause a bot (save `paused`)       | `loxtep_observe`   | `save_bot`                                                                                                                                                                                                                        | **organization**                                | `instance_id`, `bot_id`, `paused` (`instances:update`)                                                                                   |

## `set_node_checkpoint`

Change a node's source position only after the user authorizes that change. Call
`loxtep_observe` operation `set_node_checkpoint` and attribute it to
`data-workflows` (`instances:update`). Pause the node and wait until its
invocation has finished. Read the current position first with
`get_node_checkpoint` (**`loxtep-queue-tracing`**). The server checks that the
node is paused and idle inside the write. The node stays paused. The save does
not resume it. A running bot fails with `error.details.error_code`
`node_not_idle`.

Pause or unpause a bot by saving it, the same call Studio makes:
`loxtep_observe` `save_bot` with `instance_id`, `bot_id` and `paused` (`true`
pauses, `false` unpauses), or CLI
`loxtep observe save-bot <bot-id> --paused true|false --instance <uuid>`. Both
send exactly `{ "id": "<bot id>", "paused": true|false }` to
`POST /app/observe/cron/save` and need `instances:update`. Do not use
`update_custom_bot` or `loxtep bots update --paused`; they manage BYOL custom
Lambdas only.

MongoDB CDC capture requires `expected_revision` from that read, `confirm: true`
(boolean), and `position`. Database scope takes the resume-token object.
Collection scope takes a map with one token for every existing collection. One
configured collection that still stores a single `resume_token` takes that token
object. The node must already have a checkpoint on the node entry or in the
legacy CDC item. An absent checkpoint is refused. The write keeps the
configuration fingerprint and the existing scope. It does not query MongoDB and
it does not clear the checkpoint. Tokens are opaque. Never fabricate a token
from a time or a queue EID. MongoDB checks the token on the next capture
invocation.

A queue reader takes one queue at a time: `position` is
`{ "<queue key>": "<new EID>" }`, and `expected_checkpoint` is the same key
mapped to the current EID or `null` from `get_node_checkpoint`, plus
`confirm: true`. The save compares that exact position. It does not create a
MongoDB revision and it does not write a LeoSettings source item.

See [Node source checkpoints](../../../docs/observe/source-checkpoints.md).

Example call shapes (unverified):

```json
{
  "operation": "set_node_checkpoint",
  "instance_id": "<deployed-instance-uuid>",
  "bot_id": "<registered-node-id>",
  "expected_revision": 1,
  "position": { "_data": "<opaque-resume-token>" },
  "confirm": true,
  "_metadata": { "skill_name": "data-workflows" }
}
```

```json
{
  "operation": "set_node_checkpoint",
  "instance_id": "<deployed-instance-uuid>",
  "bot_id": "<registered-node-id>",
  "position": { "queue:<id>": "z/2026/01/01/00/01/1767225660000" },
  "expected_checkpoint": { "queue:<id>": "z/2026/01/01/00/00/1767225600000" },
  "confirm": true,
  "_metadata": { "skill_name": "data-workflows" }
}
```

## Choose native execution parallelism

Before selecting a count, state the key, ordering/replay requirements, freshness
objective and measured bottleneck. Keep one worker when it meets the objective.

- **Fanout:** one stream and one checkpoint; multiple Lambda invocations process
  work and converge to that checkpoint. Choose it for independent, repeatable
  work that benefits from parallel processing with one logical consumer. Fixed
  `instances` includes the processing parent, or set `dynamic_fanout` instead of
  a fixed count. A slower invocation can constrain the common checkpoint; output
  can be visible before convergence and repeated on retry. Key routing within a
  run is not durable ownership or a general per-key ordering guarantee.
- **Partitioning:** a fixed number of workers split key ownership; each worker
  maintains its own checkpoint. Optional `instances` (integer 1–20, default 1,
  including that partition's parent) runs native fanout inside each partition,
  or set `dynamic_fanout` instead of a fixed count; checkpoint convergence stays
  within the partition. Changing only `instances` or the dynamic policy is
  ordinary save/deploy and reuses worker identities. Choose it for stable key
  ownership and independent progress on a durable input queue. Preserve
  downstream per-key ordering/idempotency. Hot keys are not split and no global
  order is promised.

Read
[native node execution](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md)
and the target's canonical schemas before authoring. These controls are
introduced by Loxtep #5250 and SDK/CLI #134; #5446 applies them at the shared
stream layer for every stream consumer, including routes. Verify deployed/schema
support before use. The top-level node `execution` field supports `single`;
fanout with `key` and either `instances` (1–20) or `dynamic_fanout` (not both);
or partitioning with `partition_count` (1–256) and either a payload/event-id
`key` (same union as fanout) plus optional `instances` (1–20, default 1,
including the parent) or `dynamic_fanout` instead of a fixed count, **or**
`key: "queue_file"` with no `instances` and no `dynamic_fanout`.
`dynamic_fanout: { enabled: true, min?, max?, queue_position? }` defaults to min
1, max 10, queue_position 2 (min/max integers 1–20, min ≤ max; `queue_position`
number > 0). See
[Dynamic fanout](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md#dynamic-fanout).
The payload/event-id `key` union is `event_id`, `mongodb_document_id`, or
`{ fields: [1–16 unique payload dot paths], on_missing?: error|event_id }`.
`on_missing` defaults to `error`. Selected JSON values keep their types; equal
keys stay on the same worker. MongoDB lookup commonly uses
`mongodb_document_id`. `key: "queue_file"` assigns each live S3 queue file to
one worker (SHA-256 of the S3 key, first 32 bits modulo count). It is
partitioning-only, live contiguous metadata only (archive and snapshot reads
fail), and orders per worker only. Studio’s Ownership key control does not list
Queue file; set it on the node JSON. Studio Execution settings appear for all
nodes and always offer partitioning. Fanout and partitioning require a durable
input queue. Omission preserves current single-worker behavior.

Save through the existing bundle/entity path. Do not ask customers for worker
indexes, generated bot IDs or checkpoint locations. An established partition
layout cannot be resized by ordinary deployment, by changing group identity, or
by resetting checkpoints. Use the explicit `transition_partitions` operation for
count changes from 1 through 256 (increase or decrease) on any stream node, or
for a same-count switch to `target_key: "queue_file"`. Supply `node_id` (or
`connection_id` for existing clients — exactly one), `instance_id`, and
`partition_count`. Optional `target_key: "queue_file"` keeps the current count
and worker ids: original workers drain through a shared live queue-file
boundary, then registrations switch key in place (checkpoints kept, no replay).
Apply of `target_key` requires the saved execution to already have
`key: "queue_file"`. Native apply also requires active fixed **route** workers
at that count (not paused, not already `queue_file`, no per-partition
`instances`/`dynamic_fanout`). Legacy `connection_id` callers get
`connection_id` back in the result. Preview the exact instance, save desired
execution, then apply with the plan_token. A count cutover manages pause/idle,
preserves old cursors, creates replacements at the oldest committed checkpoint
and unpauses after ownership is committed. Reprocessing is possible and requires
owner authorization. Resume incomplete phases with the same token, count, and
`target_key`; never manually unpause a pending group. An older native stack
needs the cutover API that understands `target_key` (rstreams-platform-cdk
#184); do not bypass `native_cutover_unavailable` or
`unsupported_key_transition`. Use `loxtep-deployments` to verify the complete
native worker set and configured/effective checkpoint model after an authorized
deployment.

Memory, read batch size, lookup query size/concurrency and S3 chunk size remain
separate controls. Multiply per-invocation resources by active workers when
estimating load; do not increase parallelism to conceal source throttling or
destination failures. Neither pattern changes checkpoint cadence or makes a
latest-state source reconstruct historical document versions.

## Tune event transport, batch size, and memory

Set these on the **entity JSON** (bundle file), then `save_workflow_bundle` →
`deploy_workflow`. `get_entity_schemas` lists the same fields. A set value that
deploy cannot honor **fails the deploy** — it does not warn and default.

A connection `ingestion_config.batch_size` outside 1–10000 is also refused at
lint (`get_entity_schemas` / `connection.json`) and at `save_workflow_bundle`:
`ConnectionFieldConflictError`, code `CONNECTION_FIELD_CONFLICT`, field
`ingestion_config.batch_size`, message
`{who}: invalid batch_size {json}; expected an integer from 1 to 10000` (`who`
is `connection <connection_id>` or `connection`). Unset or null still passes.
Save refuses `configuration.batch_size` outright
(`assertNoWritePolicyKeysOnConfiguration`; use `ingestion_config.batch_size` or
`delivery_config.batch_size`). Only `ingestion_config.batch_size` is
range-checked at lint/save. Deploy range-checks `configuration.batch_size` only
on bundles saved before that refusal.

| Field                                             | Valid values                                          | What it controls                                                                                                                                                                                         |
| ------------------------------------------------- | ----------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `runtime_settings.event_writer.transport_mode`    | `default`, `fast`, `volume`                           | Event output and error write transport                                                                                                                                                                   |
| `runtime_settings.event_writer.chunk_bytes`       | integer, minimum 1                                    | Durable-mode file target size in bytes (`s3Opts.size`). Unset uses the platform default                                                                                                                  |
| `runtime_settings.event_writer.flush_ms`          | integer, minimum 1                                    | Durable-mode flush interval in milliseconds (`s3Opts.time` and `chunkTime`). Unset flushes once at the end of each run                                                                                   |
| `runtime_settings.event_writer.sections_per_file` | integer, minimum 1                                    | Durable-mode sections per file (`s3Opts.sectionCount`). Unset uses the platform default                                                                                                                  |
| `runtime_settings.timeout_threshold`              | number **> 0 and ≤ 1**; default **0.85**              | Transformation-only. Fraction of remaining Lambda time available for processing before shutdown. Invalid values fail registration. Redeploy of that entity JSON keeps a set value. There is no CLI flag. |
| `batch_size`                                      | integer **1–10000**                                   | Events per runtime handler call                                                                                                                                                                          |
| `runtime_memory_mb`                               | **256**, **512**, **1024**, **2048**, or **`custom`** | Runtime memory tier                                                                                                                                                                                      |

Transport modes have deliberate tradeoffs: `default` is durable, balanced, and
recommended; `fast` has the lowest latency but may cost more; `volume` is for
sustained high throughput and introduces delivery lag. The mode applies to the
entity's normal outputs and native error/quarantine/acknowledgement writes.
Omitting it selects `default`.

### Where to put the fields

Put `runtime_settings.event_writer` (`transport_mode`, and the durable-mode
flush fields `chunk_bytes`, `flush_ms`, `sections_per_file`) at the **top
level** of `transformations/{id}.json`. Put transformation-only
`runtime_settings.timeout_threshold` on that same top-level `runtime_settings`
object (not on connections). On a connection, put the event-writer object at
`configuration.runtime_settings.event_writer` in `connections/{id}.json` —
deploy flattens `configuration` into the runtime entity config and does not copy
a connection's top-level `runtime_settings`. CLI workflow scaffolds accept
`--transport-mode default|fast|volume`. There is no `--timeout-threshold` flag.
MCP agents read the accepted shape from `get_entity_schemas`, then persist it
with `save_workflow_bundle`.

| Entity         | Batch/memory location                                                                                                                                                                                                                                                                                                                                                                                                                                    | Unset `batch_size`                                                 | Unset `runtime_memory_mb`                                                                                                                 |
| -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------- |
| Transformation | Top-level on `transformations/{id}.json`                                                                                                                                                                                                                                                                                                                                                                                                                 | 300, except `transform_type: "route"` registers none (SDK default) | Derived from `transform_type` (see below). Registers on shared `transformers-{mb}`.                                                       |
| Validation     | Top-level on `validations/{id}.json`                                                                                                                                                                                                                                                                                                                                                                                                                     | 300                                                                | Shared runtimes segment resolvable: `connectors-256`. Otherwise `validation-handler`.                                                     |
| Quality rule   | Top-level on `quality-rules/{id}.json`                                                                                                                                                                                                                                                                                                                                                                                                                   | 300                                                                | Same as validation, except the legacy Lambda is `quality-rule-handler`.                                                                   |
| Connection     | Batch: `ingestion_config.batch_size` (lint/save range-check). Save refuses `configuration.batch_size` (`assertNoWritePolicyKeysOnConfiguration`; use `ingestion_config.batch_size` or `delivery_config.batch_size`). Older saved bundles: deploy reads `configuration.batch_size` first (`connectionConfig.batch_size ?? nested?.batch_size`) and range-checks it. Memory: `ingestion_config.runtime_memory_mb` (same key on `configuration` also works) | 100                                                                | Public: `connectors-256` when a shared segment is available; otherwise `connection-handler`. Customer VPC stays `connectors-private-512`. |

A Postgres outbound Target with stream-read `delivery_config.batch_size` greater
than 1 also ends a batch at a fixed **~2 MiB** byte budget (whichever first).
That budget is not user-configurable. See the Postgres `delivery_config` keys
above (`write_concurrency`, `pool_size`, `column_bind_kinds`,
`source_operation_field`).

Unset transformation memory is 1024 for `execute_code_function`,
`derived_columns`, `concatenate_columns`, `explode_array`, `zip_arrays`,
`array_to_column`, and `route` with `prepare`; 512 for `parse_json`,
`xml_to_json`, `extract_json_path`, `regex_extractor`, `flatten`, and `filter`;
otherwise 256. Derived unset never selects 2048.

A **set** numbered `runtime_memory_mb` (**256**, **512**, **1024**, or **2048**,
including explicit **256**) registers on `connectors-{mb}` (public connections,
validations, quality rules) or `transformers-{mb}` (transformations). A shared
runtimes Lambda is available when the instance has
`connection_details.runtimes_stack_identifier` **or** deploy can derive
`organization_id` + `instance_id`.

`"custom"` is valid on those same fields. Deploy forwards it when the instance
already has an operator-configured memory override for that family
(`connectors`, `connectors_private`, or `transformers`): an integer from 256
to 10240. Shared and multitenant instances skip the runtimes template patch
(`Shared instance — runtimes already deployed on platform stack, skipping`), so
they do not apply overrides and `"custom"` fails on them. There is no separate
shared-instance error name.

With no override, deploy throws `NodeRuntimeTuningUnavailableError`. `{who}` is
`{entity_type} {entity_id}` when the entity id is present, otherwise
`{entity_type}`:

```text
{who}: runtime_memory_mb "custom" requires connection_details.runtime_memory_overrides.{family} set to an integer from 256 to 10240; refusing silent fallback to a legacy handler
```

When an override is stored and the runtimes stack has no matching custom
function, Lambda lookup throws:

```text
Could not resolve a deployed Lambda for {surface}/{typeSlug}/custom in runtimes stack '{stackName}'.
```

The same lookup for a numbered tier uses `{mb}MB` in place of `custom`. A
customer-VPC connector network miss is:

```text
Could not resolve connector network '{id}' at connectors-private-{memoryMb} ({wantedLogicalId}) in runtimes stack '{stackName}'.
```

A connection that requires a customer VPC (`network_binding` `customer_vpc` or
`private`, `require_private_network: true`, or connector type `mongodb`,
`mongodb-source`, or `mongodb-destination` (`mongodb_destination`)) registers on
`connectors-private`. Unset stays **512 MB** (`connectors-private-512`).
**256**, **512**, **1024**, and **2048** select that private tier. `"custom"`
uses the `connectors_private` override and is not replaced with 512. Any other
value throws:

```text
Customer-VPC connectors-private supports runtime_memory_mb 256, 512, 1024, 2048, or custom; requested {requested}
```

Probe and sample stay on `connectors-private-512`.

A query trigger (`trigger.query_trigger`) stays on `sql-materialize-1024` when
`runtime_memory_mb` is unset or **1024**. `"custom"` needs the operator
`sql_materialize` override. With no override the same
`NodeRuntimeTuningUnavailableError` is thrown and `{who}` is `query_trigger`.
Any other number throws `InvalidNodeRuntimeTuningError`:

```text
query_trigger: invalid runtime_memory_mb {json}; expected unset or 1024 (sql-materialize-1024). This runtime has no per-node tier; "custom" uses the instance sql_materialize override
```

Studio shows a Memory field with batch size. On ingestion it sits under Batch
size and writes `ingestion_config.runtime_memory_mb`. Connection,
transformation, validation, and quality-rule panels put Memory in Advanced.
Transformation, validation, and quality rule write top-level
`runtime_memory_mb`. The family is `connectors_private` when the connection
requires a customer VPC, `connectors` for other connections and for validations
and quality rules, and `transformers` for transformations. Standard choices are
256, 512, 1024, and 2048. Custom appears only when that family's override is a
number. Unset shows Default. A saved `"custom"` with an override shows Custom;
with no override it shows `Custom (unavailable)` and keeps `"custom"` — deploy
still fails with `NodeRuntimeTuningUnavailableError`. A saved number or string
that is not 256, 512, 1024, or 2048 shows as `{n} (saved)`. Any other saved
value shows `Invalid`. Pick a standard size or Default, or have an operator set
`connection_details.runtime_memory_overrides.{family}`. The help text is
`Memory for this step. Default leaves the size unchanged.` Default writes null.
Custom writes `"custom"`. Studio does not offer Memory on the query trigger.

### Deploy errors

| Error                               | When                                                                                                       | Fix                                                                                                                                                                                                                                                           |
| ----------------------------------- | ---------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `InvalidNodeRuntimeTuningError`     | A field is **set** but not a valid value (e.g. `batch_size` 0 / 10001 / `"lots"`, `runtime_memory_mb` 999) | Omit the field or set a value from the table above. For `ingestion_config.batch_size`, lint/save raise `CONNECTION_FIELD_CONFLICT` first. Save refuses `configuration.batch_size` outright. Deploy range-checks it only on bundles saved before that refusal. |
| `NodeRuntimeTuningUnavailableError` | `runtime_memory_mb` is **set** (including 256 and `"custom"`) and the required runtime is absent           | Supply `organization_id` + `instance_id` (or `runtimes_stack_identifier`), or omit `runtime_memory_mb`. `"custom"` also needs the family override above.                                                                                                      |

A connection throws `InvalidNodeRuntimeTuningError` for a set
`runtime_memory_mb` that is not 256, 512, 1024, or 2048. `"custom"` is not this
error:

```text
{who}: invalid runtime_memory_mb {json}; expected one of 256, 512, 1024, 2048
```

A transformation, validation, or quality rule throws
`InvalidNodeRuntimeTuningError` for a set value that is not 256, 512, 1024,
2048, or `"custom"`:

```text
{who}: invalid runtime_memory_mb {json}; expected one of 256, 512, 1024, 2048, or "custom"
```

`batch_size` outside 1–10000 throws that class with
`expected an integer from 1 to 10000`.

A set memory value, including explicit 256 and `"custom"`, with no shared
runtimes Lambda throws `NodeRuntimeTuningUnavailableError`:

```text
{who}: runtime_memory_mb {json} requires a shared runtimes Lambda (runtimes_stack_identifier or derivable organization_id + instance_id); refusing silent fallback to a legacy handler
```

Do not put `runtime_memory_mb` on the connection entity root — the connection
schema rejects unknown top-level properties. Use `ingestion_config`.

## Pitfalls

- **Delivery create/list** — `save_workflow_bundle` with a
  `data-product-trigger` head + Target connection + `workflow_type: "delivery"`,
  then `deploy_workflow` and a delivery grant (Flow D). List with
  `list_workflows`.
- **Target-only delivery bundle** — Save rejects a delivery graph whose head is
  not a `data-product-trigger` (`DELIVERY_FIRST_NODE_NOT_DATA_PRODUCT_TRIGGER`).
- **`configuration.source_settings`** — per-instance source policy selected at
  deploy. Cannot override `custom_settings`, credentials, CA, execution, or
  checkpoints. See
  [`docs/workflows/instance-source-settings.md`](../../../docs/workflows/instance-source-settings.md).
- **Write-policy keys under `configuration`** — refused; use `delivery_config`.
  For Postgres Targets: use `table` or `destination_table` (not `dest_table`).
  Unset `insert_batch_size` is the documented default 1000, written at save and
  applied by one shared resolver on the org-connector insert action and the
  delivery Target. Stream-read `batch_size` is not the INSERT size. A per-call
  `options.batch_size` is an insert override with the same rules. An
  unrecognized `write_mode` is refused at save and throws at delivery. A value
  of `insert_batch_size` outside 1–10000, including 0, is refused at save
  (`invalid_insert_batch_size`) and throws at delivery. `write_concurrency`
  outside 1–32 is refused at save and throws at delivery; unset is 1 at delivery
  (save does not fill it). Unset `pool_size`, or a non-number, is
  `max(2, write_concurrency)`; an explicit numeric non-integer or a value
  smaller than `write_concurrency` throws at delivery only. Invalid
  `column_bind_kinds` is refused at save and throws at delivery.
  `source_operation_field` combination rules (upsert + primary_key, no mapping
  or custom update) throw at delivery; save only requires a nonempty string. A
  connection `ingestion_config.batch_size` outside 1–10000, including 0, is
  refused at lint and at save (`CONNECTION_FIELD_CONFLICT`); unset or null still
  passes. Save refuses `configuration.batch_size` outright
  (`assertNoWritePolicyKeysOnConfiguration`). Deploy range-checks it only on
  bundles saved before that refusal.
- **`workflow_type: "consumption"`** — Removed. Use **`delivery`**.
- **Copied `workflow_id` from another project** —
  `WORKFLOW_ID_OWNED_BY_OTHER_PROJECT`. Assign a new `workflow_id` and new
  entity ids, then save again.
- **Inline-only bundle authoring** — Composing the `files` map solely inside a
  `save_workflow_bundle` tool call with no `workflows/{workflow_id}/` files on
  disk. Write locally first; MCP upload/sync is step two. See Flow B2.
- **Skipping project setup** — Calling `get_entity_schemas` or
  `save_workflow_bundle` without `project_id` from **Flow B**. Create or select
  the project before any Products (bundle/deploy) work.
- **`create_project` with two or more dedicated instances** — send `instance_id`
  for the live instance that owns the workspace. Omitting it does not create the
  project. Over hosted MCP, tools/call is HTTP 400 with `error_class`
  `validation`. Wrapper `error.details.code` stays `tool_failed`. Forwarded
  `details.code` is `ambiguous_instance`. REST `POST /workflows/projects` is
  HTTP 409 with `error.details.code` `ambiguous_instance`. Do not pick the
  oldest instance or the platform bucket. `update_project` does not move the
  stored id. An id that is not a live instance of the organization is HTTP 404
  `target_instance_missing` on hosted MCP tools/call and on REST POST. MCP
  `error_class` is `not_found`. Wrapper `error.details.code` stays
  `tool_failed`. Forwarded `details.code` is `target_instance_missing`.
- **Opening an existing workspace / `reindex_workspace`** — hosted MCP
  `reindex_workspace` accepts optional `instance_id` and passes it to the same
  resolve as Studio / POST reindex. `get_workflow_graph` takes optional
  `instance_id` and opens that workspace through `openProjectWorkspaceStorage`
  (`GetWorkflowGraphTool` in `platform-backend/ai/lib/tools/workflows.ts`). The
  graph includes `workspace_revision` (digest of the workflow root plus
  flow-scoped graph entities; not a Git commit) and
  `deployment.workspace_revision` (that digest as applied, or null if
  unverified). `patch_workflow_graph` does not take `instance_id`. It calls
  `CustomerWorkspaceService.patchWorkflowGraph` on the service the tool already
  holds. Studio sends the selected instance on workspace HTTP calls, the same
  instance it deploys to and observes. On an unbound project in an org with two
  or more live dedicated instances, an omitted `instance_id` uses the oldest
  live dedicated instance. A stored `projects.instance_id` that is no longer
  live is HTTP 404 `tool_failed` with `error.details.error_class` `not_found`.
  CLI `push` reindex and SDK `projects.reindex` POST reindex with no
  `instance_id` and get the same default.
- **`save_workflow_bundle` instance selection** — hosted MCP accepts optional
  `instance_id` (UUID). Precedence: explicit argument, then session
  `instance_id`, then the canonical project resolve (the one live dedicated
  instance with a deployment row, else stored `projects.instance_id`, else the
  oldest live dedicated instance). The tool calls `openProjectWorkspaceStorage`
  before save, including when `dry_run` is true. A refused selection writes
  nothing (no fallback to the platform bucket). tools/call mapping matches other
  workspace-bucket throws: `target_instance_missing` is HTTP 404 `tool_failed`
  with `error.details.error_class` `not_found`. Other workspace-bucket refusals
  are HTTP 400 `tool_failed` with `error.details.error_class` `validation`.
  Wrapper `error.details.code` stays `tool_failed`; the domain code is not
  copied. (From code and unit tests, not a live API call.)
- **Product storage key** — one identity. `is_primary_key`, `schema.key` (same
  fields, field order), and the primary entity `natural_key` (those names joined
  with commas). Applying a shape writes `schema.key`. The Iceberg writer
  concatenates those source values with `|` into `lx__id`. `lx__id` is not a
  field to pick. When `schema.key` is absent, the primary-key flags are the key.
  A fielded schema with neither fails PUT, enable, sync, and rebuild. A stored
  `schema.key` that disagrees with the flags is rejected.
  `query_trigger.primary_key` only names values a SQL trigger concatenates into
  `lx__id`. A contract or semantic binding does not set `schema.key`. Enable
  with `loxtep_observe` → `enable_iceberg_table` and
  `_metadata.skill_name: "data-workflows"`. Read `get_definition_status`
  `stores` first.
- **`create_data_product` for new ingest flows** — Wrong path. Standalone create
  bypasses the workflow graph, queues, bots, and deployment bindings. Always
  embed `data-products/{id}.json` in `save_workflow_bundle`, then deploy. See
  Flow J. Use **`data-product-modeling`** for schema design only.
- **Catalog or Council quality rules alone never run** — A product can be Ready
  with `awaiting_live_measurement` while its Quality tab remains **Never**.
  Include and deploy one `quality-rules/{id}.json` evaluator for the product,
  then verify `get_quality_score` after the first batch.
- Missing **`project_id`** on project-scoped workflow/connection ops.
- **Deployment required before SDK ingestion** — Creating workflows,
  connections, and data products via MCP only defines the graph. Queues and bots
  are **not provisioned** until the project is deployed to an instance. Do not
  attempt SDK event writes until deployment completes. See Flow H above.
- **`source_queue` on data-product-trigger** — not read at deploy; use
  `configuration.source_data_product_id` only. See
  [`docs/workflows/cross-workflow-enrichment.md`](../../docs/workflows/cross-workflow-enrichment.md).
- **Cross-workflow enrichment deploy order** — deploy the producing ingestion
  workflow and verify source DP `deployment_bindings` before deploying
  enrichment.
- **`deploy_project` is async** — returns `{ "status": "requested" }` with no
  single `deployments` table row; poll `list_deployments` filtered by each
  `workflow_id` **and** the same `instance_id` you deployed to. Omitting
  `instance_id` still returns rows across all instances — never treat the newest
  `status=deployed` row as live for this project (see **`loxtep-deployments`**,
  #5090).
- **Credentials on workflow graph nodes** — runtime reads
  `credential_parameter_store_refs` (and file-transfer transport/fileSpecs) from
  connection `entity_config`. For **file-transfer / sftp / ftp / ftps**, deploy
  hydrates those fields from the org connector by `connector_id` (connection
  overrides still win). Prefer storing secrets on the org connector.
- **`deploy_workflow` vs `deploy_project`** — Use `deploy_workflow` for fast
  iteration on a single workflow during development. Use `deploy_project` for
  production releases or when multiple workflows changed (it creates a full
  project snapshot for rollback). `deploy_workflow` does **not** create a
  project snapshot — call `create_snapshot` first if you need a restore point.
- **`deploy_workflow` requires `workflow_id`** — Unlike `deploy_project` which
  deploys all workflows in the project, `deploy_workflow` targets exactly one.
  Pass all three: `project_id`, `workflow_id`, `instance_id`.
- **`save_workflow_bundle` is the preferred agent authoring path** — compose
  full JSON, `dry_run: true` first, then persist. Do not use sequential
  `patch_workflow_graph` for new flows. A complete connection file (non-empty
  `key`, `name`, `type`, `status`, plus a `configuration` object) **replaces**
  saved `configuration`; removed keys stay removed. Identity, `connector_id`,
  `credential_parameter_store_refs`, and omitted `ingestion_config` /
  `delivery_config` stay. A compose snippet that omits those identity fields
  still merges. `update_trigger` / `update_target` still merge key by key.
- **`patch_workflow_graph`** — Studio UI incremental edits only; not for
  building flows from scratch.
- **`apply_template`** requires `project_id` — not the same as org-only template
  list.
- **Paid plans vs shared instance** — provisioning is **`loxtep-workspace`**,
  not this Agent-Scope Skill.
- **Agent issues/goals** — use **`loxtep-agent-workspace`** (`loxtep_context`
  tool), not `loxtep_workspace`.

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/data-workflows.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/data-workflows.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Scoped to ONLY the identifiers listed; least-privilege per operation. Fail-closed.
name: data-workflows
description: Author and operate data workflows, connections, and data products.
scope:
  data_products: []
  connectors: []
  workflows: []
  domains: []
  queues: []
permissions:
  data_products: [read, create, write, delete]
  connectors: [read, create, write, delete]
  workflows: [read, create, write, delete]
  queues: [read]
```

<!-- END loxtep skill-scope (skill-package-v1) -->

## Implementation notes

**Internal flow identifiers:** Flow A–J, Flow E (compose bundle), S0–S3 user
story refs, P1/P2 PKO handoffs — routing detail for agents; not user-facing
labels.

**PKO handoffs:** Connect (`connect-external-system`) ends with `connector_id` +
samples → Products bundle authoring here (Trigger at ingest head). P2 = design +
deploy ingestion workflow. Delivery = Flow D (Target at tail).

## Skill attribution (required)

MCP tool calls need a resolvable skill name. Prefer `_metadata.skill_name`;
otherwise the server infers from the operation map or `X-Skill-Name`.
Unresolvable calls are denied (`MISSING_SKILL_ATTRIBUTION`). The skill name also
drives scope checks.

Iceberg writes (`enable_iceberg_table`, `rebuild_iceberg_table`,
`set_iceberg_history`, `set_iceberg_indexes`) must be attributed to this skill.
The operation map infers `loxtep-analytics` for those names, and that read-only
skill is denied (`OPERATION_DENIED`).

Bundle save and Iceberg enable both take this skill name:

```json
{
  "operation": "save_workflow_bundle",
  "project_id": "...",
  "dry_run": true,
  "files": { "...": "..." },
  "_metadata": { "skill_name": "data-workflows" }
}
```

Enable Iceberg with the same skill name:

```json
{
  "operation": "enable_iceberg_table",
  "data_product_id": "...",
  "_metadata": { "skill_name": "data-workflows" }
}
```

## Auth

Reconnect the Loxtep MCP server to re-trigger OAuth — see **`loxtep-auth`**.

## References

- [User story catalog](../../../docs/skills-user-stories.md) (this repo)
- [Instance-specific source settings](../../../docs/workflows/instance-source-settings.md)

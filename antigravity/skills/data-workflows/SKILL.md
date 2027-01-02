---
name: data-workflows
description:
  Use when the user wants to build, deploy, or operate data workflows and data
  products. Covers Connect (wiring sources into workflows), Products (building
  and deploying), and the handoff to Meaning. GitHub-linked projects follow the
  repo path (commit, push, sync, deploy). Hosted projects use
  save_workflow_bundle for new flows.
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

Playbooks for **projects**, **workflow graphs**, **connections** (**Triggers**
at the ingest head, **Targets** at the delivery tail), **data products**, and
**delivery workflows** (`workflow_type: "delivery"`). Pair with
**`connect-external-system`** for sources and **`loxtep-deployments`** for
runtime. When you are onboarding a customer end to end, **`onboard-customer`**
picks the step; this skill does the workflow step it names.

## Before any authoring: is the project repo-led? (CRITICAL)

Run this checklist first, every time. It decides the whole path.

1. `loxtep_workspace` → `get_project` with `project_id`.
2. **Is the project GitHub-linked?** `workspace_mode: "repo"` (or
   `github_state: "linked"`) means the repo is the only source of truth. Use
   **Repo-led projects** below. Otherwise use **Hosted projects**.
3. **Are the files committed and pushed** to the linked branch? Files on disk
   are not the finish line. Committed and pushed is.
4. **Has the sync run?** Read `sync_path` and `github_last_sync_at` on
   `get_project`. `null` means no sync has ever run. Follow **First sync**.
5. **Only then deploy** (`deploy_workflow`).

A persisting `save_workflow_bundle` on a repo-led project creates drift from the
repo. The server refuses it with `REPO_LED_PROJECT` and returns a
`next_operation` (commit → push → sync). Follow that `next_operation`. Do not
retry with `allow_workspace_write: true` unless the project owner explicitly
asks for a workspace-only write, and say that it will drift.

## Decision tree

```
Any workflow change?
  → get_project FIRST (checklist above)
  → workspace_mode "repo" (GitHub-linked)?
      → write files under workflows/{workflow_id}/ in the repo
      → save_workflow_bundle dry_run=true only, as a validator (never persist)
      → loxtep lint → git commit → git push → sync (sync_path) → deploy_workflow
  → workspace_mode "hosted"?
      → get_entity_schemas (pattern: ingestion|enrichment|delivery)
      → write files locally, build the files map from them
      → save_workflow_bundle dry_run=true → fix → dry_run=false → deploy_workflow
  → NEVER: patch_workflow_graph node by node for a new flow (refused: NEW_FLOW_PATCH)

User editing an open flow in Studio (tiny incremental change)?
  → patch_workflow_graph only

After connect-external-system?
  → need a passing test_connector AND the user's authorization to ingest
  → see "After Connect" below for per-connector-type routing

User asks to "create a source/consumer data product"?
  → design the output (data-product-modeling) — NO create_data_product call
    (refused: STANDALONE_DATA_PRODUCT)
  → put data-products/{id}.json in the bundle → deploy
  → define its shape and field meaning with define-data-product-shape

User asks to deliver / push data out?
  → Flow D: workflow_type "delivery", data-product-trigger head, Target tail, grant

A person must decide before the flow continues?
  → approvals/{id}.json in the bundle (new flow) or patch_workflow_graph
    add_node entity_type "approvals" + connect_nodes_labeled "approved" (open flow)
  → decide the waiting event in Inbox: loxtep approvals list|approve|reject
  → requireApproval on defineDataWorkflow (SDK) prompts only during loxtep test,
    not in deployed runs; deployed flows need an approvals/{id}.json node
```

When a refusal arrives (`REPO_LED_PROJECT`, `STANDALONE_DATA_PRODUCT`,
`NEW_FLOW_PATCH`), call the `next_operation` it returns. Never work around a
guard.

## Repo-led projects (GitHub-linked)

The repo leads; the Loxtep workspace is a copy that sync updates.

1. **Author** under `workflows/{workflow_id}/` in the linked repo (layout
   below).
2. **Validate** with `save_workflow_bundle` `dry_run: true` (optional) and
   `loxtep lint --workflow <workflow_id>`. Fix every error.
3. **Commit** and **push** to the linked branch. Ask the user before you commit
   or push if they have not already said to.
4. **Sync** by the project's `sync_path`:
   - `webhook` — the push syncs automatically. Confirm `github_last_sync_at`
     moved forward on `get_project`.
   - `manual_github_sync` — start a pull from GitHub into the target instance:
     Studio **Pull** with the instance selected, or
     `loxtep projects pull --project-id <project_id> --instance-id <instance_id>`.
   - `loxtep push` writes the hosted workspace directly. It is not a sync for a
     repo-led project (it is the `cli_push` path of hosted projects with a local
     checkout).
5. **Deploy** that one workflow: `deploy_workflow` with `project_id`,
   `workflow_id`, `instance_id`. Do not use `deploy_project` or `loxtep deploy`
   for a one-workflow change. The first deploy of a project is `deploy_project`
   (what `get_journey_state` names when nothing is deployed yet).
6. **Read back** names and runtime ids (`get_workflow`, `get_runtime_mapping`
   with the `instance_id` you deployed to).

GitHub sync events use the `workflows-github-sync-requested` queue (see
**`loxtep-queue-tracing`**). To rename a workflow, bot, product or queue, edit
the package files; read
[references/display-names.md](references/display-names.md).

### First sync (linked, never synced)

`webhook_registered: false` and `github_last_sync_at: null` mean nothing has
moved from the repo to Loxtep yet. `get_project` `next_action` tells you the
first step. The first sync is started by hand:

1. **Check the CLI org.** `loxtep whoami` must show the project's organization.
   If it shows another organization, run `loxtep login` again and choose the
   project's organization. Do not push a project into the wrong organization.
2. **No `.loxtep/` folder in the repo?** Run `loxtep init` (registers the
   platform project; log in first) or `loxtep projects link <project_id>` for an
   existing project, then `loxtep attach --instance <instance_id>`. Commit the
   `.loxtep/project.json` it writes.
3. Commit and push, then run the manual sync:
   `loxtep projects pull --project-id <project_id> --instance-id <instance_id>`
   or Studio Pull. With a registered webhook the push itself syncs. Do not use
   `loxtep push` as the first sync; it writes the workspace directly and drifts
   from the repo.
4. Confirm `github_last_sync_at` is set before you deploy.

Do not run `loxtep projects clone` when the repo is already on disk.

## Hosted projects

Every flow starts with a project; all workflow operations need `project_id`.

1. **Session:** `loxtep_session` → `get_current_user`,
   `get_current_organization`.
2. **Project (Flow B):** `list_domains` + `list_projects`; reuse a project when
   ownership and deployment lifecycle are shared. Use another project in the
   same domain for execution isolation. Create a domain only for distinct
   semantic ownership; confirm with the user first. `create_project` needs
   `instance_id` when the org has two or more live dedicated instances. Detail:
   [references/project-bootstrap.md](references/project-bootstrap.md).
3. **Read types:** `get_entity_schemas` with `pattern`.
4. **Write files to disk** under `workflows/{workflow_id}/`, then build `files`
   from those paths. Never compose the bundle only inside the tool call.
5. **Save:** `save_workflow_bundle` `dry_run: true` → fix `validation_errors`,
   `relationship_errors`, `topology_errors` → `dry_run: false`.
6. **Deploy:** `deploy_workflow` (Flow H).

Local layout:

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

## Flow E — Compose the bundle

- Pre-assign every UUID. Wire nodes with `upstream_entity_id` /
  `upstream_entity_type`.
- `files` keys are relative to `workflows/{workflow_id}/` (`workflow.json`,
  `connections/{id}.json`). Do not prefix them with `workflows/{id}/`.
- `workflow_id` must be new or already owned by this project. Copying another
  project's is refused (`WORKFLOW_ID_OWNED_BY_OTHER_PROJECT`).
- A complete connection file (non-empty `key`, `name`, `type`, `status`, plus
  `configuration`) replaces saved `configuration`. A partial snippet merges.
- `apply_template` stays valid for catalog starter templates.
- Optional `instance_id` selects the workspace bucket. A refused target writes
  nothing, including on `dry_run`.

Full payload and the approval-node contract:
[references/bundle-example.md](references/bundle-example.md).

### Quality evaluation node

Catalog and Data Council quality rules are definitions; they do not run by
themselves. For each data product in the deployed workflow, if it has enabled,
unsuppressed effective rules and no declared `quality-rules` node for that
product, deploy synthesizes one in memory. The workspace is unchanged. The node
id comes from the workflow id and the data product id.

If the writer of the product's output queue cannot be identified unambiguously,
deploy adds no node and adds a warning that names the file to add. If that
generated node id is already declared, deploy adds no node and no warning.

Declare `quality-rules/{id}.json` yourself only when you want to choose the
node, or when deploy warns that it could not add one. On that file set
`quality_rule_id`, `data_product_id`, `workflow_id`, `project_id`, and
`organization_id`, and point `upstream_entity_id` / `upstream_entity_type` at
the node that writes the product's output queue. One node covers all of the
product's effective rules. Set `rules` to `{}` to subscribe to those rules.
Deploy fills them into the running node and leaves the saved file unchanged. A
`rules` object also subscribes when every key is `effective_rules`,
`effective_version`, or `rules_data_product_id`, and the node does not already
name a concrete rule (top-level `rule_type` `single_value`, a trimmed condition,
a finite threshold, a schema, a field, a non-empty constraints list, or a
non-empty `effective_rules` list). Any other key leaves the node as authored.
Deploy copies the effective set only when both `quality_rule_id` and
`data_product_id` are set. After deploy, send a batch and confirm
`get_quality_score` has a measured metric. **Never** on the Quality tab means
the evaluator is not running. If you deployed before this subscription behavior,
deploy again before measurements start.

### Data products come from the bundle

Data products are created by workflow design + deploy, not by
`create_data_product`. A standalone create makes an orphan with no
`workflow_id`, queues or `deployment_bindings`, and the server refuses it
(`STANDALONE_DATA_PRODUCT`). After deploy, `get_data_product` shows
`managed_by: "design-time"`, `deployed_by: "workflow-deployment"`. The product's
shape and field meaning are defined with **`define-data-product-shape`**
(`submit_shape_proposal`), not with org-level schema tools or
`update_data_product`.

## After Connect

- Require a passing `test_connector` and user authorization. `test_connector` is
  not ingest. `capture_samples` retrieves source rows (ask first).
- `list_connector_entities` after Test: rest-api, file-transfer, mongodb-source,
  postgres (`postgresql` / `postgres-source`), mysql-source.
- **rest-api / file-transfer:** `apply_template` (`template_type: workflow`,
  `template_slug: connector-ingestion`) → set entities, schedule, how → save →
  deploy. Or `confirm_connector_entity_selection`. The assessor fires the
  trigger; do not add a scheduler.
- **mongodb-source / postgres:** `confirm_connector_entity_selection` (prefer it
  over the database-cdc template).
- **mysql-source / mysql and other types:** start at `get_entity_schemas` and
  compose the bundle.
- **Catalog packages with `workflow_runtime: "catalog_sync"`:** one concrete
  `sync_entity` (not `all` / `*`), then save + deploy; `run_trigger` forces a
  tick (**`connect-external-system`**).
- Put the connector on a Trigger connection at the ingest head. Private-network
  connections keep `network_binding` on the org connector.

Repo-led projects still follow **Repo-led projects** for every one of these.

## Other flows

| Flow                                 | Use it for                                                                                                            | Load                                                                                       |
| ------------------------------------ | --------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| C — Omnichannel product              | one product fed by several sources in a project                                                                       | this skill (Flow E per source)                                                             |
| D — Delivery                         | outbound: `data-product-trigger` head, Target tail, `delivery_config`, grant                                          | [references/delivery-workflows.md](references/delivery-workflows.md)                       |
| F / F+ / I — Enrichment, SQL, fan-in | product-to-product, `zip_arrays`, `explode_array`, `filter`, `execute_code_function`, `query_trigger`, multi-supplier | [references/enrichment-and-sql-derivation.md](references/enrichment-and-sql-derivation.md) |
| G — SDK ingestion product            | write events from the user's own code                                                                                 | [references/deploy-and-runtime.md](references/deploy-and-runtime.md) + **`loxtep-sdk`**    |
| H — Deploy                           | deploy, poll, runtime mapping                                                                                         | below + [references/deploy-and-runtime.md](references/deploy-and-runtime.md)               |

Delivery essentials: `workflow_type` is `delivery` (never `consumption`). The
head is a `data-product-trigger` connection with
`configuration.source_data_product_id` (UUID). The Target connection carries
`connector_id`, `connector_mode: "outbound"`, and write policy on
`delivery_config` (never under `configuration`). Declare a delivery grant, then
deploy; grant changes need a redeploy.

### Flow J — Ingestion data product (workflow-first)

| Step | Action                                                                                                                                                                     |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0    | `get_project` → repo-led or hosted (checklist)                                                                                                                             |
| 1    | `connect-external-system` → `connector_id` (+ samples if authorized)                                                                                                       |
| 2    | Design the output (`data-product-modeling`, design only)                                                                                                                   |
| 3    | `get_entity_schemas`                                                                                                                                                       |
| 4    | Files on disk: `workflow.json`, Trigger connection, transforms, `data-products/{id}.json`. Declare `quality-rules/{id}.json` only to choose the node, or when deploy warns |
| 5    | Repo-led: dry run → lint → commit → push → sync. Hosted: dry run → persist                                                                                                 |
| 6    | `deploy_workflow`                                                                                                                                                          |
| 7    | `get_data_product` shows `workflow_id` + `deployment_bindings`; `get_quality_score` measured after the first batch                                                         |
| 8    | Shape and meaning: **`define-data-product-shape`**                                                                                                                         |

## Flow H — Deploy

Design-time saves create the graph only. Queues and bots exist after deploy.

Studio has one instance selector. The selected instance is where you edit,
deploy and observe; each instance holds its own copy of the project workspace.
With no instance selected, deploy and Observe are refused with
`Select an instance to deploy and observe.` Pass the target as `instance_id`.

1. `loxtep_workspace` → `list_instances`.
2. `loxtep_build` → `deploy_workflow` (`project_id`, `workflow_id`,
   `instance_id`) for one workflow; `deploy_project` for a first deploy or
   several changed workflows (it snapshots the project).
3. For a `deploy_workflow` id, `loxtep_observe` → `get_deployment` until
   `deployed` or `failed`. Follow **`loxtep-deployments`** polling rules.
   `deploy_project` returns either an existing `deployments` row id or a project
   deploy run id. When `force_redeploy` is false (the default) and the project
   and instance already have a `pending` or `in_progress` `deployments` row, it
   returns that row's id with the message
   `A deployment is already in progress. Use force_redeploy: true to override, or poll this deployment_id for status.`
   Poll that id with MCP `get_deployment`. Otherwise it returns a
   `project_deploy` run id. MCP `get_deployment` does not resolve a run id and
   returns `Deployment not found`. Poll the run id with REST GET or CLI
   `loxtep deployments get`, and poll `list_deployments` by each `workflow_id`
   and the same `instance_id` once workflows are submitted.
4. `loxtep_build` → `get_runtime_mapping` for bots and queues. Pass the
   `instance_id` you deployed to (otherwise the session bind instance is used).
5. SDK writes only after deploy (**`loxtep-sdk`**).

Promote stage → prod by redeploying to the prod instance with rebinding (sibling
products, per-instance connection bindings), never by sharing one runtime:
[references/environment-bindings.md](references/environment-bindings.md).

## Pitfalls

- **Persisting save on a linked project** — refused `REPO_LED_PROJECT`. Commit,
  push, sync, then deploy.
- **Files on disk but not committed** — not done on a repo-led project.
- **`create_data_product` for new flows** — refused `STANDALONE_DATA_PRODUCT`.
  Embed `data-products/{id}.json`.
- **`patch_workflow_graph` for a new flow** — refused `NEW_FLOW_PATCH`. Use
  `get_entity_schemas` → `save_workflow_bundle`.
- **Missing `project_id`** on project-scoped calls.
- **Quality rules alone never run** — deploy the producing workflow. Deploy adds
  an evaluator when the product has effective rules and none is declared.
  Declare one only to choose the node, or when deploy warns it could not.
- **`workflow_type: "consumption"`** — removed. Use `delivery`.
- **SDK writes before deploy** — fail by design.
- **Enrichment before its source** — deploy the producing workflow first and
  confirm the source product's `deployment_bindings`.
- **`source_queue` on a data-product-trigger** — ignored; use
  `source_data_product_id`.
- **Write-policy keys under `configuration`** — refused; use `delivery_config`
  or `ingestion_config`.

More refusals and their exact codes:
[references/pitfalls.md](references/pitfalls.md).

## When to load a reference

- Deploy fails on `batch_size`, `runtime_memory_mb`, `runtime_settings`, or
  `CONNECTION_FIELD_CONFLICT`:
  [references/runtime-tuning.md](references/runtime-tuning.md).
- A node needs fanout or partitioning, or `transition_partitions`:
  [references/execution-parallelism.md](references/execution-parallelism.md).
- The user authorizes moving a source position or pausing a bot:
  [references/node-checkpoints.md](references/node-checkpoints.md).
- Deploy fails closed on an undeclared environment, or you set
  `environment_key`:
  [references/environment-bindings.md](references/environment-bindings.md).
- You need the full operation table:
  [references/mcp-mapping.md](references/mcp-mapping.md).

## When to use

- Projects, flows, templates, data products, Triggers / Targets, bundles.
- Omnichannel products across sources (S2); delivery workflows (S3).
- SDK ingestion: create the `sdk` connector with **`connect-external-system`**,
  then this skill for the graph, then **`loxtep-sdk`**.
- The product did the wrong thing: **`report-product-issue`**.
- Permissions / 403: **`loxtep-mcp-session`**. Runtime provisioning:
  **`loxtep-workspace`**. Agent issues/goals: **`loxtep-agent-workspace`**.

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

Flow letters (A–J) and S0–S3 are routing labels, not user-facing names. PKO:
Connect (`connect-external-system`) ends with `connector_id` + samples; P2 =
design + deploy the ingestion workflow; delivery = Flow D.

## Skill attribution (required)

MCP calls need a resolvable skill name. Prefer `_metadata.skill_name`; otherwise
the server infers it from the operation map or `X-Skill-Name`. Unresolvable
calls are denied (`MISSING_SKILL_ATTRIBUTION`).

Iceberg writes (`enable_iceberg_table`, `rebuild_iceberg_table`,
`set_iceberg_history`, `set_iceberg_indexes`) must be attributed to this skill.
The operation map infers `loxtep-analytics` for those names, and that read-only
skill is denied (`OPERATION_DENIED`).

```json
{
  "operation": "save_workflow_bundle",
  "project_id": "...",
  "dry_run": true,
  "files": { "...": "..." },
  "_metadata": { "skill_name": "data-workflows" }
}
```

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

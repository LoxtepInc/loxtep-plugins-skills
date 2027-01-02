<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Pitfalls and error detail

Load this when a save, deploy or workspace call is refused and the short pitfall
list in SKILL.md does not cover it (instance selection, `ambiguous_instance`,
`target_instance_missing`, write-policy keys, storage key, etc.).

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
  [`docs/workflows/instance-source-settings.md`](../../../../docs/workflows/instance-source-settings.md).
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
  disk. Write locally first. On a hosted project the MCP save is step two. On a
  repo-led project, commit and push, then sync (SKILL.md, Repo-led projects); a
  persisting save is refused with `REPO_LED_PROJECT`.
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
  Deploy the producing workflow. Deploy adds one evaluator in memory when the
  product has enabled, unsuppressed effective rules and no declared
  `quality-rules` node for it. The workspace is unchanged. Declare
  `quality-rules/{id}.json` only to choose the node, or when the deploy warning
  names that file because the output-queue writer could not be identified. Then
  verify `get_quality_score` after the first batch.
- Missing **`project_id`** on project-scoped workflow/connection ops.
- **Deployment required before SDK ingestion** — Creating workflows,
  connections, and data products via MCP only defines the graph. Queues and bots
  are **not provisioned** until the project is deployed to an instance. Do not
  attempt SDK event writes until deployment completes. See Flow H above.
- **`source_queue` on data-product-trigger** — not read at deploy; use
  `configuration.source_data_product_id` only. See
  [`docs/workflows/cross-workflow-enrichment.md`](../../../../docs/workflows/cross-workflow-enrichment.md).
- **Cross-workflow enrichment deploy order** — deploy the producing ingestion
  workflow and verify source DP `deployment_bindings` before deploying
  enrichment.
- **`deploy_project` is async.** REST `POST /workflows/projects/{id}/deploy`
  returns `run_id` and `deployment_id` (the same run id), `status` `requested`,
  or `status` `in_progress` with `joined: true` when it joins a running run.
  There is no `deployments` row for that id. Poll the run id with REST
  `GET /workflows/deployments/{deployment_id}` or CLI `loxtep deployments get`.
  That read applies the unsubmitted stall check in **`loxtep-deployments`**.
  When MCP `deploy_project` calls that POST, it returns `deployment_id`,
  `status`, and `message` from that body and does not return `run_id` or
  `joined`. MCP `get_deployment` reads the `deployments` table only and does not
  resolve the run id; it returns `Deployment not found`. Exception: before
  calling the POST, MCP `deploy_project` with `force_redeploy` false (the
  default) looks for a non-deleted `pending` or `in_progress` `deployments` row
  for the same project and instance. If it finds one, it returns that row's
  `deployment_id` and `status` with the message
  `A deployment is already in progress. Use force_redeploy: true to override, or poll this deployment_id for status.`
  and requests no deployment or follow-up. Poll that existing row with MCP
  `get_deployment` under the `never_started_pending` rules, not the project
  deploy stall rule. `force_redeploy: true` makes MCP `deploy_project` call the
  POST, which still joins an active project deploy run if there is one. REST
  `POST /workflows/projects/{id}/deploy` itself never returns an existing
  `deployments` row id. After workflows are submitted, poll `list_deployments`
  filtered by each `workflow_id` **and** the same `instance_id` you deployed to.
  Omitting `instance_id` still returns rows across all instances — never treat
  the newest `status=deployed` row as live for this project (see
  **`loxtep-deployments`**, #5090). From the handlers, not a live call.
  Unverified.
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
- **`deploy_workflow` requires `workflow_id`** — `deploy_project` submits the
  project's candidate workflows, then leaves out an inactive catalog workflow
  the workspace scan did not find. When the entity index supplied the
  candidates, it also leaves out an index id in neither the non-deleted catalog
  nor that scan. `deploy_workflow` targets exactly one. Pass `project_id`,
  `workflow_id`, and `instance_id`. See **`loxtep-deployments`**, bus bot
  adoption. From the handler. Unverified.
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

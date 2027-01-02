<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Deployment pitfalls (full)

Load this when a deploy is refused or behaves unexpectedly and the short list in
SKILL.md does not cover it.

## Pitfalls

- **A deploy failure the product should not have produced:** submit it with
  **`report-product-issue`**. Include the deployment id, the instance, the
  command or operation, and the error text.
- **`list_deployments` live status needs `instance_id`.** Studio and ADR 0013
  scope deploy status per selected instance (#5087). MCP `list_deployments`
  still accepts an omitted `instance_id` and returns deployments across all
  instances. For “is this project/workflow live on this instance?”, always pass
  `instance_id` (or filter the result and fail closed if more than one instance
  appears). Do not pick the newest `status=deployed` row across instances
  (#5090).
- **Display names come from the checked-in package.** For a GitHub-backed
  project, bot `name`, product `name`, and queue labels change only by editing
  workflow files, then `loxtep lint` → `loxtep push --workflow-id <id>` →
  `deploy_workflow` for that workflow → read back design-time names and
  `get_runtime_mapping`. Output and error queue labels are
  `output_queue_display_name` and `error_queue_display_name` on the node that
  owns the queue. A declared name is applied to the existing queue id. An unset
  field keeps the generated label and does not replace a stored one. Do not
  rename with `update_workflow`, `update_data_product`, or Observe
  event-settings. If the platform build rejects those fields or does not apply a
  declared label, stop and submit it with **`report-product-issue`**. See
  **`data-workflows`**
  ([references/display-names.md](../../data-workflows/references/display-names.md)).
  Do not rename the queue through an API. A scoped redeploy must keep declared
  labels, immutable bot/queue ids, bindings, and checkpoints, and must not start
  or unpause any other workflow.
- **Deploy is required after ANY graph change** — adding or removing nodes,
  wiring edges, updating transformation configs, or changing the trigger
  schedule are all design-time operations that have no runtime effect until
  `deploy_workflow` is called again. A workflow with `graph_wired: true` but not
  yet (re)deployed will not reflect those changes at runtime. Always redeploy
  after modifying a workflow graph, even if the workflow was previously deployed
  successfully.
- **Instance provisioning** is `loxtep_workspace` — different facade. This
  Agent-Scope Skill assumes the target instance already exists.
- **Workflow authoring** (create, update, graph) is `loxtep_build` via the
  `data-workflows` Agent-Scope Skill. This Agent-Scope Skill handles
  _deployment_ of authored workflows.
- **`force_redeploy`** lets `deploy_workflow` or `deploy_project` start while a
  deployment for that workflow is still `pending` or `in_progress` on the target
  instance. The conflict is per workflow on that instance; a pending or
  in_progress deployment of the same workflow on another instance does not
  block. Without it, REST `POST /workflows/deployments` returns error code
  `DEPLOYMENT_IN_PROGRESS`. The message is
  `A deployment is already in progress for this workflow (<deployment_id>)`.
  `error.details` holds `deployment_id`, `status`, `instance_id`, and
  `project_id`. Poll that `deployment_id`. `force_redeploy` skips this guard.
  `deploy_project` does not use this workflow-on-instance conflict check. The
  deploy path does not consult this flag when it uploads code. REST
  `POST /workflows/projects/{project_id}/deploy` with `version_id` set returns
  HTTP 409 when a project deploy run for that project and instance is already in
  progress, and does not join it. `force_redeploy` does not skip that 409.
  Without `version_id`, that POST still joins the in-progress run. MCP
  `deploy_project` does not send `version_id`.
- **`expected_workspace_revision`** on `deploy_workflow` is optional (`sha256:`
  plus 64 hex digits). Pass `workspace_revision` from `get_workflow_graph` for
  the same instance. Do not pass `deployment.workspace_revision`. When it is
  set, the MCP tool skips its own already-in-progress pre-check and
  `POST /workflows/deployments` owns revision checks and conflicts. A
  `success: false` POST body is a tool error. REST echoes
  `expected_workspace_revision` on success as the digest of the selected
  workflow in that instance workspace. Unpinned shared legacy workflows with no
  workspace root omit it and do not claim a verified revision. Mismatch is HTTP
  **409**
  `Selected workflow revision is not in the target instance workspace. Pull or save the requested workflow and retry.`
  (`error.details`: `expected_workspace_revision`, `workspace_revision`,
  `instance_id`). Missing from the selected workspace is HTTP **404**
  `Workflow not found in the selected instance workspace; pull or save it there before deploying.`
  The worker fails a queued pin that no longer matches:
  `Cannot deploy selected workflow revision <expected>: target workspace contains <actual>. Pull or save the selected workflow on this instance and retry.`
  Deploy materializes the executable bundle from that instance workspace
  (`materializeSelectedWorkflow`), not a stale generated bundle or project-wide
  transformations. (From code and unit tests, not a live call.)
- **`skip_validation`** on `deploy_workflow` bypasses pre-deploy validation
  (graph completeness, connection tests). Use only for known-good redeployments.
- **Catalog `targetSchema` on `deploy_workflow`.** When no Shape is applied (no
  `data_product_schema_applications` row) and the workflow entity `schema` is
  present, deploy writes that `schema` to `data_products.schema` on insert and
  redeploy. A `schema` that is not a JSON object fails deploy
  (`DeployedCatalogSchemaError`). When an applied Shape exists, deploy does not
  overwrite that snapshot. A missing catalog row, or a row with no `schema`
  property, fails closed even when the workflow omits `targetSchema`. If
  `targetSchema` is present and the string enums disagree with the catalog
  `targetSchema`, or the catalog schema is not a JSON object, deploy fails
  closed instead of keeping stale enums or replacing the Shape snapshot. Approve
  a Shape version that includes the workflow `targetSchema`, then deploy again.
  (From code and unit tests, not a live call.) See
  [Shape, application, and catalog snapshot](https://github.com/LoxtepInc/loxtep/blob/development/docs/concepts/shape-application-catalog-snapshot.md#workflow-deploy-and-the-catalog-snapshot).
- **Status values:** `deploy_workflow` returns status `requested`.
  `get_deployment` on that id reads `pending` immediately, then `in_progress`,
  then `deployed` or `failed`. A failed event emit and an early or precheck bot
  failure show as `failed` with the error. REST GET-by-id, REST list, CLI
  `deployments get`, MCP `get_deployment`, MCP `list_deployments`, and
  `get_runtime_mapping` (latest deployment row only) can store `failed` with
  `failure_reason` `never_started_pending`. The deployment bot can store
  `superseded_in_batch` (polling rules above). A project deploy run id is not
  one of those rows. REST GET-by-id and CLI `deployments get` apply the
  unsubmitted stall check to it. MCP `get_deployment` does not resolve it. A
  LeoCron bot (`sweep-never-started-deployments`, every 5 minutes) also marks
  those stale rows without a poll. Poll paths still apply the same check on
  read. Poll `get_deployment` for async deploy completion. `list_deployments`
  filters on `deployed` for the deployed set. `status` is applied after the
  never-started check. `status=pending` and `status=in_progress` lists and their
  totals omit rows this read stored as `failed`. `status=failed` includes them.
  See the polling rules for which filters are in scope on each path.
- **Customer-VPC connections** (`network_binding: customer_vpc` / `private`,
  `require_private_network: true`, or `mongodb-source` / `mongodb` /
  `mongodb-destination` (`mongodb_destination`)) register on
  `connectors-private`. Unset memory stays `connectors-private-512`. `256`,
  `512`, `1024`, `2048`, and `custom` select that private size. Shared
  `connectors-*` workers stay off the customer VPC. Probe and sample still
  resolve `connectors-private-512`. If deploy cannot find the private Lambda,
  inspect the instance runtimes stack first (**`loxtep-instances`**). Leave
  shared workers off the VPC. Memory values and the `"custom"` errors are in
  **`data-workflows`**
  ([references/runtime-tuning.md](../../data-workflows/references/runtime-tuning.md)).
- **Preserve networking on upgrade:** workflow `force_redeploy` re-reads org
  connector metadata (`network_binding`, `credential_parameter_store_refs`) and
  does not change subnet or security-group attachment. Instance runtimes
  upgrades re-read `connection_details.connector_vpc` and patch `VpcConfig` on
  every private connector function (`connectors-private-256`, `512`, `1024`,
  `2048`, and the custom private clone). The primary resolver still matches
  `connectorsprivate512`. Clearing `connector_vpc` removes `VpcConfig` from
  every private tier. Change subnets/SG with `update_instance` or the instance
  settings UI. Connector test vs ingest remains **`connect-external-system`** —
  deploy is not a connectivity probe.

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Deploy, runtime mapping and SDK ingestion

Load this when you deploy, poll a deployment, resolve bots and queues for the
SDK, or need the deploy parameter and naming details.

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

| Step | Action                           | Tool               | `operation`           | Key args                                                                                                                                                                    |
| ---- | -------------------------------- | ------------------ | --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | Ensure instance exists           | `loxtep_workspace` | `list_instances`      | —                                                                                                                                                                           |
| 2a   | Deploy full project              | `loxtep_build`     | `deploy_project`      | `project_id`, `instance_id`                                                                                                                                                 |
| 2b   | Deploy single workflow           | `loxtep_build`     | `deploy_workflow`     | `project_id`, `workflow_id`, `instance_id`                                                                                                                                  |
| 3a   | Poll a workflow deployment       | `loxtep_observe`   | `get_deployment`      | `deployment_id` from `deploy_workflow`                                                                                                                                      |
| 3b   | Poll a project run id            | REST or CLI        | —                     | `deployment_id` from `deploy_project` only when it is a run id. MCP `get_deployment` resolves an existing `deployments` row returned by `deploy_project`, but not a run id. |
| 4    | Resolve queues                   | `loxtep_build`     | `get_runtime_mapping` | `workflow_id`, `project_id`, optional `instance_id` (the instance you deployed to)                                                                                          |
| 5    | Archive (decommission) when done | `loxtep_build`     | `archive_workflow`    | `project_id`, `workflow_id`, optional `instance_id`, `force`                                                                                                                |

**Choosing `deploy_project` vs `deploy_workflow`:**

| Use case                          | Operation                                                   | Why                                                                                                                                                                                                                              |
| --------------------------------- | ----------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| First deploy to an instance       | `deploy_project`                                            | Deploys every workflow from the current synced workspace. Does not create a project snapshot or check out an older commit.                                                                                                       |
| Promote stage → prod              | `deploy_project` / `deploy_workflow` to a **prod** instance | **Promote the flow with rebinding** — sibling products (`logical_key` + `environment_key`) and per-instance connection bindings. Never treat “deploy the same product runtime across stage and prod” as promotion. See ADR 0013. |
| Iterating on a single workflow    | `deploy_workflow`                                           | Faster — targets one workflow. Ideal during development.                                                                                                                                                                         |
| After changing multiple workflows | `deploy_project`                                            | Deploys the current synced workspace for the workflows in the project together. Does not create a project snapshot.                                                                                                              |
| Redeploying after a graph change  | `deploy_workflow`                                           | Quick redeploy of just the affected workflow.                                                                                                                                                                                    |

Which workflows `deploy_project` deploys is in **`loxtep-deployments`**, bus bot
adoption. It leaves out an inactive saved workflow the workspace scan did not
find. It also skips an entity-index workflow that is neither saved nor found by
that scan. Active workflows are still submitted when the scan did not find them.
Unverified.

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

- `deploy_project` — Deploys the current synced workspace. Omitting `version_id`
  does not create a project snapshot and is not a `restore_version` rollback
  point. MCP `deploy_project` does not accept or send `version_id`. REST and the
  released SDKs can set `version_id` to a Git commit SHA from `list_versions`.
  The synced commit (`projects.github_last_commit_sha`) must be that commit (the
  full SHA, or a prefix of at least 7 characters of that one 40-character synced
  SHA). The pin is a guard. The deploy does not check out an older commit, and
  the SHA is not the `versions/{version_id}/` folder. A mismatch is HTTP 400 and
  nothing is deployed. If a project deploy run for that project and instance is
  already in progress, a pinned request is HTTP 409
  `A deployment of this project is already in progress. This commit was not deployed. Retry after that deployment finishes.`
  and does not join. `force_redeploy` does not skip that 409. Without
  `version_id`, REST still joins (`status` `in_progress`, `joined: true`). A
  workflow deploy still writes a `deployment_version` row. Its
  `source_version_id` is the workflow deploy context `version_id` when that
  field is set. The project pin is not copied onto that request.
- `deploy_workflow` — Creates a `deployment_version` record for the targeted
  workflow (version_number auto-increments per workflow+instance). Does **not**
  create a full project snapshot — use `create_snapshot` manually if you need a
  restore point.

**After deployment**, use the SDK to write events — **not** HTTP directly. The
agent must resolve the runtime configuration so the SDK client knows which bot
and queue to target:

1. `loxtep_build` → `get_runtime_mapping` with `workflow_id`, `project_id`, and
   the `instance_id` you deployed to
2. From the response, identify the **connection entity's container** (match by
   `entity_id`)
3. Extract the `bot_ids[0]` (the deployed bot) and `queue_ids` (input queue) for
   that container
4. Configure the `@loxtep/sdk` client with `instance_id`, `bot_id`, and the
   resolved queue — then write events via the SDK's stream bus

**Recommended agent sequence for SDK ingestion:**

1. Complete Flows B/C/E (project + workflow + graph with connection + data
   product). Deploy adds one quality evaluation node when the product has
   effective rules and none is declared. Include `quality-rules/{id}.json`
   before saving only to choose that node, or when a deploy warning names the
   file.
2. Ensure user has an instance (`loxtep_workspace` → `list_instances`)
3. Deploy:
   - **Quick iteration:** `loxtep_build` → `deploy_workflow` with `project_id` +
     `workflow_id` + `instance_id`
   - **Production release:** `loxtep_build` → `deploy_project` with
     `project_id` + `instance_id`
4. Poll `get_deployment` until status is `deployed` or `failed` when the id is a
   `deploy_workflow` row. Check the message returned by MCP `deploy_project` to
   tell which kind of id it returned. If `force_redeploy` is false (the default)
   and any non-deleted `deployments` row for that project and instance is
   `pending` or `in_progress`, MCP `deploy_project` returns one such row's
   `deployment_id` and `status` with the message
   `A deployment is already in progress. Use force_redeploy: true to override, or poll this deployment_id for status.`
   It does not call the REST deploy endpoint and requests no new deployment.
   Poll that existing row with MCP `get_deployment`, REST
   `GET /workflows/deployments/{deployment_id}`, or CLI
   `loxtep deployments get`, under the `never_started_pending` rules.

   Otherwise MCP `deploy_project` calls REST
   `POST /workflows/projects/{id}/deploy`. This includes every call with
   `force_redeploy: true`. MCP does not send `version_id`. That REST endpoint
   returns a `project_deploy` run id, never a `deployments` row id, except when
   the body sets `version_id` and a project deploy run for that project and
   instance is already in progress: HTTP 409
   `A deployment of this project is already in progress. This commit was not deployed. Retry after that deployment finishes.`
   That 409 does not join the run, and `force_redeploy` does not skip it.
   Without `version_id`, REST returns the id of an active run for the project
   and instance (an `in_progress` run requested less than 6 hours ago: `status`
   `in_progress`, `joined: true`, and it requests a follow-up run) or starts a
   new run (`status` `requested`). It does not do the MCP check for an existing
   `deployments` row. REST returns the run id as both `run_id` and
   `deployment_id`; MCP `deploy_project` returns it as `deployment_id` and does
   not return `run_id` or `joined`. MCP `get_deployment` does not resolve a
   project deploy run id and returns `Deployment not found`. Poll that id with
   REST `GET /workflows/deployments/{deployment_id}` or CLI
   `loxtep deployments get` (unsubmitted stall rule in
   **`loxtep-deployments`**). A pinned run that fails because the synced commit
   changed before fan-out is `failed` on that GET, with `data.error` set to the
   pin rejection. From the handlers, not a live call. Unverified.

   Follow **`loxtep-deployments`**, Deployment status polling rules, including
   `never_started_pending` and `superseded_in_batch` for `deployments` rows. MCP
   `get_deployment` and `list_deployments` apply the 15-minute never-started
   check on that read and return the failed row. `list_deployments` checks every
   `pending` or `in_progress` row in the caller's organization plus any
   `project_id`, `workflow_id`, `instance_id`, and `orphaned` filters, persists
   the flips, then applies `status`, the total, and pagination. A
   `status=pending` or `status=in_progress` list omits rows this read stored as
   `failed`. A `status=failed` list includes them. `get_runtime_mapping` applies
   the check to the latest deployment row only, then reports the deploy as
   failed. A LeoCron bot (`sweep-never-started-deployments`, every 5 minutes)
   also marks those stale rows without a poll. Poll paths still apply the same
   check on read. REST `POST /workflows/deployments` (and MCP `deploy_workflow`
   when `expected_workspace_revision` is set) also applies that never-started
   check to conflicting `pending` or `in_progress` rows for this workflow on the
   target instance, then accepts the new deploy. A live row in that scope
   returns error code `DEPLOYMENT_IN_PROGRESS` with the blocking
   `deployment_id`. MCP `deploy_workflow` with `force_redeploy` false and no
   `expected_workspace_revision` returns the existing row as already in progress
   and does not fail stale never-started rows. A pending or in_progress
   deployment of the same workflow on another instance does not block.

5. `loxtep_build` → `get_runtime_mapping` with `workflow_id`, `project_id`, and
   the `instance_id` you deployed to — returns the deployed bot ID and queue
   names. The response `instance_id` says which instance the mapping came from.
6. Use the **`loxtep-sdk`** Agent-Scope Skill to bootstrap the SDK client with
   the resolved `bot_id` and queue, then write events via the stream bus
7. After the first batch, call `get_quality_score` and confirm at least one
   metric has a measured pass rate. **Never** means the evaluator is not
   producing measurements; do not report quality activation as complete.

**Runtime naming convention reference:** See the **`loxtep-sdk`** Agent-Scope
Skill for the full naming hierarchy and how to resolve queue/bot names from the
runtime-mapping API.

### Flow G — Build your own SDK-ingestion data product (end to end)

When a customer wants to write events from their own code into a new data
product, this is the complete happy path. The data product is fed by an **SDK
connection** node; **deploy** provisions the queue + bot and the data product's
runtime bindings; then the SDK resolves everything from the data product
**name**.

1. **Read schemas** — `get_entity_schemas` with `pattern: "ingestion"`.
2. **Compose bundle** — SDK connection + data product in `files` (Flow E).
   Deploy adds one `quality-rules` evaluation node when the product has
   effective quality rules and none is declared. Add the file yourself only to
   choose that node, or when deploy warns it could not.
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

---
name: loxtep-deployments
description:
  Use when the user wants to deploy a project or workflow to a runtime instance,
  check deployment status, list deployments, or inspect runtime mappings,
  including customer-VPC connector connections. Not the same as loxtep-workspace
  (provisioning) or data-workflows (authoring).
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/loxtep-deployments/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Deployments (Customer MCP)

Deploy projects and workflows to runtime instances, monitor deployment status,
and inspect runtime mappings.

## Verify native execution settings

When a deployment changes node parallelism, read the target's canonical schemas
and existing native registration first. Controls introduced by Loxtep #5250 and
SDK/CLI #134 use top-level node `execution`; #5446 applies fanout and
partitioning at the shared stream layer for every stream consumer, including
routes. Confirm those capabilities are deployed rather than assuming a local
schema proves runtime support. Use `data-workflows` for choosing the pattern and
authoring the setting.

- **Fanout:** one stream and one checkpoint; multiple invocations converge to
  it. Fixed `instances` includes the processing parent, or set `dynamic_fanout`
  instead of a fixed count. Preserve the logical bot and checkpoint when
  changing the supported fanout count or dynamic policy.
- **Partitioning:** fixed workers split key ownership and each maintains its own
  checkpoint. Optional `instances` (1–20, default 1, including that partition's
  parent) fans out inside each partition, or `dynamic_fanout` instead of a fixed
  count; changing only `instances` or the dynamic policy is ordinary save/deploy
  and reuses worker identities. Payload/event-id `key` is `event_id`,
  `mongodb_document_id`, or payload `fields` with optional `on_missing` (`error`
  default, or `event_id`). `key: "queue_file"` is partitioning-only (no
  `instances`/`dynamic_fanout`): each live S3 queue file maps to one worker.
  Studio does not list Queue file; set it on the node JSON. Deployment generates
  the worker set; customers do not supply worker indexes, generated bot IDs or
  checkpoint locations. An established layout change requires a supported
  transition, including returning multiple partitions to one worker. Use
  `loxtep_build` → `transition_partitions` on the exact instance with `node_id`
  (or legacy `connection_id` — exactly one), `instance_id`, and
  `partition_count`. Optional `target_key: "queue_file"` is a same-count key
  switch (drain through a shared live file end, keep worker ids and checkpoints,
  no replay). Apply of `target_key` requires the saved execution to already have
  `key: "queue_file"` and active fixed **route** workers at that count. Preview
  first, save the desired execution, then apply the returned plan_token. A count
  cutover pauses the old group, waits for idle, preserves its cursors, seeds
  replacement workers at the oldest committed checkpoint, commits ownership and
  unpauses. Reprocessing requires owner authorization. Repeat the same token,
  count, and `target_key` while incomplete; deploy the saved layout after
  completion to refresh the snapshot. Older native stacks report
  `native_cutover_unavailable` or `unsupported_key_transition`; report that
  prerequisite rather than changing group IDs, deleting workers or resetting
  cursors.

A matching registered bot with no `entity_config` fails deploy with:

```text
Cannot verify the registered execution layout: entity_config is missing
```

That bot lost its runtime settings (checkpoint recovery is one cause). Deploy
records it as `Connection <connection_id> registration failed: ` or
`Transformation <node_id> registration failed: ` followed by that sentence. For
a single-worker request, deploy restores the saved settings onto that identity
and keeps every existing checkpoint when the bot is the original unarchived
reader, scope/env and input/output checkpoints match the request, and there is
no partition, fanout, transition, or competing owner. Partitioned, fanout,
transitioning, and ambiguous cases still fail with this message. Deploy does not
infer a lost partition layout. Redeploy is the restore; there is no separate
recovery command. See the
[execution guide](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md#if-deployment-fails-with-entity_config-is-missing).

After an authorized deployment, read `loxtep_observe` → `list_observe_bots` on
the exact target instance. Compare `execution_settings` configured deployment
snapshot with effective native mode, instance_count (total invocations;
partitions × instances_per_partition when partitioning and dynamic is not
enabled), instances_per_partition, key, checkpoint model and workers. When
`dynamic_fanout` is enabled, workers carry `dynamic_fanout_decision` and
`selected_instances`. Effective `instance_count` is the sum of last-selected
counts only when the worker set is complete and every worker has a valid
decision; otherwise it is null. `instances_per_partition` is that common
last-selected count only when every worker selected the same count; otherwise
null. Effective includes the `dynamic_fanout` policy and `max_instance_count`
(partitions × max). Registration `execution_effective` (`executionSummary`)
stores `instance_count` and `instances_per_partition` as null and adds
`max_instance_count`. Readback is `unknown` when dynamic is enabled with an
invalid policy or with mode `single`. Partition completeness compares the
dynamic policy instead of `instances`. Readback compares instances_per_partition
and the dynamic policy; a mismatch there is reported as mismatch. Runtime
mappings store `execution_effective` on registered bots. Check the complete
worker set: fanout has one logical checkpoint, partitioning has an independent
checkpoint for each worker. Unknown, incomplete or mismatched values remain
unresolved; a Studio draft or successful deployment status is not enough. Read
available worker lag and registered memory separately. Do not sum duplicated
partition scans as unique input throughput.

Use an existing suitable Stage fixture to verify required ordering/retry/output
behavior and source load. Registration readback proves configuration
propagation, not execution correctness. Keep any unavailable live evidence
explicit and preserve checkpoints. See the
[execution guide](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md)
for selection criteria, tuning scopes and transition restrictions.

## Studio instance selector

Studio has one instance selector. The selected instance is where you edit,
deploy and observe. Each instance holds its own copy of a project's workspace,
and deploy reads the copy on the instance it deploys to, so Studio opens the
selected instance's copy.

- Workspace reads and saves, graph, reindex, Pull and Restore send the selected
  instance as `instance_id`. Pull fills that instance's copy from its branch
  (instance `metadata.repository_branch`, else the project branch, else `main`).
- Deploy sends the selected instance as `instance_id`. Observe and Connect use
  the same instance.
- Switching the instance shows `Deploys and Observe now use <name>.`
- With no instance selected, deploy and Observe are refused. The banner is
  `Select an instance to deploy and observe.` Pick one from the selector, or
  `Use <name>` when one active or provisioning instance remains.
- If the project has no copy on the selected instance yet, workspace reads fail
  with HTTP 409 `project_metadata_unavailable`. Pull from GitHub on that
  instance to create it.
- MCP, CLI and SDK deploy still pass `instance_id` for the instance you are
  deploying to. A missing or ambiguous deploy target is refused
  (`ambiguous_instance`).
- When a workspace call omits `instance_id`, the server picks a copy: the one
  instance with a deployment row, else stored `projects.instance_id`, else the
  oldest live dedicated instance. This is workspace resolution only. Deploy does
  not use it to choose a target when several instances exist.

## Design-time / runtime / global (ADR 0013)

| Layer            | What lives there                                                                                                                                                                                                                    |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Global (org)** | Meaning, RBAC, billing, connector catalog                                                                                                                                                                                           |
| **Design-time**  | Project / workflow graph + stable Connection and DP keys + **declared** connection bindings, data-product runtime slots, catalog sibling environments, delivery-grant destination overlays, and webhook ingress bindings in package |
| **Runtime**      | Per-instance bindings in DB (connector, queues/storage/bots) — applied from package on deploy                                                                                                                                       |

**Promote the flow** with rebinding: author/test on stage, deploy the
design-time artifact to a prod instance with prod connection bindings and
sibling catalog products (`logical_key` + `environment_key`). Never comingle
stage and prod product identity; never treat “same product runtime across stage
and prod” as the model. **Environment ≠ instance** — geo is same-env
multi-instance. `environment_key` is an open string (franchise, location,
`stage`, `prod`, `dev`, or any other lowercase slug), not a closed set.

## Set / clear environment_key

Same `logical_key` + different `environment_key` are sibling products. Unset or
blank is **env missing** (empty Products peer list; do not invent `prod` or
invent peers). Aliases only: `staging`→`stage`, `production`→`prod`. Set or
clear the instance key with the REST PUT in **`loxtep-instances`**. Hosted MCP
`update_instance` on this tree rejects `metadata` and `environment_key`. CLI
`--environment-key` and SDK `instances.update` `environment_key` are
[loxtep-sdk#127](https://github.com/LoxtepInc/loxtep-sdk/pull/127) (open;
published npm not checked — unverified). Configure Instance has a free-text
Environment key field. Blank clears (stores `""`). The dialog lowercases and
applies the two aliases before the PUT. HTTP create stores `dev` when the key is
omitted. That default is a convenience, not a closed vocabulary.

**Composable bindings (#4876):** Declare stage/prod connectors in the project
package — `bindings[]` on each connection (prefer `environment_key`; optional
`instance_id` for geo) and/or `.loxtep/connection-bindings.json`. Do not stuff
two connectors into one scalar `connector_id`. `loxtep lint` validates the
declaration; deploy upserts `connection_instance_bindings` for the target
env/instance and still **fails closed** if prod is undeclared. Legacy
`connector_id` seeds the home instance only. `set_connection_instance_binding`
syncs into the package by default.

**Composable data-product runtime slots (#4877):** Declare expected
queues/bots/storage per env as `runtime_slots[]` on each data product (prefer
`environment_key`; optional `instance_id` for geo) and/or
`.loxtep/data-product-runtime-slots.json`. Optional `queue_name` / `bot_id` /
`storage` pin known handles; omit them when deploy resolves from topology. Lint
validates the declaration; deploy matches the target env and upserts
`data_product_runtime_bindings` — **fails closed** if a product declares slots
but omits the target env (no silent stage→prod copy).

**Composable catalog sibling environments (#4878):** Declare which environments
a logical product exists in as `sibling_environments[]` on each data product
(`{ "environment_key" }` only) and/or `.loxtep/data-product-siblings.json`. Same
`logical_key` + different `environment_key` are sibling catalog products (new
UUIDs). Do not put `instance_id` on a sibling environment — same-env geo stays
on `runtime_slots[]`. Lint validates the declaration. Deploy applies a matching
env through the catalog sibling write (new UUID on cross-env, no copy of stage
runtime binding rows) and **fails closed** when a product declares siblings but
omits the target env (no silent catalog sibling). A product with no
`sibling_environments` keeps the legacy catalog path.

**Cross-environment consumption:** A consumer (for example a
data-product-trigger) whose instance `environment_key` differs from the only
catalog row of the upstream product, with no catalog sibling for the target env,
fails closed with `Cross-environment consumption blocked` — unless
`data_product_runtime_bindings` already holds a binding with a queue for that
catalog row on that exact consuming instance. Then deploy succeeds: it attaches
to that existing queue; the queue and checkpoints are not replaced; no catalog
row is created or written. Without that binding it still fails closed. To
remediate, declare a target-env catalog sibling for the same `logical_key` with
a `runtime_slots[]` entry (`environment_key` of the target env, `queue_name` =
the existing queue), deploy that sibling first, then redeploy the consumer.

**Composable delivery-grant overlays (#4880):** Declare per-env destinations as
`destination_overlays[]` on each grant (prefer `environment_key`; optional
`instance_id` for geo) and/or `.loxtep/delivery-grant-instance-overlays.json`.
Each overlay’s `destination_config` is non-empty. `grant_id` is the subscriber
id. Lint validates the declaration; deploy upserts
`delivery_grant_instance_overlays` for the target env/instance and **fails
closed** if a grant declares overlays but omits the target env (no silent
stage→prod copy). A grant with no declaration keeps the existing per-instance
resolve path and does not invent a destination.

**Composable webhook ingress (#4879):** Declare per-env ingress as
`webhook_ingress_bindings[]` on each webhook-catch connection (prefer
`environment_key`; optional `instance_id` for geo) and/or
`.loxtep/webhook-ingress-bindings.json`. Optional `bot_id` / `output_queue` /
`container_id` pin known handles; omit them when deploy fills them from
topology. A present empty pin is refused. Lint validates the declaration; deploy
upserts `webhook_ingress_bindings` for the target env/instance and **fails
closed** if a connection declares bindings but omits the target env (no silent
stage→prod copy, and no DB-only invention). A connection with no declaration
keeps the topology persist path. A manifest entry for a connection this deploy
does not register is left for that connection's deploy.

Deploy **requires** `instance_id` for the instance you are targeting (no soft
`prefer_instance_id`, no silent “primary” / prior-deploy pin). Omit is allowed
only when the organization has exactly one unambiguous active target. Deploy
**fails closed** when `instance_id` is omitted under ambiguity (HTTP 409
`ambiguous_instance`), when `expected_environment_key` disagrees with the
instance’s `metadata.environment_key` (HTTP 409 `environment_key_mismatch`),
when required connection bindings, data-product runtime slots, declared catalog
sibling environments, declared delivery-grant destination overlays, or declared
webhook ingress bindings are missing for the target instance, or when product /
binding `environment_key` disagrees with the instance — except the
already-applied runtime-binding case under **Cross-environment consumption**
above.

## When to use

- "**Deploy** this project", "deploy workflow to instance"
- "**Promote** this flow to prod" (rebinding — not identity copy)
- "What's the **deployment status**?", "list deployments"
- "Show **runtime mapping**" for a project/workflow
- "**Redeploy**", "force redeploy"
- Private-network connections registering on `connectors-private` (unset ingest
  stays `connectors-private-512`)

## Prerequisites

- MCP auth. Project-scoped operations require `project_id`.
- Target `instance_id` must exist (see **`loxtep-workspace`** for provisioning).
- Cross-env deploy: declare prod bindings in the package (or set them via
  `set_connection_instance_binding`, which syncs into `bindings[]`) before
  deploy. Preflight: `list_connection_instance_bindings` with
  `preflight=true&instance_id=…`.

## Happy-path flow

1. `list_deployments` — see what's already deployed. For **live status** of a
   project or workflow on a chosen instance, **must** pass `instance_id` (and
   usually `project_id` / `workflow_id`). Omitting `instance_id` returns rows
   across all instances; never treat the newest `status=deployed` row as “live
   for this project” without that filter (or filter client-side and fail
   closed). See #5090 / ADR 0013 / #5087.
2. `deploy_project` — deploy an entire project to an instance.
3. `deploy_workflow` — deploy a single workflow (more targeted).
4. `get_deployment` — check status of a specific deployment.
5. `get_runtime_mapping` — inspect how a project/workflow maps to runtime
   resources.

## Bots already on the instance

`deploy_project` and `deploy_workflow` read that instance's bot list
(`GET /api/cron` through the Observe proxy) before they archive bots.

The scan parses every bot in that response before it applies the deploy-target
filter. A malformed bot of another project or workflow still fails the deploy.

Adoption is then scoped to the deploy target. `deploy_project` keeps only bots
whose `LOXTEP_PROJECT_ID` is the project being deployed. `deploy_workflow` keeps
only bots whose `LOXTEP_PROJECT_ID` is that workflow's project and whose
`LOXTEP_WORKFLOW_ID` is that workflow. Bots outside that scope are not adopted,
not recorded, and do not count toward `unmanaged_bots`.

Workspace lookup runs only for the target project, including when that project
has no bots on the bus.

A remaining bot is adopted when `LOXTEP_PROJECT_ID` and `LOXTEP_WORKFLOW_ID` are
both set, this organization has that project's workspace, and the workflow id is
in the workspace. The platform records a deployment of that workflow with status
`deployed`. `list_deployments` can show that row. The scan does not register a
bot. When a deployed version and a deployment row for that workflow on that
instance already exist, it updates those rows and merges the bot ids. It does
not insert a second row. When the recorded set is unchanged, the write is a
no-op: `adopted_at` and `updated_at` stay as they were.

The workflow deploy that follows keeps bots still on the bus for that workflow
registered, so they are not archived as orphans.

Bots the scan does not adopt are not written. The log line
`Adopted existing bus` includes the count `unmanaged_bots`. The deploy calls do
not return that list. After the deploy-target filter, remaining bots already
have `LOXTEP_PROJECT_ID` for the target project; a missing project id is out of
scope and is not unmanaged. A remaining bot is unmanaged when `deploy_project`
finds it missing `LOXTEP_WORKFLOW_ID`, when this organization has no workspace
for the target project, or when its workflow id is not in the workspace.
`deploy_workflow` filters bots without `LOXTEP_WORKFLOW_ID` out of scope, so
they do not count as unmanaged.

`deploy_project` still archives a bot of the project you are deploying when that
workflow is neither in the project catalog nor adopted. The archive sets the bot
paused and archived. Bots of other projects, and bots with no project or
workflow id, are left unchanged.

If the project catalog has no workflows, the project deploy still records
adopted workflows and archives nothing. The run finishes with reason
`no_workflows`. `get_deployment` on that project run reports status `failed` and
`error` `no_workflows`. Adopted rows can still appear in `list_deployments` with
status `deployed`.

If the bot list cannot be read, a bot's settings are malformed, or the workspace
read fails, the deploy fails and nothing is archived. On a project deploy run,
`get_deployment` reports status `failed` and the message in `error`. Fix the
cause named in the message, then deploy again.

A failed bot-list read:

```text
GET /api/cron failed for instance <id>: <message>
```

`<id>` is the instance id. `<message>` is the read error.

Settings the scan refuses include:

```text
GET /api/cron returned no body; refusing to treat that as an empty bus
```

```text
LeoCron bot is missing id
```

```text
Bot <botId> entity_config is not valid JSON: <message>
```

```text
Bot <botId> env.<key> disagrees between bot.env and lambda.env (<left> vs <right>)
```

`bot.env` and `lambda.env` are written as strings. BusInstall `register.js`
`fixTypes` then stores a numeric string as a finite number and `true` / `false`
as a boolean. Other env keys read a non-empty string as itself, a finite number
as its decimal string, and a boolean as `true` or `false`. An absent env map is
empty. A present null, empty string, NaN, Infinity, array, or object fails the
deploy. The scan does not default, skip, or drop that bot.

`LOXTEP_RUNTIME_MEMORY_MB`, when the key is present, must be a positive integer:
a safe integer greater than zero, or a decimal string of that integer such as
`512`. Zero, a negative, a fraction, a boolean, and any other type fail. An
absent key stays absent. The scan does not fill in 256. The same rule is used
for `lambda.env`. A workflow deploy that requests `"custom"` writes the
operator-configured override integer for that family (`connectors_private` when
the connection requires a customer VPC, otherwise `connectors`), not the token
`custom`. The token is not stored on this env key.

```text
Bot <botId> env.<key> must be a non-empty string
```

```text
Bot <botId> env.LOXTEP_RUNTIME_MEMORY_MB must be a positive integer
```

A workspace read that fails:

```text
Workspace lookup failed for project <projectId>: <message>
```

After adoption succeeds, the workflow deploy reads the bot list again before it
archives. If that read fails, the deploy fails and does not archive. This read
runs after the deploy has registered its own bots:

```text
Refusing to archive orphans for workflow <workflow_id>: live cron scan failed after bus adoption
```

Fix the bot-list read, then call `deploy_workflow` again.

## Revision and outcome evidence

Connect the reviewed local package revision to saved cloud definitions and
deployed runtime readback. Inspect local/cloud/Git differences before syncing a
Git-backed project; preserve workflow IDs, bindings, queues and checkpoints.
`loxtep push` saves definitions; deployment is a separate operation. Project
GitHub push/pull synchronizes the cloud workspace and GitHub, not definitions
into the current local checkout. Follow `loxtep-workspace` and the installed CLI
help for the selected sync direction.

Record the package commit or content revision, relevant SDK/native schema
version, exact deployed workflow/instance and runtime mapping. Local source
support does not establish published SDK or deployed service support. Prefer the
authorized workflow's deployment scope over an unrelated whole-project redeploy.
Follow existing native reviews and promotion policies; do not add a second
customer release gate.

Deployment readback establishes deployment. If the user requested working
delivery, finish with `loxtep-integration-verification` at the named endpoint.
Diagnose lag or materialization separately through `loxtep-data-operations`.
Record compatibility limitations for rollback: redeploying an old artifact does
not reverse persisted schema or data changes.

## Operations

| Facade           | Operation             | Scope        | Required                                   | Optional                                                           |
| ---------------- | --------------------- | ------------ | ------------------------------------------ | ------------------------------------------------------------------ |
| `loxtep_build`   | `deploy_project`      | project      | `project_id`, `instance_id`                | `force_redeploy`                                                   |
| `loxtep_build`   | `deploy_workflow`     | project      | `project_id`, `instance_id`, `workflow_id` | `force_redeploy`, `skip_validation`, `expected_workspace_revision` |
| `loxtep_observe` | `list_deployments`    | organization | — (live status: pass `instance_id`)        | `project_id`, `instance_id`, `workflow_id`, `status`               |
| `loxtep_observe` | `get_deployment`      | organization | `deployment_id`                            | —                                                                  |
| `loxtep_build`   | `get_runtime_mapping` | project      | `project_id`                               | `workflow_id`                                                      |

## MCP mapping

| Step            | Tool             | `operation`           | Scope        | Notes                                                                                                                           |
| --------------- | ---------------- | --------------------- | ------------ | ------------------------------------------------------------------------------------------------------------------------------- |
| List            | `loxtep_observe` | `list_deployments`    | organization | Live status **requires** `instance_id`; also filter `project_id`, `workflow_id`, `status`                                       |
| Deploy project  | `loxtep_build`   | `deploy_project`      | project      | Deploys all workflows in the project                                                                                            |
| Deploy workflow | `loxtep_build`   | `deploy_workflow`     | project      | Single workflow; pin with `expected_workspace_revision` from `get_workflow_graph`; `skip_validation` bypasses pre-deploy checks |
| Get status      | `loxtep_observe` | `get_deployment`      | organization | Returns status, timestamps, errors                                                                                              |
| Runtime mapping | `loxtep_build`   | `get_runtime_mapping` | project      | Shows how project resources map to runtime                                                                                      |

## Deployment status polling rules

- Only `get_deployment` the `deployment_id` returned by **this turn's**
  `deploy_workflow` or `deploy_project`. Never probe guessed, historical, or
  listed ids that this turn did not just return.
- Parallel `get_deployment` of multiple ids in one turn is forbidden unless
  **each** id was returned by a deploy call in that same turn.
- After a deploy in this turn, check that id once with `get_deployment` (or a
  filtered `list_deployments` that names that same id). Do not fan out across a
  candidate list.
- If status is still `pending` or `in_progress`, back off **30s**, then **60s**,
  then **120s**, and repeat at the **120s** cap until terminal status — still
  only for that same just-returned id.
- The `deployment_id` from `deploy_workflow` is pollable at once.
  `get_deployment` (and `GET /workflows/deployments/{id}`) on that id reads
  `pending`. The `deploy_workflow` response status is `requested` (the call was
  accepted). The stored row moves `pending` → `in_progress` → `deployed` or
  `failed`.
- If emitting the deployment event fails, REST `POST /workflows/deployments`
  returns HTTP 500 `Failed to initiate deployment` with
  `error.details.deployment_id` (and `error.details.error`). That row is
  `failed` with the emit error. Use that id with `get_deployment`; redeploy
  rather than waiting. See **Deploy**. An early or precheck failure in the
  deployment bot marks the same row `failed` with the error, so the id does not
  stay `pending`.
- REST `GET /workflows/deployments/{deployment_id}` (CLI
  `loxtep deployments get`), REST `GET /workflows/deployments` (list), MCP
  `loxtep_observe` `get_deployment` and `list_deployments`, and MCP
  `loxtep_build` `get_runtime_mapping` (the latest deployment row for that
  workflow only, `updated_at` descending) mark an accepted `pending` or
  `in_progress` row that has no valid `deployment.started_at`, and whose
  `deployment.requested_at` (else `created_at`) is at least 15 minutes old, as
  `failed`. The row is persisted. `deployment.failure_reason` is
  `never_started_pending`, `deployment.failed_at` is set, and `errors[]` gains
  the never-started message: make sure the
  `process-workflow-deployment-requested` bot is running and unpaused on the
  platform bus, confirm the requested queue is draining, then resubmit. The read
  returns that failed row. `get_deployment` and both REST reads include the
  updated deployment payload. `list_deployments` items return `status` `failed`;
  `failure_reason` stays on the stored deployment payload. `get_runtime_mapping`
  then returns an error that the deploy failed and includes that error text. It
  does not return a runtime mapping. A LeoCron bot
  (`sweep-never-started-deployments`, every 5 minutes) also marks those stale
  rows without a poll. Poll paths still apply the same check on read. REST
  `GET /workflows/deployments` and MCP `list_deployments` check every `pending`
  or `in_progress` row in the list scope, persist those flips, then apply
  `status`, the total, and pagination. A `status=pending` or
  `status=in_progress` list and its total omit rows this read stored as
  `failed`. A `status=failed` list includes them. REST scope before the check is
  the caller's organization, not-deleted deployments and projects, and any
  `project_id`, `workflow_id`, `instance_id`, `type`, `search`, and `orphaned`
  filters the caller passed. MCP scope before the check is the caller's
  organization, not-deleted deployments and projects, and any `project_id`,
  `workflow_id`, `instance_id`, and `orphaned` filters. `list_deployments` has
  no `type` or `search` filter. Studio's deployment list calls
  `GET /workflows/deployments` with `project_id`, `instance_id`, and `page_size`
  and no `status` filter (`useDeploymentsQuery` → `deploymentsApi.list` in
  `DeploymentStatusWidget`, `FlowsList`, and `FlowStatusChip`), so that read
  checks every pending or in_progress row for that project and instance. REST
  `POST /workflows/deployments` (and MCP `deploy_workflow` when
  `expected_workspace_revision` is set) also applies this never-started check to
  each matching `pending` or `in_progress` row for that `project_id` and target
  `instance_id` (same `configuration.workflow_id`, not deleted) before refusing
  a new deploy. A stale never-started row is stored as `failed` with
  `failure_reason` `never_started_pending`, then the new deploy is accepted. A
  live row in that scope still returns error code `DEPLOYMENT_IN_PROGRESS`. The
  message is
  `A deployment is already in progress for this workflow (<deployment_id>)`.
  `error.details` holds `deployment_id`, `status`, `instance_id`, and
  `project_id`. Poll that `deployment_id`. MCP `deploy_workflow` with
  `force_redeploy` false and no `expected_workspace_revision` does not reach
  this POST check: it returns the existing row's `deployment_id` as a success
  response ("already in progress") and does not fail stale never-started rows.
  `force_redeploy` skips the conflict guard. `deploy_project`
  (`POST /workflows/projects/{id}/deploy`) does not use this guard. If that
  queued event is processed later, the processor may still overwrite the row.
- When the deployment bot gets several requests for the same workflow and
  instance in one batch, it keeps the newest and marks each older minted row
  `failed`. `failure_reason` is `superseded_in_batch`.
  `superseded_by_deployment_id` is the kept id. `errors[]` starts with
  "Superseded by a newer deployment request for the same workflow and instance
  in the same batch".
- After a `never_started_pending` or `superseded_in_batch` failure, you may
  resubmit `deploy_workflow`. For a superseded row, poll the kept deployment id.
- On the first `not_found` for that just-returned id: back off **30s**, then
  **60s**, then **120s**, then **stop**. Report the id and the error. Do not
  call `get_deployment` for that id again on a later turn. Do not look up a
  different id. Do not call `deploy_workflow` / `deploy_project` again to "fix"
  `not_found`.
- `not_found` on a `deployment_id` that `deploy_workflow` just returned is no
  longer an expected race. Report it as a platform fault. The backoff-then-stop
  rule above still applies.
- Never call `deploy_workflow` again for a workflow while a deployment for it is
  `pending` or `in_progress` on that instance.
- Always pass full UUIDs to `get_deployment` and other ops — never truncated
  prefixes like `0a9e627d`.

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
  **`data-workflows`**, Display names. Do not rename the queue through an API. A
  scoped redeploy must keep declared labels, immutable bot/queue ids, bindings,
  and checkpoints, and must not start or unpause any other workflow.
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
  deploy path does not consult this flag when it uploads code.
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
  `superseded_in_batch` (polling rules above). A LeoCron bot
  (`sweep-never-started-deployments`, every 5 minutes) also marks those stale
  rows without a poll. Poll paths still apply the same check on read. Poll
  `get_deployment` for async deploy completion. `list_deployments` filters on
  `deployed` for the deployed set. `status` is applied after the never-started
  check. `status=pending` and `status=in_progress` lists and their totals omit
  rows this read stored as `failed`. `status=failed` includes them. See the
  polling rules for which filters are in scope on each path.
- **Customer-VPC connections** (`network_binding: customer_vpc` / `private`,
  `require_private_network: true`, or `mongodb-source` / `mongodb` /
  `mongodb-destination` (`mongodb_destination`)) register on
  `connectors-private`. Unset memory stays `connectors-private-512`. `256`,
  `512`, `1024`, `2048`, and `custom` select that private size. Shared
  `connectors-*` workers stay off the customer VPC. Probe and sample still
  resolve `connectors-private-512`. If deploy cannot find the private Lambda,
  inspect the instance runtimes stack first (**`loxtep-instances`**). Leave
  shared workers off the VPC. Memory values and the `"custom"` errors are in
  **`data-workflows`**, Tune event transport, batch size, and memory.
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

## Dedicated instance code bucket

Managed and self-hosted deploys upload the workflow code bundle and each
`code_key` object to `connection_details.code_bucket`
(`org-{org8}-{inst8}-{account}-code`) and set `entity_config.code_bucket` on the
nodes they register. Shared instances keep workflow code and the project
workspace on the platform bucket. Provisioning writes `code_bucket`; callers do
not send it. See **`loxtep-instances`**, Workflow code bucket.

The project workspace for a managed or self-hosted instance is the objects in
that same bucket: entity JSON, project export, GitHub pull and push, workspace
reindex, deployment manifests, templates, transformations, workspace save
(`PUT /workflows/projects/{project_id}/workspace`), and workflow graph read and
save. Postgres stores a derived index of those objects. A missing object is
`NoSuchKey`, `NotFound`, or a bare 404 (`$metadata.httpStatusCode` is 404 and
there is no `name`, `code`, or `Code`). A non-object error is not absence.
`NoSuchBucket`, `AccessDenied`, `AllAccessDisabled`, `InvalidBucketName`,
`PermanentRedirect`, and `SignatureDoesNotMatch` on `name`, `code`, or `Code`
are not absence. Any other read, parse, or bucket failure is not absence and
fails the request. The index does not fill in for an object that could not be
read.

Studio and deploy open the bucket with the instance's deployment role. A managed
instance with no deployment role uses the platform credentials, and the bucket
is still the instance code bucket. A self-hosted instance with no deployment
role fails the workspace open with HTTP 500. `error.message` is the sentence
below. `error.details` has the request id (`project_id` or `workflow_id`) and no
`code` or `name`:

```text
Self-hosted instance code upload requires a deployment role in connection_details. Refusing to upload workflow code with platform credentials. ObserveProxyRole is execute-api:Invoke only.
```

These failures return `success: false`. `error.message` is the sentence below.
For the bucket errors, `error.details.code` and `error.details.name` are set as
shown, plus `project_id` or `workflow_id`. The HTTP 400 sets
`error.details.organization_id` to the organization id.

`deploy_workflow` calls `POST /workflows/deployments` and sends `instance_id`.
The body's `instance_id` is the deploy target, and that instance selects the
bucket. Pass the instance you are deploying to. In Studio that target is the
selected instance. With no instance selected, deploy is refused.

An omitted `instance_id`, an empty string, or the nil UUID
`00000000-0000-0000-0000-000000000000` is allowed only when the organization has
exactly one unambiguous live target: one live dedicated instance, or (when none
are dedicated) one active instance. Soft prefer is forbidden: prior
`deployments.instance_id` pins and stored `projects.instance_id` are **not**
used to choose a deploy target when several instances exist.

When the organization has no active instance, the response is HTTP 400
(`no_active_instance` / `No active instance found for organization`). When more
than one dedicated (or more than one active with no dedicated) remains and
`instance_id` is omitted, the response is HTTP 409 `ambiguous_instance`. The
handler does not choose the earliest `created_at`, a prior deploy pin, or a
“preferred” instance.

Optional `expected_environment_key` on deploy fails closed with HTTP 409
`environment_key_mismatch` when the target instance’s `metadata.environment_key`
disagrees (aliases: staging→stage, production→prod).

A dedicated target uses only that instance's `connection_details.code_bucket`. A
shared target uses the platform bucket.

No `code_bucket` on the dedicated instance. The response is HTTP 500.

```text
Dedicated instance <id> (<type>) has no connection_details.code_bucket. Refusing to read or write the project workspace on the platform bucket.
```

`<id>` is the instance id. `<type>` is the instance type stored on the record,
in lower case, such as `managed` or `self-hosted`. `error.details.code` is
`dedicated_bucket_missing`. `error.details.name` is
`InstanceWorkspaceBucketError`.

Fix: upgrade the instance
(`POST /organizations/instances/{instance_id}/upgrade`) or `update_instance`
with `force_runtimes_redeploy: true`, wait until the runtimes stack update
finishes and `connection_details.code_bucket` is set, then retry. An
already-deployed runtimes stack is updated only when that runtimes request sets
`force_redeploy`.

An explicit `instance_id` that is not an active instance of this organization
returns HTTP 404 before the workspace opens. An active instance has `deleted_at`
null and status `active` (a blank status counts). Status `deleted`, `deleting`,
and `detached` are not deploy targets.

```text
Instance <id> is not an active instance for this organization. Refusing to fall back to another instance for deploy.
```

`<id>` is the instance id. `error.details.code` is `target_instance_missing`.
`error.details.name` is `InstanceWorkspaceBucketError`.

`POST /workflows/projects` stores `instance_id` when the body names a live
instance of this organization. Omitting it when two or more live dedicated
instances exist returns HTTP 409 `ambiguous_instance` and does not insert the
project. One dedicated instance, or none, stores no binding.

Studio workspace reads, saves, graph, and reindex accept optional `instance_id`.
Studio sends the selected instance on those calls. Any live instance of the
organization may be named; it opens that instance's copy of the workspace.
Workspace handlers do not silently open another instance bucket or the platform
bucket. Reindex POST runs the same selection before enqueue and does not open
S3. An explicit id that is not a live instance of the organization is HTTP 404
`target_instance_missing` and nothing is enqueued. When `instance_id` is
omitted, the selection is the one live dedicated instance with a deployment row,
then stored `projects.instance_id`, then the oldest live dedicated instance —
workspace resolution, not deploy targeting. On success the event includes the
resolved dedicated `instance_id`, including when the caller omitted it. Hosted
MCP `reindex_workspace` accepts optional `instance_id` and runs the same resolve
before emit. A stored `projects.instance_id` that is no longer live is HTTP 404
`tool_failed` with `error.details.error_class` `not_found`. `error.details.code`
stays `tool_failed`; the domain code is not copied.

In Studio, workspace storage is the selected instance's bucket. Open never
copies from the platform bucket onto a dedicated `code_bucket`. When
`.loxtep/project.json` is missing on the opened instance bucket, readers fail
closed with HTTP 409 `project_metadata_unavailable`, including when the platform
bucket still has a copy. Materialize with pull from git / Studio on that
instance. Pull and restore must send that instance's `instance_id`. Studio Pull
sends the selected instance and never omits `instance_id`. Pull
`PostInputSchema` requires `instance_id` (UUID). A missing, blank, or non-UUID
`instance_id` is HTTP 400 from validation. CLI/SDK Pull require `instance_id`
(fail closed; loxtep-sdk#125). MCP `restore_version` requires `version_id` and
`instance_id` (UUID of the target instance). It forwards both to Pull
(`commit_sha` + `instance_id`) and restores into that instance's workspace
bucket. A missing, blank, or non-UUID `instance_id` fails validation. The
entities GET message is `Project metadata is unavailable at <key>`.
`migratePlatformWorkspaceToDedicatedInstance` throws if called
(`Platform→dedicated migrate-on-open is deprecated (#5024).`).

`POST /workflows/deployments` passes the resolved target instance id into this
open, including when the body omitted `instance_id` and the organization has one
dedicated instance (or, with no dedicated instance, one active instance). That
open reads that instance bucket only. A missing `code_bucket` is still HTTP 500
`dedicated_bucket_missing`. Reindex POST runs the full selection before enqueue.
An explicit non-live id is HTTP 404 `target_instance_missing` and nothing is
enqueued. Success returns `{ project_id, enqueued, correlation_id }` and the
event includes the resolved dedicated `instance_id` even when the caller omitted
it. When the event includes `instance_id`, the indexer bot opens that instance
bucket only. A missing `.loxtep/project.json` there is `RuntimeError`
`Indexing failed`, with the reader's message on the error payload.

Export and unbound clone return 409 `project_metadata_unavailable` when the
opened dedicated bucket lacks `.loxtep/project.json`.

**Deploy** (`POST /workflows/deployments`,
`POST /workflows/projects/{id}/deploy`, `deploy_project` / `deploy_workflow`,
`loxtep deploy`) requires an explicit instance for the target environment when
more than one live target exists. Several live dedicated instances with no
`instance_id` on deploy return HTTP 409 before a deployment is requested:

```text
Organization has N dedicated instances and the deployment target is ambiguous. Pass instance_id for the instance you are deploying to. Refusing soft prefer.
```

`N` is the count of dedicated instances with `deleted_at` null and status
`active` (a blank status counts). `error.details.code` is `ambiguous_instance`.
`error.details.name` is `InstanceWorkspaceBucketError`. Status `deleted`,
`deleting`, and `detached` are left out of that count. When no dedicated
instance remains and more than one active instance remains, the message is
`Organization has N active instances and the deployment target is ambiguous. Pass instance_id for the instance you are deploying to. Refusing soft prefer.`

On HTTP 500 `Failed to initiate deployment` from `POST /workflows/deployments`,
read `error.details.deployment_id` and check it with `get_deployment` /
`GET /workflows/deployments/{deployment_id}`. The row is `failed` with
`deployment.errors` `Failed to emit deployment event: <message>`
(`error.details.error` is that `<message>`; the queue write is bounded at 15s).
Redeploy rather than waiting on it. If the row could not be marked failed, the
message is
`Failed to initiate deployment and could not mark tracking row failed` and
`error.details` is `{ deployment_id, emit_error }`. `webWrapper` maps `WebError`
context onto `error.details`.

`copyCodeKeysToInstanceBucket` leaves an object that is already in the instance
bucket in place. The source `GetObject` and the instance `HeadObject` both use
the same absence check: `NoSuchKey`, `NotFound`, or a bare 404
(`$metadata.httpStatusCode` is 404 and there is no `name`, `code`, or `Code`). A
non-object error is not absence. `NoSuchBucket`, `AccessDenied`,
`AllAccessDisabled`, `InvalidBucketName`, `PermanentRedirect`, and
`SignatureDoesNotMatch` on `name`, `code`, or `Code` are not absence. Any other
platform read fails the copy, including when the instance key is already there:

```text
Dedicated instance code object s3://<platform-bucket>/<key> could not be read (<message>). Refusing to leave the runtime on the platform bucket.
```

A platform object that is absent, and an instance object that is also absent:

```text
Dedicated instance code object s3://<platform-bucket>/<key> is not in the platform bucket, and it is not in the instance bucket <instance-bucket>. Refusing to leave the runtime on the platform bucket.
```

A check of the instance object that fails for a reason other than that absence:

```text
Could not check instance bucket object s3://<instance-bucket>/<key> (<message>). Refusing to copy the platform object over it.
```

The code-bundle copy above leaves an object already in the instance bucket in
place. It copies workflow `code_key` objects during deploy. A workspace open
does not copy a project prefix from the platform bucket.

If `code_bucket` is missing, the workflow deploy fails before upload:

```text
Cannot deploy to <type> instance <id>: connection_details.code_bucket is not set. The instance runtimes stack creates this bucket. Refusing to upload workflow code to the platform bucket.
```

`<type>` is `managed` or, for a self-hosted instance, `customer`. `<id>` is the
instance id. Use the same upgrade or `force_runtimes_redeploy` fix, then
`deploy_workflow` again. The next workflow deploy materializes from the selected
instance workspace, copies that bundle and `code_key` objects, and keeps any
object already in the instance bucket.

On a dedicated runtime, custom-code and MicroVM nodes without
`entity_config.code_bucket` throw:

```text
Dedicated instance runtime requires entity_config.code_bucket. Refusing platform bucket fallback (DATA_PRODUCTS_BUCKET_NAME, LOXTEP_S3_BUCKET, loxtep-code-storage).
```

Shared instances do not throw this. Deploy the workflow again after the instance
bucket is recorded so the node config gets `code_bucket`.

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/loxtep-deployments.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/loxtep-deployments.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Fail-closed: this Agent-Scope Skill's facades are RBAC-governed and carry no data-mesh resource scope.
name: loxtep-deployments
description: Deployment lifecycle management — RBAC-governed; no data-mesh resource scope.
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
`_metadata: { "skill_name": "loxtep-deployments" }`; otherwise the server infers
from the operation map or `X-Skill-Name`. Unresolvable calls are denied
(`MISSING_SKILL_ATTRIBUTION`). The skill name also drives scope checks.

## Auth

If MCP returns missing JWT / auth errors, reconnect the Loxtep MCP server to
re-trigger OAuth (Agent-Scope Skill **loxtep-auth**).

## References

- [User story catalog](../../../docs/skills-user-stories.md) (story **S14**)
- Connect + private test: **`connect-external-system`**
- Instance runtimes / VPC: **`loxtep-instances`**

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Deployment status polling rules (full)

Load this when a deployment stays `pending` / `in_progress`, fails with
`never_started_pending` or `superseded_in_batch`, returns
`DEPLOYMENT_IN_PROGRESS`, or `get_deployment` says `not_found`.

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

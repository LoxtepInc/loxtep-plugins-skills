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

## Before you deploy a repo-led project

When `get_project` says `workspace_mode: "repo"` (GitHub-linked), deploy only
after the change is committed, pushed and synced (`github_last_sync_at` moved
forward). Deploy reads the workspace copy on the target instance; an unsynced
repo change is not in it. See **`data-workflows`**, Repo-led projects. During
end-to-end onboarding, **`onboard-customer`** names the deploy step from
`get_journey_state`.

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

Set or clear `environment_key`, promote stage to prod, or handle an environment
mismatch: [references/environment-key.md](references/environment-key.md).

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
   closed).
2. `deploy_workflow` — deploy one workflow (`project_id`, `workflow_id`,
   `instance_id`). Prefer this for a one-workflow change.
3. `deploy_project` — deploy the whole project (first deploy, or several changed
   workflows). It deploys the current synced workspace. It does not create a
   project snapshot. MCP does not send `version_id`.
It snapshots the project. Which workflows it deploys is in [bus bot adoption](references/bus-bot-adoption.md).
4. Poll the id this turn's deploy returned (rules below). `get_deployment`
   resolves a `deploy_workflow` id. It does not resolve a project deploy run id.
5. `get_runtime_mapping` — inspect how the workflow maps to bots and queues.
   Pass the `instance_id` you deployed to (otherwise the session bind instance
   is used; with neither, the latest deployment across all instances can be
   returned). The response `instance_id` says which instance the mapping came
   from: the deployment's instance, or the selected catalog scope, or null for
   an unpinned catalog read. A missing mapping names that instance.

Deploys scan the instance's existing bots and adopt in-scope ones. If a deploy
reports `unmanaged_bots` or fails during that scan, read
[references/bus-bot-adoption.md](references/bus-bot-adoption.md). If the
deployment changes node parallelism, read
[references/native-execution.md](references/native-execution.md).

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
| `loxtep_build`   | `get_runtime_mapping` | project      | `project_id`                               | `workflow_id`, `instance_id`                                       |

## MCP mapping

| Step            | Tool             | `operation`           | Scope        | Notes                                                                                                                           |
| --------------- | ---------------- | --------------------- | ------------ | ------------------------------------------------------------------------------------------------------------------------------- |
| List            | `loxtep_observe` | `list_deployments`    | organization | Live status **requires** `instance_id`; also filter `project_id`, `workflow_id`, `status`                                       |
| Deploy project  | `loxtep_build`   | `deploy_project`      | project      | Deploys the workflows this deploy submits. A saved workflow left out keeps its bots and is not deployed. See bus bot adoption.  |
| Deploy workflow | `loxtep_build`   | `deploy_workflow`     | project      | Single workflow; pin with `expected_workspace_revision` from `get_workflow_graph`; `skip_validation` bypasses pre-deploy checks |
| Get status      | `loxtep_observe` | `get_deployment`      | organization | Returns status, timestamps, errors                                                                                              |
| Runtime mapping | `loxtep_build`   | `get_runtime_mapping` | project      | Pass the `instance_id` you deployed to. Response `instance_id` is that deployment's instance, the catalog scope, or null.       |

## Deployment status polling rules

- Only poll the `deployment_id` returned by **this turn's** `deploy_workflow` or
  `deploy_project`. Never probe guessed, historical, or listed ids. No parallel
  polling of several ids unless each came from a deploy in this turn.
  `get_deployment` resolves a `deploy_workflow` id, and a `deploy_project` id
  only when that call returned an existing `deployments` row (see the
  `deploy_project` pitfall). It does not resolve a project deploy run id.
- `deploy_workflow` responds `requested`; the row moves `pending` →
  `in_progress` → `deployed` or `failed`. The id is pollable at once.
- While `pending` / `in_progress`, back off **30s**, **60s**, **120s**, then
  repeat at **120s** until terminal.
- A row that never started within 15 minutes is stored `failed` with
  `failure_reason: never_started_pending`. An older request replaced in the same
  batch is `failed` with `superseded_in_batch`; poll the kept id. You may
  resubmit after either. That never-started check is for a `deployments` row. It
  does not apply to a project deploy run id.
- A project deploy run id (`run_id` / `deployment_id` from
  `POST /workflows/projects/{id}/deploy`) is not a `deployments` row. REST
  `GET /workflows/deployments/{deployment_id}` and CLI `loxtep deployments get`
  store it `failed` when the `project_deploy` run is still `in_progress`,
  `result.workflows_submitted` is missing, not an array, or empty, and
  `requested_at` (else `created_at`) is at least 15 minutes old. `data.status`
  is `failed` and `data.error` is the orchestration timeout message. A run that
  already lists submitted workflows stays `in_progress`. A pinned run whose
  synced commit changed before fan-out is `failed` on that same GET, with
  `data.error` set to the pin rejection. That failure does not set
  `completed_at`. MCP `get_deployment` reads the `deployments` table only and
  does not resolve that run id, so it does not apply this check. The check runs
  on that GET. Not run live. Unverified. Full text:
  [references/deployment-status-polling.md](references/deployment-status-polling.md).
- On `not_found` for a `deploy_workflow` id this turn just returned: back off
  30s, 60s, 120s, then **stop** and report it as a platform fault. Do not
  redeploy to "fix" it. `not_found` on a project deploy run id is the
  `get_deployment` limit above, not that fault. Poll that id with REST GET or
  CLI `loxtep deployments get`.
- Never deploy a workflow again while its deployment is `pending` or
  `in_progress` on that instance (`DEPLOYMENT_IN_PROGRESS`).
- Always pass full UUIDs.

Exact read paths, the never-started sweep, and the conflict guard:
[references/deployment-status-polling.md](references/deployment-status-polling.md).

## Pitfalls

- **A deploy failure the product should not have produced:** submit it with
  **`report-product-issue`** (deployment id, instance, operation, error text).
- **`list_deployments` live status needs `instance_id`.**
- **Repo-led project not synced** — commit, push, sync, then deploy.
- **Display names come from the checked-in package.** Rename by editing the
  workflow files, then lint → push/sync → `deploy_workflow` → read back. Do not
  rename with `update_workflow`, `update_data_product`, or Observe
  event-settings.
- **`deploy_project` is async.** REST `POST /workflows/projects/{id}/deploy`
  returns `run_id` and `deployment_id` (the same run id) with `status`
  `requested`, or `status` `in_progress` and `joined: true` when it joins a
  running run. A body that sets `version_id` never joins. An in-progress project
  deploy for that project and instance is HTTP 409
  `A deployment of this project is already in progress. This commit was not deployed. Retry after that deployment finishes.`
  `version_id` is a Git SHA from `list_versions` and must match the synced
  commit. The deploy still deploys the current synced workspace. It does not
  check out an older commit. MCP `deploy_project` does not accept or send
  `version_id`, so that tool still joins. There is no `deployments` row for the
  run id. Poll it with REST GET or CLI `loxtep deployments get` (the stall rule
  above). MCP `deploy_project` returns `deployment_id`, `status`, and `message`
  from that body and does not return `run_id` or `joined`. MCP `get_deployment`
  does not resolve the run id. After workflows are submitted, poll
  `list_deployments` by each `workflow_id` and the same `instance_id`.

Every other pitfall: [references/pitfalls.md](references/pitfalls.md). Managed
and self-hosted code bucket and workspace storage errors:
[references/dedicated-instance-code-bucket.md](references/dedicated-instance-code-bucket.md).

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

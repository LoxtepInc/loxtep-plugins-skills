---
name: loxtep-workspace
description:
  Workspace versions, snapshots, restore, and compare for Loxtep projects. Use
  when the user wants snapshot history, restore a version, or diff workspace
  state, reindex workspace, or project layer status / materialization plans
  (get_project_workspace_status, list_project_changes,
  plan_project_materialization). Customer MCP loxtep_workspace. For queue
  inspection use loxtep_observe (loxtep-queue-tracing). User story S7. See
  docs/skills-user-stories.md.
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/loxtep-workspace/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Workspace versions and operations (Customer MCP)

**Story S7:** **Versioning**, **snapshots**, **restore/compare**, **reindex**,
plus **project layer status** / **materialization plans** (LOX-1189). Queue
visibility and event reading moved to **`loxtep_observe`** — see
**`loxtep-queue-tracing`**.

## Studio instance selector

Studio has one instance selector. The selected instance is where you edit,
deploy and observe. Each instance holds its own copy of a project's workspace.
Workspace reads, saves, graph, reindex, Pull, and Restore send the selected
instance. Deploy and Observe use that same selected instance. With no instance
selected, deploy and Observe are refused. The banner is
`Select an instance to deploy and observe.` See **`loxtep-deployments`**, Studio
instance selector.

Pull and Restore send the selected instance's `instance_id`. With no instance
selected, Studio throws `Select an instance to deploy and observe.` and does not
POST.

## When to use

- "**Snapshot** workspace", "**restore** version", "**compare** versions",
  "**reindex**"
- "**Project status**", "**clone** project", "**unpublished** changes",
  materialize local checkout from MCP
- For **queue** depth, **read queue** events, or **replay** — use
  **`loxtep-queue-tracing`** (`loxtep_observe`)

## Prerequisites

- MCP auth (`loxtep-auth` on JWT errors).
- **Project-scoped:** `list_versions`, `create_snapshot`, `restore_version`,
  `compare_versions`, `reindex_workspace`, `get_project_workspace_status`,
  `list_project_changes`, `plan_project_materialization` — pass **`project_id`**
  per tool contract.

## Set / clear environment_key

`metadata.environment_key` is an open string segregation key (franchise,
location, `stage`, `prod`, `dev`, or any other lowercase slug), not a closed
set. Same `logical_key` + a different key are sibling products. Unset or blank
shows **env missing**. Do not invent `prod` or invent peers. Aliases only:
`staging`→`stage`, `production`→`prod`. Set or clear it with the REST PUT in
**`loxtep-instances`**. Hosted MCP `update_instance` on this tree rejects
`metadata` and `environment_key`. CLI `--environment-key` (empty clears) and SDK
`instances.update` `environment_key` are
[loxtep-sdk#127](https://github.com/LoxtepInc/loxtep-sdk/pull/127) (open;
published npm not checked — unverified). Configure Instance has a free-text
Environment key field. Blank clears (stores `""`). The dialog lowercases and
applies the two aliases before the PUT. HTTP create stores `dev` when the key is
omitted. That default is a convenience, not a closed vocabulary.

## Limitations

- Version restore is destructive relative to current state — snapshot first.
- **Hosted MCP never writes local paths.** Materialization returns a
  `materialization_plan` (`actuator: "cli"`). Run `cli_commands` (typically
  `loxtep projects clone|link`) on the agent filesystem.

## Happy-path flows

### Flow — After attach: list → status → clone/link

1. `loxtep_workspace` → `list_projects` (rows include `github_state`,
   `next_action`; `local_present` is false on hosted MCP).
2. `get_project_workspace_status` with `project_id` (optional `local_hint` /
   `fetch_export_urls`).
3. Execute `materialization_plan.cli_commands` via CLI — do **not** invent a
   local write from MCP.
4. Re-check with CLI `loxtep status` / `loxtep projects list` before deep ingest
   or deploy (`data-workflows`).

### Flow — Unpublished changes

1. Prefer CLI `loxtep projects changes` on a linked workspace.
2. Or MCP `list_project_changes` with optional `local_manifest` (without
   manifest, Local→Cloud inventory is unavailable on hosted MCP).

### Flow — Safe rollback

1. `list_versions` with `project_id`.
2. `compare_versions` (optional) between current and target — pass `version_a`
   (required, 7–40 hex Git commit SHA from `list_versions`; not a UUID, branch,
   or tag) and `version_b` (optional, 7–40 hex Git commit SHA from
   `list_versions` or the literal `"current"`; defaults to `"current"`; not a
   UUID, branch, or tag). REST
   `GET /workflows/projects/{project_id}/git/compare` (and the `/github/compare`
   alias) enforces the same `from` / `to` validation (HTTP 400 on a UUID,
   branch, or tag). The project's `scm_provider` chooses the host. A 404 on
   compare is `github_compare_ref_not_found` when the host is GitHub, and
   `origin_compare_ref_not_found` when the host is Origin. Other endpoints on
   that host keep `github_repo_not_found` or `origin_repo_not_found`. Checked
   against the compare handler and
   `platform-backend/workflows/lib/git-provider/errors.ts`. Not a live call.
3. `create_snapshot` before destructive change.
4. `restore_version` when approved. Restore uses the same `instance_id` gate as
   Pull. Callers must send the selected instance. With no instance selected,
   Studio throws `Select an instance to deploy and observe.` and does not POST
   (`postGithubPull` in `platform-frontend/src/helpers/api/projects.ts`; Restore
   calls it from `platform-frontend/src/helpers/api/versioning.ts`). With an
   instance selected, restore sends `instance_id` and `commit_sha` and writes
   that instance's workspace. Omitting `instance_id` is not a supported user
   path. Hosted MCP `restore_version` requires `version_id` (a 7–40 hex Git
   commit SHA from `list_versions`, not a UUID) and `instance_id` (UUID of the
   target instance). It forwards both to Pull (`commit_sha` + `instance_id`) and
   restores into that instance's workspace bucket. A missing, blank, or non-UUID
   `instance_id` fails validation. Pull `PostInputSchema` requires
   `instance_id`; a missing, blank, or non-UUID value on Pull is HTTP 400 from
   validation. CLI/SDK Pull require `instance_id` (loxtep-sdk#125). A failed
   workflows response from `list_versions`, `create_snapshot`,
   `restore_version`, or `compare_versions` sets `error_class` from the REST
   status. REST 404 is tools/call HTTP 404 `tool_failed` with
   `error.details.error_class` `not_found`. REST 409 is tools/call HTTP 400
   `tool_failed` with `error.details.error_class` `validation`.
   `error.details.code` stays `tool_failed`. REST `error.details.code`
   (`target_instance_missing`, `ambiguous_instance`, `instance_id_mismatch`,
   `project_metadata_unavailable`) is forwarded in `details.code` and is not
   copied onto `error.details.code`. A REST 500 sets `error_class` to
   `execution` (tools/call HTTP 500), including when the message matches the
   wording classifier. A REST 503 sets `error_class` to `unavailable`
   (tools/call HTTP 503). Any other REST status leaves `error_class` unset, and
   the message classifier applies.

### Flow — Reindex after bulk import

1. `reindex_workspace` with `project_id` and optional `instance_id`. Any live
   instance of the organization may be named. Omitting `instance_id` selects the
   one live dedicated instance with a deployment row, then stored
   `projects.instance_id`, then the oldest live dedicated instance, before emit.
   That omit does not fail with `ambiguous_instance`. On success the event
   includes that resolved dedicated `instance_id`. The indexer bot opens that
   instance's bucket only. It does not copy a project prefix from the platform
   bucket. When `.loxtep/project.json` is missing on the opened bucket, the
   index fails (`Indexing failed`) with the reader's message. A stored
   `projects.instance_id` that is no longer live fails the tool call before
   enqueue. The tools/call response is HTTP 404 `tool_failed` with
   `error.details.error_class` `not_found`. `error.details.code` stays
   `tool_failed`. The domain code is not copied. Nothing is emitted. These calls
   were not sent (unverified).

### Resource — `loxtep_workspace_context`

`resources/list` includes `loxtep://workspace_context`. Read with:

`loxtep://workspace_context?project_id=<uuid>&instance_id=<uuid>`

Both query params are required. The JSON projection lists design-time entity
ids/names (from `customer_workspace_entity_index`), org connectors, and instance
`environment_key`. Project tools still require explicit `project_id`.
`instance_id` is not required on every project `tools/call`. Most project
operations do not take it. Project operations that require `instance_id`:
`deploy_project`, `deploy_workflow`, `restore_version`,
`set_connection_instance_binding`, `transition_partitions`. Project operations
that take an optional `instance_id`: `archive_workflow`, `get_workflow_graph`,
`list_connection_instance_bindings`, `list_workflows`, `preview_transform`,
`reindex_workspace`, `reset_backfill`, `save_delivery_grant`,
`save_workflow_bundle`, `update_delivery_grant`. `list_workflows` reads the
workflow definitions in the selected instance workspace, the same definitions
`get_workflow_graph` reads. A failed read, or an `environment_key` that does not
match that instance, is an error that names the repair. Pass `instance_id` from
`get_project_workspace_status`. `reindex_workspace` rebuilds the search index
from those definitions and does not create them. `create_project` takes an
optional `instance_id`. `get_project_workspace_status` accepts an optional
`instance_id` only inside `local_hint`. A session bind (`X-Loxtep-Project-Id`
and `X-Loxtep-Instance-Id`, or `loxtep_session` `bind_workspace`) is inherited
when `project_id` or `instance_id` is omitted. An explicit argument overrides
the bind for that call. A project header without an instance header fails the
call
(`Workspace bind requires both X-Loxtep-Project-Id and X-Loxtep-Instance-Id. Refusing to guess the missing pin.`).
A lone `X-Loxtep-Instance-Id` is the platform request instance: it must be a
UUID, it is checked against the organization, and it does not set `project_id`.
A blank header fails. A non-UUID lone instance header fails
(`X-Loxtep-Instance-Id must be a UUID.`). A header that disagrees with the
stored session, or another organization's project or instance, fails the call.
Any instance in the organization that is not deleted may be bound. Each instance
holds its own copy of the project workspace. A project in another organization
is HTTP 403 `project_forbidden`
(`Project is not in the authenticated organization`). An instance in another
organization is HTTP 403 `instance_forbidden`
(`Instance is not in the authenticated organization`). A missing project is HTTP
404 `project_not_found`. A missing instance is HTTP 404 `instance_not_found`.
Reading this resource does not set the bind. Hosted MCP does not read
`.loxtep/project.json` to choose a project or instance.

## MCP mapping

| Tool               | `operation`                                                                                                            | Scope                      |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------- | -------------------------- |
| `loxtep_workspace` | `list_projects`, `get_project`, `get_project_workspace_status`, `list_project_changes`, `plan_project_materialization` | **organization** / project |
| `loxtep_workspace` | `list_versions`, `create_snapshot`, `restore_version`, `compare_versions`, `reindex_workspace`                         | **project** (`project_id`) |

## Pitfalls

- **`restore_version`** is destructive relative to current state — snapshot
  first. Callers must send `instance_id`. With no instance selected, Studio
  throws `Select an instance to deploy and observe.` and does not POST
  (`postGithubPull` in `platform-frontend/src/helpers/api/projects.ts`; Restore
  calls it from `platform-frontend/src/helpers/api/versioning.ts`). With an
  instance selected, restore sends `instance_id` and `commit_sha` and writes
  that instance's workspace. Checked against `restoreVersion-instance.test.ts`.
  Omitting `instance_id` is not a supported user path. Hosted MCP
  `restore_version` requires `version_id` (a 7–40 hex Git commit SHA from
  `list_versions`, not a UUID) and `instance_id` (UUID of the target instance).
  It forwards both to Pull (`commit_sha` + `instance_id`) and restores into that
  instance's workspace bucket. A missing, blank, or non-UUID `instance_id` fails
  validation. Pull `PostInputSchema` requires `instance_id`; a missing, blank,
  or non-UUID value on Pull is HTTP 400 from validation. CLI/SDK Pull require
  `instance_id` (loxtep-sdk#125).
- **Studio Pull** sends the selected instance. With no instance selected,
  `postGithubPull` throws `Select an instance to deploy and observe.` and does
  not POST. Callers must send `instance_id`. Studio never omits it when an
  instance is selected. Pull `PostInputSchema` requires `instance_id`; a
  missing, blank, or non-UUID value is HTTP 400 from validation. CLI
  `loxtep projects pull` and SDK `github_pull` require `instance_id`
  (loxtep-sdk#125). Hosted MCP `restore_version` requires `version_id` (a 7–40
  hex Git commit SHA from `list_versions`, not a UUID) and `instance_id` (UUID
  of the target instance), forwards both to Pull, and restores into that
  instance's workspace bucket. A missing, blank, or non-UUID `instance_id` fails
  validation.
- Do not treat hosted MCP as able to `clone` onto disk — use the plan + CLI.
- When `get_project_workspace_status` says cloud metadata is absent,
  `next_action` is `link` and `materialization_plan.mode` is `link_existing`.
  Run `loxtep projects link <project_id>`, or `loxtep init` and `loxtep attach`
  in the directory. Do not run `loxtep projects clone`. Do not deploy the
  project. Do not bind a GitHub repository so that clone can succeed. A
  successful metadata read keeps `next_action` `clone`.
- `loxtep projects clone` of an unbound project fails (exit 1) when the opened
  workspace has no `.loxtep/project.json`. The export API returns 409
  `project_metadata_unavailable` and the message names the missing S3 key.
  Retrying will not help. Report the key rather than fabricating a
  `project.json` locally. Clone and export omit `instance_id`. On a project
  route that omit selects the one live dedicated instance with a deployment row,
  then stored `projects.instance_id`, then the oldest live dedicated instance.
  When that opened bucket lacks the file, this 409 still applies while another
  bucket has the file. That omit does not return HTTP 409 `ambiguous_instance`
  before the missing-file check.
- `create_project` forwards optional `scm_provider` (`github` or `origin`; omit
  stores `github`). `origin` with `github_action` `create_new` or
  `import_existing` is HTTP 400 `scm_action_unsupported` before the GitHub OAuth
  check. Bind an existing Origin repository with `github_repo_url`
  (`https://origin.cursor.com/<namespace>/<repo>`, optional `.git`, and the
  legacy `/git/` path). `update_project` accepts `scm_provider` and
  `auto_deploy_enabled` on its schema (`McpUpdateProjectInputSchema` spreads
  `PutInputSchema`) and does not copy either onto the PUT. It does copy
  `github_repo_url`. That call does not change the stored host or
  `projects.auto_deploy_enabled`. `auto_deploy_enabled` is an optional boolean
  on `PUT /workflows/projects/{project_id}` and a boolean on project list,
  detail, create, and update responses. Checked against
  `platform-backend/ai/lib/tools/projects.ts`,
  `platform-backend/_core/src/validation/workflows-projects-put.ts`, and the
  project POST handler. Not a live call.
- A project in an organization with two or more live dedicated instances needs
  `instance_id` on `create_project`. Omitting it is HTTP 409
  `ambiguous_instance` and does not insert. A later workspace open that omits
  `instance_id` selects the one live dedicated instance with a deployment row,
  then stored `projects.instance_id`, then the oldest live dedicated instance.
  Studio workspace calls (entities GET, workspace PUT, single-entity
  GET/PUT/DELETE, workflow graph GET/PUT, reindex POST) accept optional
  `instance_id` (query; reindex also JSON body) and Studio sends the selected
  instance. Any live instance of the organization may be named; it opens that
  instance's copy. Current selection does not return HTTP 409
  `instance_id_mismatch` for a different live instance. The domain code stays
  mapped if a bucket error carries it. Reindex POST runs that selection before
  enqueue and does not open S3.
- In Studio, workspace storage is the selected instance's bucket. Open never
  copies from the platform bucket onto a dedicated `code_bucket`. When
  `.loxtep/project.json` is missing on the opened instance bucket, readers
  return HTTP 409 `project_metadata_unavailable`, including when the platform
  bucket still has the file. Materialize with pull from git / Studio on that
  instance. Pull and restore must send that instance's `instance_id`. Studio
  Pull never omits it when an instance is selected. Pull `PostInputSchema`
  requires `instance_id`; a missing, blank, or non-UUID value is HTTP 400 from
  validation. CLI/SDK Pull require `instance_id` (loxtep-sdk#125). MCP
  `restore_version` requires `version_id` (a 7–40 hex Git commit SHA from
  `list_versions`, not a UUID) and `instance_id` (UUID of the target instance),
  forwards both to Pull, and restores into that instance's workspace bucket. A
  missing, blank, or non-UUID `instance_id` fails validation. The entities GET
  message is `Project metadata is unavailable at <key>`.
- Reindex POST runs the workspace instance selection before enqueue and does not
  open S3. Any live instance of the organization may be named. Current selection
  does not return HTTP 409 `instance_id_mismatch` for a different live instance.
  An explicit `instance_id` that is not a live instance of the organization is
  HTTP 404 `target_instance_missing`
  (`Instance <id> is not a live instance for this organization. Refusing to fall back to the platform bucket.`)
  and nothing is enqueued. An omitted `instance_id` on a project route selects
  the one live dedicated instance with a deployment row, then stored
  `projects.instance_id`, then the oldest live dedicated instance. That omit
  does not return HTTP 409 `ambiguous_instance`. `error.details` has `code`,
  `name` `InstanceWorkspaceBucketError`, and `project_id` when a bucket error is
  returned. Success returns `{ project_id, enqueued, correlation_id }`. The
  event includes the resolved dedicated `instance_id` even when the caller
  omitted it. When `instance_id` is present on the event, the indexer bot opens
  that instance's bucket only. A missing `.loxtep/project.json` there is
  `RuntimeError` `Indexing failed`, with the reader's message on the error
  payload. The bot does not copy from the platform bucket.
- Hosted MCP `reindex_workspace` accepts optional `instance_id`. Omitting it
  uses the same resolve and does not fail the tool call before enqueue with
  `ambiguous_instance`. A stored `projects.instance_id` that is no longer live
  fails before enqueue. The tools/call response is HTTP 404 `tool_failed` with
  `error.details.error_class` `not_found`. `error.details.code` stays
  `tool_failed`; the domain code is not copied. On success the event includes
  the resolved dedicated `instance_id`. CLI `loxtep push` (saves the workflow
  bundle, then `projects.reindex`) and SDK `projects.reindex` POST reindex with
  `{}` (no `instance_id`; SDK source read, call not sent). That POST uses the
  same omit selection and does not receive HTTP 409 `ambiguous_instance`. The
  caller does not invent an id; the server selects the oldest live dedicated
  instance when no deployment row and no stored id name one. These calls were
  not sent (unverified). `POST /workflows/deployments` passes the resolved
  target instance id into the same open, including when the body omitted
  `instance_id` and the organization has one dedicated instance. That open reads
  that instance bucket only. Deploy omit with several live targets is still HTTP
  409 `ambiguous_instance` and does not use this workspace selection. See
  **`loxtep-deployments`**.

## `eid` for `read_queue_events` (hard rules)

Legacy routing may still attribute `read_queue_events` to this skill. When you
call it (or when another skill routes through workspace), these rules are
mandatory — not tips:

- **Refuse invented eids.** Do not fabricate a cursor. Do not invent a
  millisecond. Do not pad with zeros.
- **Refuse zero-ms terminals** such as
  `z/2026/11/17/00/55/0000000000000-0000000`.
- **Refuse path-only prefixes** such as `z/2026/11/17/03/20/` (missing
  millisecond / ordinal).
- **Path UTC minute must match the millisecond.** A path and a terminal from
  different instants fail with `eid … path and timestamp disagree`. Do not retry
  a rewritten guess.
- **Prefer `next_cursor` unchanged** as the next `eid`. Do not rebuild or
  truncate it.
- Full paging contract, errors, and examples: **`loxtep-queue-tracing`**.

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/loxtep-workspace.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/loxtep-workspace.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Scoped to ONLY the identifiers listed; least-privilege per operation. Fail-closed.
name: loxtep-workspace
description: Workspace versioning plus queue inspection and event reading (replay is not performed over MCP).
scope:
  data_products: []
  connectors: []
  workflows: []
  domains: []
  queues: []
  instances: []
permissions:
  data_products: [read]
  queues: [read]
  instances: [read]
```

<!-- END loxtep skill-scope (skill-package-v1) -->

## Implementation notes

Queue operations (`get_queue_info`, `read_queue_events`, `replay_events`,
`trigger_bot`) now live on **`loxtep_observe`**. Legacy routing from
`loxtep_workspace` still works server-side. See **`loxtep-queue-tracing`**.

Materialization plan shape:
`platform-backend/ai/lib/tools/docs/project-materialization-plan.md`.

## Skill attribution (required)

MCP tool calls need a resolvable skill name. Prefer
`_metadata: { "skill_name": "loxtep-workspace" }`; otherwise the server infers
from the operation map or `X-Skill-Name`. Unresolvable calls are denied
(`MISSING_SKILL_ATTRIBUTION`). The skill name also drives scope checks.

## Auth

`loxtep-auth` / login.

## References

- [User story catalog](../../../docs/skills-user-stories.md)
- [Materialization plan](../../../platform-backend/ai/lib/tools/docs/project-materialization-plan.md)

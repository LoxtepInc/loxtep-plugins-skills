<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Project bootstrap and placement detail

Load this when you create a project or domain, hit `ambiguous_instance` / `target_instance_missing` on `create_project`, or apply a starter template.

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

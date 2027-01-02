<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Bots already on the instance (adoption and unmanaged bots)

Load this when a deploy reports `unmanaged_bots`, fails while scanning the
instance bot list, or archives/adopts bots you did not expect.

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

A project deploy archives a bot of that project only when its workflow was not
submitted, is not in the project's saved workflow catalog (deleted workflows do
not count), was not adopted, and is not in the project workspace. The workflows
this deploy submits are the project's entity index or, when that index is empty,
the non-deleted design-time workflows catalog. Saved workflows left out of the
deploy keep their bots, running or intentionally paused, and this deploy does
not deploy them. A bot that is already paused and archived is left alone. The
archive sets the bot paused and archived. Bots of other projects, and bots with
no project or workflow id, are left unchanged.
When you run `deploy_project`, it selects workflows from the project's entity index. If that index is empty, it selects all saved workflows that are not deleted. It then skips:

- A saved workflow with status `inactive` that the adoption scan did not find in
  the project workspace.
- An entity-index workflow that is neither saved (non-deleted) nor found by that
  scan.

Skipped workflows get no workflow deploy. The deploy still submits active
workflows that the scan did not find.

A project deploy preserves a bot if its workflow was submitted, is saved (not
deleted), was adopted, or is in the project workspace. This includes all saved
workflows the deploy leaves out, including skipped inactive workflows: their
bots stay running or paused as before. It pauses and archives any other bot of
that project, unless the bot is already paused and archived. Bots of other
projects, and bots with no project or workflow id, are left unchanged.
Unverified.

If no workflow remains to deploy, including when every workflow was skipped or
the project has none, the project deploy still records adopted workflows and
archives nothing. The run finishes with reason `no_workflows`. `get_deployment`
on that project run reports status `failed` and `error` `no_workflows`. Adopted
rows can still appear in `list_deployments` with status `deployed`. Unverified.

If the bot list cannot be read, a bot's settings are malformed, or the workspace
read fails, the deploy fails and nothing is archived. On a project deploy run,
poll that run id with REST `GET /workflows/deployments/{deployment_id}` or CLI
`loxtep deployments get`. That read reports status `failed` and the message in
`error`. MCP `get_deployment` reads only `deployments` rows and does not resolve
a project run id. Fix the cause named in the message, then deploy again.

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

When the previous deployment of a workflow has `adopted_from_bus: true`,
`deploy_workflow` reads `GET /api/cron` before it registers bots. A failed read
throws `CronInventoryUnavailableError` before any version row, deployment row,
bot registration, or archive write in `deployWorkflow`. The message is
`GET /api/cron failed: <detail>`, or `GET /api/cron failed` when the scan has no
detail. That function does not write a version or deployment row. The later
archive step uses the bot ids from this read and does not scan again.

On a project deploy, the workflow is stored with status `unchanged`, and the
run stores that message once as `result.cron_inventory_error`. Text that
contains `Observe proxy request failed` is kept over the generic scan text. The
run closes `failed`. Poll the run id with REST
`GET /workflows/deployments/{deployment_id}` or CLI
`loxtep deployments get <run_id>`. `status` is `failed` and `error` is that one
`GET /api/cron` message. Those workflows are omitted from `workflows_failed` and
are not counted in `workflows_deployed`. A real per-workflow failure is still
listed in `workflows_failed`. The project fan-out event has no `deployment_id`,
so this path does not write a `deployments` row.

A standalone `deploy_workflow` (MCP, or REST `POST /workflows/deployments`) has
already returned `deployment_id` with status `requested`. The bot then throws
the same error. When the event has `deployment_id` and that row is still
`pending` or `in_progress`, the bot stores the row `failed` and sets
`deployment.errors` to that message, then rethrows. It does not write
`cron_inventory_error`. MCP `get_deployment` on that id returns `status`
`failed` and `error` set to the message.

Not run live. Unverified.

Fix the bot-list read, then deploy again.

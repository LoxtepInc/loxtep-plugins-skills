---
name: onboard-customer
description:
  Use when onboarding a customer or project from an empty org to a Ready data
  product, or when the user asks "what's next?" on a project. Read
  get_journey_state, do the one step it names, read state again. Hands judgment
  work to the step's skill; never routes around the platform.
license: MIT
metadata:
  platform: loxtep
  category: orchestration
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/onboard-customer/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Onboard a customer

The platform knows where a project is in its journey and which step comes next.
This skill reads that state, does the one step it names, and reads it again. You
make the judgment calls (which entities, what a field means, which rules). The
platform enforces the order and checks each step.

## The loop

Repeat until `waiting_on` is `human` or `none`:

1. **Read state.** `loxtep_session` → `get_journey_state` with `project_id` (and
   `data_product_id` when the user named one product).
2. **Check `waiting_on`.**
   - `human` — tell the user exactly what to decide (see **Waiting on a
     person**) and **stop**.
   - `runtime` — the platform is working (deploy, instance provisioning, graph
     sync, a queued promotion). Do the read-only poll `next_operation` names,
     wait, then read state again. Do not repeat the step.
   - `none` — the journey is done for this scope. Report the stage and stop.
   - `agent` — continue.
3. **Load only the named skill.** `next_operation.skill` names the skill for
   this step. Load it for this step only; do not read other skills ahead.
4. **Do the judgment work** the step needs (below), then call
   `next_operation.tool` with `operation` and the server's `arguments`. Fill in
   only the values the server could not know. Attribute the call to the step's
   skill: `_metadata: { skill_name: "<next_operation.skill>" }`. When `tool` is
   `"cli"`, the step is not an MCP call: it is a `git` or `loxtep` CLI command
   you run in the local checkout (`operation` is the command, for example
   `git push` or `projects pull`, and `reason` spells out the full command
   line). Hosted MCP never runs git or the CLI for you.
5. **Read state again.** Never assume the step worked. The next
   `get_journey_state` shows the stage's `done_check` result.

One step per loop. Project-level `next_operation` points at the earliest-stage
product; work on it first, or pass `data_product_id` to follow one product.

```json
{
  "operation": "get_journey_state",
  "project_id": "<project_id>",
  "_metadata": { "skill_name": "onboard-customer" }
}
```

## Reading the state

| Field            | Use it for                                                                                                                   |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `stage`          | Where the project is: `project`, `connect`, `ingest`, `define`, `quality`, `ready`, `use`                                    |
| `stages[]`       | Each stage's `status` (`done`, `in_progress`, `blocked`, `not_started`) and `done_check` (`operation`, `passed`, `evidence`) |
| `products[]`     | Each product's own `stage` and `next_operation`                                                                              |
| `workspace_mode` | `repo` (GitHub-linked) or `hosted`                                                                                           |
| `waiting_on`     | Who acts next: `agent`, `human`, `runtime`, `none`                                                                           |
| `next_operation` | `tool`, `operation`, `arguments`, `reason`, `skill`                                                                          |
| `blockers[]`     | `code` + `message` for anything stopping the next step                                                                       |

Quote `next_operation.reason` when you tell the user what you are doing.

## Stages

What `get_journey_state` checks for each stage:

| Stage     | Done when                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | Skill for the judgment work                                         |
| --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| `project` | The project is readable. A repo-led project with no data product yet has run its first sync from git                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | `data-workflows` (project placement, First sync)                    |
| `connect` | A connector's last `test_connector` passed (or the project already has data products)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | `connect-external-system`                                           |
| `ingest`  | The project has a data product and its producing workflow's deployment is `deployed`. `deploy_project` carries `instance_id`; with no instance the state names `create_instance` and waits on a person (paid plans cost money)                                                                                                                                                                                                                                                                                                                                                                                                                                | `data-workflows`, `loxtep-deployments`, `loxtep-instances`          |
| `define`  | The shape is applied, then the semantic bindings are applied. Each is a proposal a person accepts in the Inbox; accepting applies it                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | `define-data-product-shape`                                         |
| `quality` | The product has quality rules, the evaluator is deployed, and `get_promotion_readiness` reports the quality prerequisite satisfied. Measurement arrives after the deployed workflow processes data (one score per rule per batch). A measured score that fails blocks; unmeasured rules follow readiness and block only when the org policy says so (then a person decides). A missing evaluator is another deploy of the producing workflow: synthesis adds the evaluator in that deployment. Write `quality-rules/{id}.json` only to choose the node, or when deploy warns that it could not add one. A synthesized evaluator exists only in the deployment | `org-semantics-quality`, `data-workflows` (Quality evaluation node) |
| `ready`   | Every required `get_promotion_readiness` gate passes and the product is promoted to Ready                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | `promote-data-product`                                              |
| `use`     | The product is Ready; find and query it (`search_catalog`)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    | `discover-govern-lineage`                                           |

The stage order is fixed (no `define` before the producing workflow is deployed,
no promotion while a measured quality score fails); `next_operation` keeps it.

## Judgment work by stage

Load the named skill for detail. In short:

- **project** — reuse a project when ownership and deploy lifecycle are shared.
  Ask before creating a new domain.
- **connect** — public or private source, auth method, which credentials. Ask
  the user for anything you would otherwise invent. Testing is not ingesting.
- **ingest** — which entities to ingest, schedule, sync mode. Ask before
  `capture_samples` and before the first deploy.
- **define** — derive fields, types, keys and descriptions from the evidence
  `get_definition_evidence` returns, then `submit_shape_proposal`; after the
  shape is applied, `submit_semantic_bindings_proposal`. This is the only path
  for a product's shape and field meaning. Org-level schema and vocabulary tools
  are not a way to define a product. You never approve or apply: a rejected or
  expired proposal comes back to you as `revise_shape_proposal`.
- **quality** — choose rules that match the product's meaning. Deploy the
  producing workflow again so the deployment carries the evaluator. Write
  `quality-rules/{id}.json` only to choose the node, or when deploy warns that
  it could not add one. A synthesized evaluator exists only in the deployment.
- **ready** — clear the `required` gates. Field descriptions and PII
  classification are shape proposals. With no completeness score yet, read
  readiness again (it scores on demand); bindings proposals are for a score
  below the threshold. Promote once: it only queues, and the state waits on
  `runtime` (`PROMOTION_QUEUED`) while you poll `get_data_product`. Some gates
  only a person clears (consumption methods, overrides, graph indexing, sunset
  replacements, a `PROMOTION_REJECTED` alert); the state waits on `human`.
- **use** — find the product in the catalog; for delivery or access, pick the
  channel with the user (`data-workflows` Flow D, `governance-policies`).

## Repo-led projects

When `workspace_mode` is `repo`, the linked GitHub repo is the source of truth.
Every workflow change goes: write files → `loxtep lint` → commit → push → sync →
`deploy_project` (as `next_operation` names it). `save_workflow_bundle` is a
validator only (`dry_run: true`). Never call a persisting save. If
`get_journey_state` says the first sync has not run, follow its
`next_operation`: with no webhook the sync is
`loxtep projects pull --project-id <project_id> --instance-id <instance_id>`
after the push; with a webhook the push itself syncs. `loxtep push` is not the
sync for a repo-led project. **`data-workflows`**, First sync, covers
`loxtep whoami`, `loxtep init` / `attach`, and a CLI signed into another
organization.

Ask before you commit or push on the user's behalf.

## Guard refusals

Some calls are refused with a `code`, a `message`, and a `next_operation`:

| Code                      | Meaning                                              | Do this                                               |
| ------------------------- | ---------------------------------------------------- | ----------------------------------------------------- |
| `REPO_LED_PROJECT`        | Persisting save on a GitHub-linked project           | commit → push → sync, as `next_operation` says        |
| `STANDALONE_DATA_PRODUCT` | `create_data_product` outside a workflow             | `save_workflow_bundle` with `data-products/{id}.json` |
| `NEW_FLOW_PATCH`          | `patch_workflow_graph` on a flow with no saved nodes | `get_entity_schemas` → `save_workflow_bundle`         |

`SCHEMA_AS_SHAPE` is advice, not a refusal: the call went through, and the
`advisory.next_operation` points at `start_definition_procedure_run` /
`submit_shape_proposal`. Use that path for the product's shape.

Follow the returned `next_operation`. Never work around a guard: do not retry
with override flags, do not switch to another tool that does the same write, and
do not edit files the platform owns. If the user insists on an override, say
what it will break and let them decide.

## Waiting on a person

When `waiting_on` is `human`, say in one short message:

- what needs deciding, in plain words (from `next_operation.reason`);
- who usually decides it (domain owner, org admin);
- where to decide it: the Inbox. For a definition proposal,
  `get_definition_proposal` returns `lifecycle.approval.approval_request_id`;
  the request opens at Inbox › Requests
  (`/inbox/requests/<approval_request_id>`). `list_pending` lists open approval
  requests;
- what happens after they decide.

Then stop. Do not approve, apply, publish or resolve on the person's behalf;
agents propose, people publish. When they say it is done, read state again.

## Blockers

Read `blockers[]` before acting. A blocker with a `code` you recognize (for
example missing credentials or an instance that is not `active`) names the fix.
Tell the user what is blocked and what would clear it. Do not guess a fix that
changes infrastructure; route that to **`loxtep-instances`**. Some codes mean
the platform failed, not you: `LINEAGE_EDGE_WRITE_FAILED`,
`QUALITY_EVALUATOR_NOT_SEEN`, `PROMOTION_STALLED`. Do not redeploy or promote
again; report it (**`report-product-issue`**) and tell the user.

## If `get_journey_state` is unavailable

On an older server (unknown operation), read the same facts in order and stop at
the first stage not done: `get_project` → `list_connectors` / `test_connector` →
`list_deployments` → `get_definition_status` → `get_quality_score` →
`get_promotion_readiness`. Use the stage table to pick the skill.

## Do not

- Run several stages from memory without reading state between them.
- Load every skill up front. Load the one `next_operation.skill` names.
- Call `create_data_product`, piecemeal `patch_workflow_graph` for a new flow,
  or a persisting save on a repo-led project.
- Approve, publish or deploy meaning on a person's behalf.
- Report a stage as done without a passing `done_check`.

## Related

- **`loxtep-journey-orchestrator`** — routes here; keeps the shared-meaning
  journey (no product) and engineering handoffs.
- **`loxtep-mcp-session`** — orient first (`get_current_user`) when you do not
  yet have a `project_id`.
- **`report-product-issue`** — the state or a guard is wrong.
- **`loxtep-auth`** — reconnect the Loxtep MCP server to re-trigger OAuth.

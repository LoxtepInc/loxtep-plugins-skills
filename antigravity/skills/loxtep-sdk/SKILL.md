---
name: loxtep-sdk
description:
  Bootstrap @loxtep/sdk in Node (auth, env, REST vs Loxtep streams), map MCP
  tools to SDK methods, including client.connect.connectors, and avoid mixing
  JWT with IAM. Use when adding Loxtep SDK usage, queue readers/writers,
  application SQL grants (query.grants, query.run, query.sql, client.table), or
  pairing MCP with runtime code. To report a product bug or improvement from
  this install, use report-product-issue.
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/loxtep-sdk/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Loxtep Node SDK (Agent-Scope Skill)

## Methodology (CLI vs MCP)

| Surface              | Happy path                                                                                                   |
| -------------------- | ------------------------------------------------------------------------------------------------------------ |
| **CLI / code-first** | `loxtep ingest create` → `transform create` → `delivery create` → `lint` → `push` → scoped `deploy_workflow` |
| **MCP (primitives)** | `get_entity_schemas` → `save_workflow_bundle` → `deploy_workflow`                                            |

GitHub-backed display names live in the checked-in package. Bot and product
names are `name`. Output and error queue labels are `output_queue_display_name`
and `error_queue_display_name` on the owning node. Change them with edit →
`loxtep lint --workflow <id>` → `loxtep push --workflow-id <id>` →
`deploy_workflow` for that workflow → read back the files and
`get_runtime_mapping`. `loxtep deploy` submits the project's candidate
workflows, including an active workflow the workspace scan did not name. An
inactive catalog workflow that scan did not find is left out. Do not rename
through `update_workflow`, `update_data_product`, or Observe event-settings. If
the platform build does not accept or apply a declared queue label, stop and
submit that with **`report-product-issue`**. See **`data-workflows`**.

**Trigger** = connector at the ingest head; **Target** = connector at the
delivery tail — both are `connections/{id}.json` with `connector_id`. Delivery
workflows use `workflow_type: "delivery"` (never `consumption`). Author Target
connections via `save_workflow_bundle`, then `deploy_workflow`. List with
`list_workflows`.

## Connectors (org credentials — not ingest)

SDK namespace: `client.connect.connectors` (Node and Python). REST base
`/connectors/connectors`. Methods that exist: `list`, `get`, `create`, `update`,
`delete`, `test`, `capture_samples`, `get_oauth_url`. There is no
`list_connector_types` on the SDK — use MCP `loxtep_connect` /
`list_connector_types`.

```ts
const created = await client.connect.connectors.create({
  connector_type: '<slug>',
  metadata: { name: '<display name>' },
});
const probe = await client.connect.connectors.test(created.connector_id);
```

`test(connector_id)` POSTs an empty body. It does **not** accept `instance_id`.
For a customer-VPC probe when the org has multiple instances, use MCP
`test_connector` with `instance_id` or REST
`POST /connectors/connectors/{id}/test`. CLI:
`loxtep connectors list|test|capture-samples` only — there is no
`loxtep connectors create` / `get`. Full connect/test procedure:
**`connect-external-system`**. `test` does not start ingestion;
`capture_samples` retrieves source rows and needs user authorization.

MongoDB source backfill restart is a workflow connection, not an org connector.
Pause the runner bot first. Hosted MCP has no pause operation for that runner.
In the Loxtep app, open Observe → Catalog, select the bot, then Actions → Pause
Bots. Then MCP `loxtep_build` operation `reset_backfill` (`workflows:update`) or
`POST /workflows/projects/{project_id}/connections/{connection_id}/reset-backfill`,
CLI
`loxtep triggers reset-backfill <connection_id> [--rebaseline-config-hash] [--project-id] [--instance-id]`,
or SDK `client.build.triggers.reset_backfill` (`@loxtep/sdk` 0.9.33, Python
`loxtep` 0.8.1). That clears only
`native-source-checkpoint:backfill:<connection_id>`. CDC and lookup checkpoints
stay. See **`connect-external-system`**.

## Report a product issue

When this install does the wrong thing, or a command or SDK method should work
differently, follow **`report-product-issue`**.

From a CLI that includes the command: `loxtep report --file <path>` (`--file -`
reads stdin). From code: `client.session.submit_agent_report`. The result is a
submission id. The field list, and what to do when this CLI does not include
`report` yet, are in **`report-product-issue`**.

## CLI workspace commands (plural + status)

- Prefer **`loxtep projects list`** / **`loxtep projects get <id>`** (plural).
  Do not teach the obsolete singular `loxtep project list`.
- **`loxtep status`** is cwd-first project workspace status
  (local/cloud/deployed). It is **not** `loxtep observe status` (runtime
  bots/queues).
- **After attach / before deep ingest or deploy:** run
  **`loxtep projects list`**
  - **`loxtep status`** (or MCP `list_projects` +
    `get_project_workspace_status`), then **`loxtep projects clone|link`** using
    any `materialization_plan.cli_commands`. Hosted MCP never writes local
    paths.

## Recommended: Data-product-centric writer & reader

**Use top-level `client.get_writer(id_or_name)` and
`client.get_reader(id_or_name)` as the primary pattern.** These methods resolve
all plumbing (queue names, bot IDs, stream bus config) automatically from the
data product name or UUID — no manual runtime-mapping lookups needed.

### Delivery (outbound) — prefer Target connections

Do **not** teach `client.targets.create` as the happy path for pushing data out.
Author a delivery workflow via **`data-workflows`** Flow D:
`data-product-trigger` head + **Target** tail (`save_workflow_bundle` with
`workflow_type: "delivery"` + `save_delivery_grant` + `deploy_workflow`), or CLI
`loxtep delivery create` → `lint` → `push` → `deploy`. List delivery workflows
with MCP `list_workflows`. Write policy (`table`, `write_mode`, upsert
`primary_key`, batch sizes) lives on connection **`delivery_config`**, not
`configuration`.

```bash
loxtep delivery create …   # local package: Target at delivery tail
loxtep lint
loxtep push
loxtep deploy
```

### Copy-paste: write events to a data product

```ts
import { LoxtepClient } from '@loxtep/sdk';

const client = new LoxtepClient({
  api_url: process.env.LOXTEP_API_URL!,
  auth: { type: 'jwt', token: process.env.LOXTEP_AUTH_TOKEN! },
});

// Resolve by name — SDK handles queue, bot_id, and stream bus config
const writer = await client.get_writer('my-data-product');

writer.write({ id: '123', name: 'Example', timestamp: Date.now() });
writer.write({ id: '456', name: 'Another', timestamp: Date.now() });

await writer.close();
```

### Copy-paste: read events from a data product

```ts
import { LoxtepClient } from '@loxtep/sdk';

const client = new LoxtepClient({
  api_url: process.env.LOXTEP_API_URL!,
  auth: { type: 'jwt', token: process.env.LOXTEP_AUTH_TOKEN! },
});

const reader = await client.get_reader('my-data-product');

for await (const event of reader) {
  console.log(event.payload);
}
```

### Options

```ts
// Writer options
const writer = await client.get_writer('my-data-product', {
  bot_id: 'custom-bot-id', // override resolved bot (advanced)
  transport_mode: 'default', // durable/recommended; fast may cost more; volume has lag
  batch_size: 100, // events per batch (default: 100)
  max_retries: 3, // retry attempts (default: 3)
});

// Reader options
const reader = await client.get_reader('my-data-product', {
  bot_id: 'my-reader-bot', // custom reader identity for checkpointing
  from: 'z/2024/01/01', // start position
  batch_size: 100, // events per batch (default: 100)
});
```

Writer `transport_mode` is available in the Node and Python SDKs:

| Mode      | Use when                                      | Tradeoff                                    |
| --------- | --------------------------------------------- | ------------------------------------------- |
| `default` | General ingestion and durable pipeline writes | Durable and balanced; recommended           |
| `fast`    | Lowest end-to-end publish latency             | Direct publishing may cost more             |
| `volume`  | Sustained high-throughput ingestion           | Batches for throughput and has delivery lag |

The same setting is available in authored workflow entity JSON at
`runtime_settings.event_writer.transport_mode` and from the CLI with
`--transport-mode default|fast|volume`. Omitting it selects `default`. On a
transformation, that object also accepts `chunk_bytes`, `flush_ms`, and
`sections_per_file` (each an integer, minimum 1). Unset `flush_ms` flushes once
at the end of each run. Unset `chunk_bytes` and `sections_per_file` use the
platform default.

### Cache invalidation

The SDK caches resolved data product config in memory. To force re-resolution:

```ts
client.build.data_products.invalidate_cache('my-data-product'); // specific
client.build.data_products.invalidate_cache(); // all
```

### Lower-level escape hatch: `client.build.workflows.get_writer`

For cases where you need explicit control over bot_id and queue name (e.g.,
writing to a queue that isn't a data product, or using a non-standard bot
identity), use the lower-level `client.build.workflows.get_writer()`:

```ts
const writer = await client.build.workflows.get_writer('<workflow-id>', {
  bot_id: 'custom-bot-id',
  queue: 'explicit-queue-name',
});
writer.write({ ... });
await writer.close();
```

> **Prefer `client.get_writer`** unless you have a specific reason to manage
> queue/bot resolution yourself.

## CRITICAL — Deployment prerequisite

**Studio-owned bots and queues** do not exist until a workflow is deployed to an
instance. Design-time configuration (creating workflows, connections, data
products via MCP or UI) only defines the graph — it does not provision that
runtime. For the **Studio path**, you **must** deploy the project before the SDK
can write or read events through those containers.

**Deployment creates (Studio path):**

- The microservice identifier (namespace for all bots/queues)
- Bot registrations on the stream bus
- Queue registrations on the stream bus
- The `runtime_mapping` that maps entities → containers → bot_ids/queue_ids

**If you skip deployment on the Studio path**, SDK calls to
`client.get_writer()` or `client.build.workflows.get_writer()` will fail with
"data product not deployed" or "queue not found" errors.

**How to deploy (Studio path):** Use **`loxtep_build`** MCP facade:

1. `deploy_project` — triggers async deployment (requires `project_id` +
   `instance_id`)
2. `list_deployments` — poll until each workflow's status is `deployed` or
   `failed`. For **live status**, pass `instance_id` (the same instance
   `deploy_project` targeted) and usually `workflow_id` / `project_id`. Omitting
   `instance_id` returns rows across all instances; never treat the newest
   `status=deployed` row as live. `get_deployment` is for a `deployments` row id
   from `deploy_workflow`, not a substitute for that instance filter. Those MCP
   reads apply the 15-minute never-started check. A stale `pending` or
   `in_progress` row is stored and returned as `failed` with `failure_reason`
   `never_started_pending`. `list_deployments` checks every `pending` or
   `in_progress` row in scope (the caller's organization, plus any `project_id`,
   `workflow_id`, `instance_id`, and `orphaned`), persists the flips, then
   applies `status` and pagination. A `status=pending` list does not include
   rows this read stored as `failed`. A LeoCron bot
   (`sweep-never-started-deployments`, every 5 minutes) also marks those stale
   rows without a poll. Poll paths still apply the same check on read. See
   **`loxtep-deployments`**, Deployment status polling rules.
3. After deployment, `client.get_writer('name')` resolves automatically

See the **`data-workflows`** Agent-Scope Skill (Flow F — Deploy before SDK
ingestion) for the full sequence.

**BYOL exception:** customer-registered custom bots create their own queues on
register. Bind `{bot_id}-out` via runtime queue reconciliation (or workflow
deploy), then use `get_writer` / `get_reader` with that product. Queue handle:
primary mirror `deployment_bindings.queue_name` (or per-instance
`data_product_runtime_bindings` with an explicit `instance_id` when
multi-instance). Do not require a Studio workflow deploy solely to create those
queue names.

## Runtime naming convention (how queues and bots are named)

After deployment, all runtime resources follow a hierarchical naming scheme:

### 1. Microservice identifier (workflow namespace)

```
{instance_id_8}-{project_id_8}-{workflow_id_8}
```

UUIDs are stripped of hyphens and truncated to the first 8 characters. Example:
`a1b2c3d4-e5f6g7h8-i9j0k1l2`

### 2. Container ID (entity-level identifier)

```
{entity_prefix}-{first_8_chars_of_entity_uuid}
```

| Entity type    | Prefix |
| -------------- | ------ |
| connection     | `conn` |
| transformation | `xfm`  |
| validation     | `val`  |
| approval       | `apv`  |
| data_product   | `dp`   |
| export         | `exp`  |
| workflow       | `pipe` |

Example: `xfm-a1b2c3d4`, `conn-e5f6g7h8`

### 3. Bot names

```
{microservice_id}-bot-{container_id}-{role}
```

Example: `a1b2c3d4-e5f6g7h8-i9j0k1l2-bot-conn-e5f6g7h8-handler`

### 4. Queue names

```
{microservice_id}-queue-{container_id}-{direction}
```

Where `direction` is `in`, `out`, or `err`. An approval node uses `in`,
`approved`, and `rejected`.

Example: `a1b2c3d4-e5f6g7h8-i9j0k1l2-queue-conn-e5f6g7h8-in`

### 5. Resolving names at runtime (don't hardcode)

**Never hardcode queue or bot names.** Use the runtime-mapping API:

```
GET /workflows/{workflow_id}/runtime-mapping?project_id={project_id}
```

Response:

```json
{
  "data": {
    "workflow_id": "...",
    "deployment_id": "...",
    "mapping_source": "deployment",
    "runtime_mapping": {
      "microservice_id": "a1b2c3d4-e5f6g7h8-i9j0k1l2",
      "containers": [
        {
          "container_id": "conn-e5f6g7h8",
          "entity_id": "full-uuid-of-connection",
          "entity_type": "connections",
          "bot_ids": ["a1b2c3d4-e5f6g7h8-i9j0k1l2-bot-conn-e5f6g7h8-handler"],
          "queue_ids": [
            "a1b2c3d4-e5f6g7h8-i9j0k1l2-queue-conn-e5f6g7h8-in",
            "a1b2c3d4-e5f6g7h8-i9j0k1l2-queue-conn-e5f6g7h8-out",
            "a1b2c3d4-e5f6g7h8-i9j0k1l2-queue-conn-e5f6g7h8-err"
          ]
        }
      ],
      "all_bot_ids": ["..."],
      "all_queue_ids": ["..."]
    }
  }
}
```

Use `entity_id` to find the container for your connection/transform/data
product, then read its `queue_ids[0]` (input queue) for writing events.

### 6. SDK event writing (via stream bus)

The SDK writes events through the **stream bus** — not via HTTP.

**Recommended:** Use `client.get_writer('name')` — it resolves the runtime
mapping, bot_id, queue, and stream bus config automatically. See the top of this
document.

**Lower-level path (explicit control):**

1. Resolve the runtime mapping (via MCP `get_runtime_mapping` or CLI
   `loxtep config export`)
2. Configure the SDK client with the deployed `bot_id` and target queue
3. Use `client.build.workflows.get_writer()` which writes directly to the stream
   bus queue

**Quick path — export config from a deployed connector:**

```bash
# Resolves the deployed bot_id and queue from the runtime mapping
loxtep config export --from-connector "<connector_id>" --format env
```

Then the SDK client picks up `LOXTEP_BOT_ID` and queue configuration
automatically.

## MCP operations

| Facade           | `operation`                                                                                                        | Permission | Notes                                                                                              |
| ---------------- | ------------------------------------------------------------------------------------------------------------------ | ---------- | -------------------------------------------------------------------------------------------------- |
| `loxtep_build`   | `get_sdk_config`                                                                                                   | read       | Writer identity + snippet. Bus physical names: REST stream-config, not this op                     |
| `loxtep_build`   | `get_entity_schemas` / `save_workflow_bundle` / `save_delivery_grant` / `deploy_workflow` / `list_workflows`       | write/read | Delivery: DPT head + Target + grant (`workflow_type: "delivery"`); grant operations are MCP-only.  |
| `loxtep_build`   | `deploy_workflow`                                                                                                  | write      | Deploy a single workflow to an instance                                                            |
| `loxtep_observe` | `list_deployments`                                                                                                 | read       | Poll live status: **require** `instance_id` (plus `workflow_id` / `project_id`)                    |
| `loxtep_observe` | `get_deployment`                                                                                                   | read       | Get a single deployment record by ID                                                               |
| `loxtep_review`  | `list_pending`                                                                                                     | read       | SDK: `client.review.approvals.list_pending()`                                                      |
| `loxtep_review`  | `resolve`                                                                                                          | write      | SDK: `client.review.approvals.approve()` / `.reject()`                                             |
| `loxtep_meaning` | `create_term` / `get_term` / … / `sync_vocabulary`                                                                 | write/read | SDK: `client.meaning.thesaurus.*`                                                                  |
| `loxtep_meaning` | ontology concept CRUD + relationships                                                                              | write/read | SDK: `client.meaning.ontology.*` (`node_type` lowercase: `entity`, …)                              |
| `loxtep_meaning` | `list_semantic_proposals` / `infer_proposal_definitions` / `accept_semantic_proposal` / `reject_semantic_proposal` | read/write | SDK: `client.meaning.proposals.*`; CLI: `loxtep proposals list\|accept\|reject\|infer-definitions` |
| `loxtep_define`  | `create_schema` / `list_schemas` / `apply_schema` / `patch_schema`                                                 | write/read | Domain shapes: `client.define.shapes.*` (not data-product `client.define.schemas`)                 |

**Define meaning** = terms + shapes. Ontology concepts are graph types /
relationships. See `docs/sdk-mcp-mapping.md` in `@loxtep/sdk` for full parity
tables (and explicit MCP-only gaps).

Current MCP-only gaps include delivery grant list/get/save/update and
organization ontology inference start/get/cancel/list/review. Use `loxtep_build`
and `loxtep_meaning` respectively; do not invent SDK methods for them.

### Vocabulary proposals (SDK + CLI)

```ts
const pending = await client.meaning.proposals.list({ disposition: 'pending' });
await client.meaning.proposals.infer_definitions(ids);
await client.meaning.proposals.accept(id, { definition: '…' }); // optional draft
await client.meaning.proposals.reject(id);
```

```bash
loxtep proposals list --disposition pending --proposal-type vocabulary_term
loxtep proposals infer-definitions <id> [<id>…]
loxtep proposals accept <id> --definition "Business meaning…"
loxtep proposals reject <id>
```

Do not accept a `vocabulary_term` without a definition. Confidence on the
proposal is business-field detection score, not glossary quality.
`list_semantic_proposals` `page_size` maximum is 100. `list_terms` maximum
stays 200. Details: **`loxtep-semantic-layer`** (Vocabulary agent proposals).

## An approval step on a flow

An approval step pauses one event until Inbox decides it. It is not
`requireApproval` on `defineDataWorkflow` (that prompt runs only during
`loxtep test`) and it is not a journey gate.

On an existing flow:

```bash
loxtep approval add --workflow <id> --after <entity-id> --name "Order review" --channel inbox --timeout-hours 24
```

`--after` is the previous step's id. Its children move onto the approved path. A
rejected path stays unset until you add it. The step cannot be first. Timeout is
1–168 hours.

A new flow puts `approvals/{approval_node_id}.json` in `save_workflow_bundle`
(`name`, `approval_channel`, `timeout_hours`, `workflow_id`,
`upstream_entity_id`). The next node sets `upstream_entity_type` to `approvals`
and `upstream_label` to `approved`. Python authors that same JSON file. Studio
inserts the same step from **Approval** on an existing step (name Approval,
channel `inbox`, timeout 24 hours).

`client.build.workflows.patch_graph` writes the same graph change: `add_node`
with `entity_type: "approvals"` and `connect_nodes_labeled` with label
`approved`.

## Approving pipeline gates from code (`client.review.approvals`)

The `define` PKO pipeline (schema → meaning → relationships → quality → promote)
pauses at each `hitl_gate: approval` step and creates an `approval_request` —
the same record surfaced in Inbox and the product's Meaning review surfaces and
delivered over Slack/email. Resolve it programmatically with the Phase D review
namespace (`@loxtep/sdk@0.9.7+`); do not use a top-level `client.approvals`
path:

```ts
const pending = await client.review.approvals.list_pending();
for (const approval of pending.items) {
  await client.review.approvals.approve(approval.approval_request_id);
}
```

`organization_id` defaults from the client's constructor option; pass it
per-call to override
(`client.review.approvals.resolve(id, 'reject', organizationId)`).

`get_sdk_config` returns writer identity (`bot_id`, `queue_name`) and
`bus_config_path`. It does **not** return Leo/S3/Kinesis/Firehose names.
Engineers who need those run `loxtep instances stream-config [<instance_id>]`
(Node CLI), `client.workspace.instances.get_stream_config(id)` (Node or Python
SDK), or REST `GET /organizations/instances/{instance_id}/stream-config`
(permission `instances:read`). Do not fetch them over MCP.

## BYOL custom Lambda bots

Register a customer-owned Lambda with LeoCron (no Studio deploy). Dedicated
instances only. Full customer guide: `/docs/guides/bring-your-own-lambda`
(**When to use which**).

Registration creates `{bot_id}-in` / `-out` / `-errors`. Bind a data product to
`{bot_id}-out` via runtime queue reconciliation before expecting catalog/SDK
product APIs. Do **not** tell the caller to deploy a Studio workflow just to
obtain a queue name the Lambda already created. Do not retarget custom-bot
queues onto `w-…-queue-…` container names.

**Hybrid:** SDK/connector Trigger ingest and Target delivery, Studio custom-code
MicroVM hops, and BYOL can share one instance bus. Pick per hop; join with
catalog queue bindings (`deployment_bindings.queue_name`) and SDK `get_reader` /
`get_writer`. CLI ingest/delivery create → deploy remains the path when Loxtep
should own that connector hop.

```bash
loxtep bots register --instance <id> --name "My Worker" --lambda-name my-fn
loxtep bots list --instance <id>
loxtep bots reconcile --instance <id>
loxtep bots deregister --instance <id> --bot-id <bot_id>
```

```ts
await client.workspace.custom_bots.register(instanceId, {
  name: 'My Worker',
  lambda_name: 'my-fn',
  slug: 'my-worker',
  paused: true,
});

// After deployment_bindings.queue_name is the BYOL publish queue:
const writer = await client.get_writer('my-data-product', {
  bot_id: 'w-xxxx-yyyy-custom-my-worker', // checkpoint as the custom bot
});
```

MCP: `loxtep_workspace` → `register_custom_bot` (skill **loxtep-instances**).
Print returned `iam_policy` and env checklist; bind `{bot_id}-out`; unpause in
Observe when ready.

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/loxtep-sdk.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/loxtep-sdk.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Scoped to ONLY the identifiers listed; least-privilege per operation. Fail-closed.
name: loxtep-sdk
description: SDK runtime read/write to data products and their queues.
scope:
  data_products: []
  connectors: []
  workflows: []
  deployments: []
  domains: []
  queues: []
permissions:
  data_products: [read, write]
  deployments: [read, write]
  queues: [read, write]
```

<!-- END loxtep skill-scope (skill-package-v1) -->

## Implementation notes

**MCP facade mapping:** deploy writes (`deploy_project`, `deploy_workflow`,
`get_runtime_mapping`) → `loxtep_build`. Deployment status reads
(`list_deployments`, `get_deployment`) → `loxtep_observe`. Delivery → Target
connection in `save_workflow_bundle` (`workflow_type: "delivery"`) then
`deploy_workflow`; list with `list_workflows`. SDK config → `get_sdk_config`.
Approvals → `loxtep_review` (`list_pending`, `resolve`) /
`client.review.approvals.*` (CLI: `loxtep approvals`).

Use the ten job-aligned MCP facades above for ordinary calls. Hosted MCP exposes
an eleventh tool, `loxtep_package_review`, for its MCP Apps review card; it is
not an SDK namespace. The ten SDK namespaces mirror the job facades
(`client.build`, `client.observe`, `client.review`, …). Deprecated 22-facade
names are not accepted by the hosted server.

## Auth (single mental model)

1. `LOXTEP_AUTH_TOKEN` env var (CI/ephemeral), else
2. `~/.loxtep/credentials.json` (`loxtep login`).

CLI/SDK do **not** auto-merge until one of these exists plus `api_url`.

## Copy-paste: client bootstrap

```ts
import { LoxtepClient } from '@loxtep/sdk';

export function createRuntimeClient() {
  return new LoxtepClient({
    api_url: process.env.LOXTEP_API_URL!.replace(/\/$/, ''),
    auth: { type: 'jwt', token: process.env.LOXTEP_AUTH_TOKEN! },
    organization_id: process.env.LOXTEP_ORGANIZATION_ID,
    project_id: process.env.LOXTEP_PROJECT_ID,
    instance_id: process.env.LOXTEP_INSTANCE_ID,
    default_bot_id: process.env.LOXTEP_BOT_ID,
    credentials: {
      accessKeyId: process.env.AWS_ACCESS_KEY_ID ?? 'cli',
      secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY ?? 'cli',
    },
  });
}
```

## Bootstrapping from an SDK Connector

If an SDK connector already exists (created via UI, API, or MCP — see the
**`connect-external-system`** Agent-Scope Skill), export its `sdk_config`
directly:

```bash
# Export as shell exports (source-able)
loxtep config export --from-connector "<connector_id>" --format sh

# Export as JSON (for programmatic use)
loxtep config export --from-connector "<connector_id>" --format json

# Export as .env file
loxtep config export --from-connector "<connector_id>" --format env
```

The `--from-connector` flag fetches the connector's `sdk_config` (containing
`api_url`, `organization_id`, `project_id`, `instance_id`, `region`) and outputs
it in the requested format.

**Quick start from a connector:**

```bash
# 1. Source the connector config into your shell
eval "$(loxtep config export --from-connector "<connector_id>" --format sh)"

# 2. SDK client picks up env vars automatically
node -e "
  const { LoxtepClient } = require('@loxtep/sdk');
  const client = new LoxtepClient();
  // client is configured from LOXTEP_* env vars
"
```

> To create an SDK connector in the first place, see the
> **`connect-external-system`** Agent-Scope Skill (Flow — SDK Connector).

## Shell exports from an existing data product

```bash
loxtep config export --from-data-product "<name_or_uuid>" --format sh
# or JSON for apps:
loxtep config export --from-data-product "<name_or_uuid>" --format json
```

> **Note:** For most use cases, `client.get_writer('name')` resolves everything
> automatically — you only need CLI config export for debugging or non-SDK
> environments.

## MCP vs SDK

- **MCP:** provisioning, catalog, agent tool calls over HTTP.
- **SDK:** typed REST + **Loxtep streams** (live queues / bus).
- See shipped docs in `@loxtep/sdk`: `docs/sdk-pairing.md`,
  `docs/sdk-mcp-mapping.md`.

## Application SQL (instance grants)

`@loxtep/sdk` **0.15.14+** and Python `loxtep` **0.12.7+** (published on npm and
PyPI). An **organization admin / super_admin human session** creates the grant
(`api_tokens:create` + `analytics:execute`). The **application** calls with an
**integration API token**. Do not use hosted MCP `execute_query` for this path.

```ts
await admin.query.grants({
  operation: 'replace',
  api_token_id,
  instance_id,
  policy: {
    data_product_ids: [ordersProductId],
    published: [
      {
        name: 'customer-orders',
        sql: 'SELECT id, amount FROM orders WHERE customer_id = ? ORDER BY id',
        cache_seconds: 15,
      },
    ],
  },
});

const app = new LoxtepClient({
  api_url,
  instance_id,
  auth: { type: 'api_token', token: process.env.LOXTEP_API_TOKEN! },
});
const page = await app.query.run('customer-orders', {
  instance_id,
  parameters: [customerId],
  limit: 50,
});
```

- `client.query.grants({ operation: 'get' | 'replace' | 'revoke', ... })` →
  `POST /dataproducts/warehouse/grants`
- `client.query.run(name, { instance_id, parameters, limit, offset })` →
  published query on `POST /dataproducts/warehouse/application`
- `client.query.sql(sql, options)` defaults to warehouse
  (`POST /dataproducts/warehouse/execute`). Set `execution: 'instance'` for ad
  hoc SQL on the grant (`allow_sql: true`).
- `client.table(name, options).select().where().orderBy().limit().execute()`
  compiles bound SQL. Python uses `order_by`. Instance table queries need
  `allow_sql: true`.
- Policy defaults: `allow_sql` false, `max_rows` 1000, `requests_per_minute` 60,
  `timeout_ms` 15000, `cache_seconds` 0 (off; 1–300 to cache). Parameters do not
  enforce row isolation. Current-state managed S3 Tables only.

API tokens without `analytics:execute` that hit warehouse execute get 403
`This API token requires an instance query grant`. Use `query.run` or instance
execution. Guide: **Analytics & Advanced Workflows** → Let an application query
an instance.

## Stream vs replay

- **`client.build.data_products.stream`:** live bus via the stream data plane
  when `bot_id` + bus config exists.
- **`client.build.data_products.replay`:** historical path via platform HTTP
  (observe/trace semantics).

## Bus credentials

JWT is **not** bus IAM. Use your instance's stream resource env + AWS principal;
future `loxtep bus login` will wrap RBAC issuance — until then see
`docs/sdk-bus-rbac-threat-model.md`.

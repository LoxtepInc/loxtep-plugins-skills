---
name: connect-external-system
description:
  Use when the user wants to connect a data source into Loxtep — SaaS/API,
  databases, files, SDK, or a system on a private network. Covers type
  discovery, public vs private connectivity, runtime inspection, secret storage,
  TLS/auth matching, and connection testing without starting ingestion. After
  Test on rest-api, mcp-http, or file-transfer, continue to a templated ingest
  workflow (do not pull without a workflow and user authorization).
license: MIT
compatibility: opencode
metadata:
  platform: loxtep
  category: connectors
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/connect-external-system/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Connect external system

## Step boundary (CRITICAL)

| Step                     | Ends with                          | Do NOT do in this step                |
| ------------------------ | ---------------------------------- | ------------------------------------- |
| **Connect**              | `connector_id`, tested credentials | Piecemeal graph patches; ingestion    |
| **Products** (next step) | Full workflow saved and deployed   | Piecemeal graph patches for new flows |

**Prerequisite:** A Loxtep **project** must exist before building the workflow
(`create_project` or reuse — see **`data-workflows`**). Org connector create and
test do **not** require `project_id`.

**Connection nodes are workflow entities.** Include them in the workflow bundle
(`connections/{id}.json` with `connector_id`) during the next step — not here.

- **Trigger** — put this connector at the **ingest head** of an ingestion
  workflow.
- **Target** — put a (possibly different) connector at the **delivery tail** of
  a delivery workflow (`workflow_type: "delivery"`). See **`data-workflows`**
  Flow D.

Connection **testing** and **ingestion activation** are separate actions. Do not
start ingest, capture samples, or deploy a workflow unless the user authorizes
that step.

**Repo-led projects:** when the project is GitHub-linked (`get_project`
`workspace_mode: "repo"`), the workflow that uses this connector is written in
the repo and reaches Loxtep by commit → push → sync. See **`data-workflows`**,
Repo-led projects. When you are onboarding end to end, **`onboard-customer`**
names this step from `get_journey_state`.

## Read vs mutate

Ask before any mutating step. Inspection is not permission to write.

- **Read only:** `list_connector_types`, `list_connectors`, `list_templates` /
  `get_template`, `list_instances` / `get_infrastructure`, `list_observe_bots`,
  `get_runtime_mapping`.
- **Test, no ingest:** `test_connector` (may record `last_tested_at` / a test
  sample).
- **Mutates (ask first):** `create_connector` / `update_connector`,
  `get_oauth_url` without `connector_id` (creates one), `capture_samples`,
  `confirm_connector_entity_selection` (starts ingest design/deploy),
  `run_trigger`, `reset_backfill`, deploys.
- **Mutates and needs approval:** `delete_connector`, `run_connector_action`.

Permission and surface per operation:
[references/permissions.md](references/permissions.md).

## When to use

- "Connect **Shopify** / **Salesforce** / **Postgres** / **MongoDB** / …"
- "**OAuth**", "**API key**", "**SDK connector**", "**hosted MCP**", or
  private-network source
- Discover types, inspect an instance's connector runtime, test connectivity
- `list_connector_types`, `create_connector`, `update_connector`,
  `get_oauth_url`, `test_connector`, `capture_samples`,
  `list_connector_entities`, `confirm_connector_entity_selection`

**Not this skill:** inventing a new connector type (see
`platform-backend/connectors/docs/ADDING_A_NEW_CONNECTOR_TYPE.md`), ad hoc cloud
console changes, or workflow graph authoring (**`data-workflows`**).

### MCP relay vs first-party vs action-only

| Kind                                      | Use                                                                                                                                                                   |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **First-party** (`shopify`, `github`, …)  | Known SaaS maps — dedicated OAuth/catalog types.                                                                                                                      |
| **`mcp-http`**                            | Hosted MCP (Streamable HTTP / SSE) with org credentials. Relay to a customer MCP URL — not REST path/query. See `platform-backend/connectors/docs/MCP_HTTP_RELAY.md`. |
| **Action-only**                           | Write/action MCP toolsets — do not create a Connect ingest connector.                                                                                                 |
| **Loxtep outbound MCP** (`mcp.loxtep.io`) | Loxtep serving tools to agents — opposite of `mcp-http`.                                                                                                              |
| **`rest-api` / `sdk`**                    | Do **not** map MCP → `rest-api`. `sdk` is client→Loxtep ingest/export.                                                                                                |
| **Stdio MCP**                             | Local-only; out of scope for org cloud Connect.                                                                                                                       |

Connect ≠ ingest for `mcp-http` the same as other types.

## Prerequisites and missing inputs

- MCP auth (`loxtep-auth`). Confirm grants with **`loxtep-mcp-session`**
  (`get_current_user`).
- **`project_id`** only when applying project templates.
- **Ask** rather than invent: source hostname/URI, whether the source is
  reachable from the public internet, TLS CA/policy, auth method and
  credentials, `instance_id` when the org has more than one instance, customer
  subnet IDs and connector security group (private path), region.

Never put secrets, passwords, URI userinfo, CA PEMs, or SSM parameter values in
examples, logs, or replies. Reads return `[REDACTED]` for externalized fields.

## Readiness layers

Treat these as independent. A pass at one layer is not a pass at the next.

| Layer                      | Meaning                                        | How to inspect                                                                                                              |
| -------------------------- | ---------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| **Connector availability** | Type exists in the catalog                     | `list_connector_types`; optional `get_template` / connector package                                                         |
| **Runtime deployment**     | Instance is `active` and runtimes bots exist   | `list_instances`; `list_observe_bots` (`instance_id`)                                                                       |
| **Network readiness**      | Path from the connector runtime to the source  | `network_binding` on the connector; customer VPC/subnets/SG on the instance **runtimes** stack (see **`loxtep-instances`**) |
| **Authentication success** | Credentials + TLS accepted                     | `test_connector` (`passed: true`)                                                                                           |
| **Ingestion readiness**    | Workflow deployed; trigger/schedule authorized | **`data-workflows`** + **`loxtep-deployments`** after explicit user authorization                                           |

## 1. Discover types, schemas, auth, runtime

```json
{ "operation": "list_connector_types" }
```

Permission: `connectors:read`. Scope: global. Expected result:
`connector_types[]` with `connector_type`, `name`, `description`, and either
`auth_type` (`oauth2` | `api_key` | `basic` | `bearer` | `custom` | `jwt` |
`none`) or, for `rest-api` / `api` / `api_poll`, `primary_auth_schemes` (`none`
| `api_key` | `bearer` | `basic` | `oauth2`). OAuth types may include
`oauth_connection_config_key` (for example Shopify `shop`).

This list does **not** include JSON configuration schemas, `network_binding`, or
VPC/runtime requirements.

For template copy and entity metadata:

```json
{ "operation": "list_templates", "category": "connectors" }
```

```json
{ "operation": "get_template", "template_id": "<uuid>" }
```

Permission: `catalog:read`. `list_templates` optional: `category`, `search`,
`page`, `page_size`.

Full package (actions, `input_schema`, `connector_template`) is REST only:

```
GET /dataproducts/connector-packages/{slug}
```

Permission: `catalog:read`. There is no MCP operation for this. There is no SDK
`list_connector_types`.

Route type-specific fields (hosts, TLS, collections, OAuth shop keys) to that
type's template/package. Do not invent property names.

## 2. Public vs private connectivity

Ask whether the source is reachable from the public internet. Private signals:
the user says it is on a customer VPC or private subnet, or connector metadata
has `network_binding: "customer_vpc"` / `"private"` or
`require_private_network: true`. Set `network_binding: "customer_vpc"` for a
private source so test and ingest use the same private worker
(`connectors-private-512` for probe, sample and unset ingest). Private sources
must not be tested in the connectors API Lambda.

Before creating a private connector, inspect the instance (read-only):
`list_instances` (must be `active`; ask for `instance_id` when there are
several), `get_infrastructure`, and `list_observe_bots` with `instance_id` to
confirm a `connectors-private-512` bot. If it is missing, collect two private
subnet IDs and one connector security group ID from the customer and route to
**`loxtep-instances`**. Do not change ENIs, security groups or routes in the AWS
console.

Full runtime inspection, ownership, VPC configuration and upgrade rules:
[references/private-connectivity.md](references/private-connectivity.md).

## 3. Create connectors and match auth

Permission: `connectors:write`. Ask first.

- `auth_type: oauth2` → `get_oauth_url` (with `connector_type` or
  `connector_id`); the user completes browser OAuth.
- Other auth types → `create_connector` with `connector_type` + `metadata`
  (secrets may follow later with `update_connector`).
- rest-api family → one primary scheme in `metadata.custom_settings.auth_type`.
  Do not stack Basic + Bearer + OAuth2.
- Put credentials in the write; the API externalizes them to SSM. Reads return
  `[REDACTED]`. Resubmitting `[REDACTED]` keeps the stored secret.
- TLS: follow the type package. Ask the customer for the CA and hostname policy;
  never disable verification.
- SDK connectors: `metadata.name` required; `metadata.instance_id` when the org
  has several instances.

Create shapes, SDK/REST equivalents, Postgres `auth_mode=iam`, and probe
contracts:
[references/connectors-auth-and-tls.md](references/connectors-auth-and-tls.md).

## 4. Test connectivity without starting ingestion

Authorized **test** only. Do not call `capture_samples`,
`confirm_connector_entity_selection`, `deploy_workflow`, `run_connector_action`,
or `trigger_bot` as part of a connectivity test.

```json
{
  "operation": "test_connector",
  "connector_id": "<uuid>",
  "instance_id": "<uuid-if-several>"
}
```

`instance_id` is required for the customer-VPC probe when the org has several
instances. A failing test returns `success: false` with `error.details` (the
failed result, `details.error.code`). Postgres / MySQL tests also read the SQL
catalog; a passing TCP/TLS probe is not enough.

**Samples** are a separate, mutating step (ask first): `capture_samples` with a
concrete `entity_type`, or exact `all` / `*` for every allowlisted collection.
Any failed collection makes the whole call fail (422) with
`error.details.entities`. SDK connectors cannot capture samples.

If the test or capture fails, the status is unfamiliar, you need MongoDB async
discovery, or an HTTP source needs `data_path`: read
[references/test-and-samples.md](references/test-and-samples.md). For any error
code, read [references/error-codes.md](references/error-codes.md).

Do not invent: `loxtep connector test` (singular), `loxtep connectors create` /
`get`, `start_connector_ingest`.

## 5. Distinguish the layers in the reply

After each step, state which layer passed. Example: "Type is available; instance
is active; private runtime is missing; authentication not tested; ingestion not
started."

Ingestion starts only after the user authorizes **`data-workflows`**
(`save_workflow_bundle` + `deploy_workflow`) or
`confirm_connector_entity_selection` (PKO fan-out). `ingest_started` is true
only when save and deploy both succeed.

## 6. Diagnose failures

Name the layer that failed and who owns the fix (customer source, customer
network, Loxtep runtime, RBAC). Sanitize every error string before showing it
(redact URI userinfo and PEMs). Code-by-code table:
[references/error-codes.md](references/error-codes.md).

## Generic example (discovery → successful test)

Placeholders only. Stop after the test unless the user authorizes samples or
ingest.

1. `get_current_user` (`connectors:read`; `connectors:write` to create).
2. `list_connector_types`; pick the slug the user named. Unclear fields: the
   connector package or `get_template`.
3. Ask: public or private? credentials? TLS CA? `instance_id` if several?
4. `list_instances`; for private, confirm `connectors-private-512` with
   `list_observe_bots` before creating anything.
5. `create_connector` (ask first) — see the payloads in
   [references/generic-example.md](references/generic-example.md).
6. Confirm the response shows `connector_id` and redacted secrets.
7. `test_connector` (with `instance_id` when required).
8. Report the layers: available, runtime present, network ready, `passed: true`,
   ingestion not started. Hand off to **`data-workflows`** only when the user
   wants ingest.

## Happy-path flows (after a passing test)

### Flow — OAuth (e.g. Shopify)

| Step | Action                       | Tool             | `operation`                                          |
| ---- | ---------------------------- | ---------------- | ---------------------------------------------------- |
| 1    | Discover types               | `loxtep_connect` | `list_connector_types`                               |
| 2    | Start OAuth                  | `loxtep_connect` | `get_oauth_url`                                      |
| 3    | User completes browser OAuth | —                | —                                                    |
| 4    | Connectivity probe           | `loxtep_connect` | `test_connector`                                     |
| 5    | Capture samples (ask first)  | `loxtep_connect` | `capture_samples` (`entity_type`: name or `all`/`*`) |
| 6    | **Hand off to studio**       | —                | **`data-workflows`** with `connector_id`             |

### Flow — rest-api or file-transfer after Test

Do not ingest without a workflow and user authorization.

| Step | Action                                  | Tool             | `operation`                                                                            |
| ---- | --------------------------------------- | ---------------- | -------------------------------------------------------------------------------------- |
| 1    | Discover types                          | `loxtep_connect` | `list_connector_types`                                                                 |
| 2    | Create connector                        | `loxtep_connect` | `create_connector`                                                                     |
| 3    | Test                                    | `loxtep_connect` | `test_connector`                                                                       |
| 4    | List entities                           | `loxtep_connect` | `list_connector_entities`                                                              |
| 5    | Compose from template                   | `loxtep_connect` | `apply_template` (`template_type`: `workflow`, `template_slug`: `connector-ingestion`) |
| 6    | Set **Entities**, **Schedule**, **How** | —                | `resource` / `sync_mode` / `schedule` / optional `last_updated_field`                  |
| 7    | Save                                    | `loxtep_build`   | `save_workflow_bundle`                                                                 |
| 8    | Deploy                                  | `loxtep_build`   | `deploy_workflow`                                                                      |

Convenience: `confirm_connector_entity_selection` persists the pick and runs
that compose → save → deploy path. Do not add a scheduler.

### Flow — other API key connectors

`list_connector_types` → `create_connector` → `test_connector` → (optional)
`capture_samples` → **`data-workflows`**.

### Flow — SDK connector

Confirm `"sdk"` in types → `create_connector` → optional `test_connector` (SDK
probe is a no-op pass) → **`data-workflows`**. Post-deploy bootstrap:
**`loxtep-sdk`**.

### Flow — Connector template from catalog

`list_templates` / `get_template` → `apply_template` with `project_id`,
`template_type`, `template_slug`. Review via `get_workflow_graph` before deploy.

### Flow — scheduled catalog source (`catalog_sync`)

Only packages that set `connector_package.workflow_runtime: "catalog_sync"` (and
`use_catalog_runtime: true`). `list_connector_types` → create / OAuth →
`test_connector` → compose an ingest workflow with one concrete `sync_entity` (a
`sync_plan` entity, never `all` / `*`) → `deploy_workflow` (registers the
schedule) → optional `run_trigger`. To re-backfill, set `backfill_reset_token`
on the connection and redeploy; `reset_backfill` is MongoDB-only. Project-owned
rest-api packages (`configuration.project_package`) also run on this scheduled
catalog runtime. Detail:
[references/scheduled-catalog-sources.md](references/scheduled-catalog-sources.md).

## MCP mapping

| User intent                            | Tool             | `operation`                                                                         | Scope        |
| -------------------------------------- | ---------------- | ----------------------------------------------------------------------------------- | ------------ |
| List types                             | `loxtep_connect` | `list_connector_types`                                                              | global       |
| List org connectors                    | `loxtep_connect` | `list_connectors`                                                                   | organization |
| Create connector                       | `loxtep_connect` | `create_connector`                                                                  | organization |
| Update connector                       | `loxtep_connect` | `update_connector`                                                                  | organization |
| OAuth URL                              | `loxtep_connect` | `get_oauth_url`                                                                     | organization |
| Test connectivity                      | `loxtep_connect` | `test_connector`                                                                    | organization |
| Capture samples                        | `loxtep_connect` | `capture_samples`                                                                   | organization |
| List entities                          | `loxtep_connect` | `list_connector_entities`                                                           | organization |
| Async MongoDB discovery (customer-VPC) | REST only        | `POST /connectors/connectors/{id}/discovery` then `GET .../discovery-jobs/{job_id}` | organization |
| Confirm entity selection (PKO fan-out) | `loxtep_connect` | `confirm_connector_entity_selection`                                                | organization |
| Apply template                         | `loxtep_connect` | `apply_template`                                                                    | **project**  |
| Force a scheduled connection run       | `loxtep_build`   | `run_trigger`                                                                       | **project**  |
| Reset a paused MongoDB backfill        | `loxtep_build`   | `reset_backfill`                                                                    | **project**  |

## SDK, CLI, pitfalls

- SDK:
  `client.connect.connectors.list/get/create/update/delete/test/capture_samples/get_oauth_url`.
  `test` cannot pass `instance_id`. CLI: `loxtep connectors list`,
  `loxtep connectors test <id>`,
  `loxtep connectors capture-samples <id> --entity-type <name>`. MongoDB
  backfill reset and its failure codes:
  [references/sdk-cli-and-backfill.md](references/sdk-cli-and-backfill.md).
- **Pull without a workflow** — after Test, ingest only through a saved and
  deployed workflow, with user authorization.
- **Private test on the API Lambda** — set `network_binding: customer_vpc`.
- **Credentials on graph nodes** — keep them on the org connector; deploy
  hydrates the connection.
- **Warehouse bind** (Snowflake / Databricks in place) is
  **`bind-external-warehouse`**.
- Every other pitfall and every known API gap:
  [references/pitfalls-and-known-gaps.md](references/pitfalls-and-known-gaps.md).

## References

- Next step: **`data-workflows`** (or **`onboard-customer`** for the whole
  journey)
- Instance / VPC runtime: **`loxtep-instances`**
- Workflow deploy / mapping: **`loxtep-deployments`**
- SDK client: **`loxtep-sdk`**
- Warehouse tables: **`bind-external-warehouse`**
- Per-instance connection source policy:
  [`docs/workflows/instance-source-settings.md`](../../../docs/workflows/instance-source-settings.md)

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/connect-external-system.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/connect-external-system.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Scoped to ONLY the identifiers listed; least-privilege per operation. Fail-closed.
name: connect-external-system
description: Manage connectors and project connection nodes.
scope:
  data_products: []
  connectors: []
  workflows: []
  domains: []
  queues: []
permissions:
  connectors: [read, create, write, delete]
```

<!-- END loxtep skill-scope (skill-package-v1) -->

## Implementation notes

- PKO: `procedure#connect-external-system` (P1) →
  `procedure#capture-connector-samples` → `procedure#design-ingestion-workflow`
  (P2)
- PKO graph:
  `platform-backend/graph/platform-pko/connect-external-system.jsonld`
- Private probe invoke:
  `platform-backend/connectors/lib/private-connection-probe-invoke.ts`
- Deploy routing: `connectionRequiresCustomerVpc` in
  `platform-backend/workflows/lib/connection-runtime-registration.ts`
- Catalog scheduled sources: `catalog-workflow-runtime.ts`,
  `catalog-connection-runtime.ts`, `catalog-source-ingestion.ts`,
  `RunTriggerNowTool` in `platform-backend/ai/lib/tools/connections.ts`

## Auth

Reconnect the Loxtep MCP server to re-trigger OAuth — see **`loxtep-auth`**.

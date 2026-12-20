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

## Read vs mutate

Ask before any mutating step. Do not treat inspection as permission to write.

| Action                                        | Mutates                                                                                                                                                                              | Permission                    | Surface                                                      |
| --------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------- | ------------------------------------------------------------ |
| `list_connector_types`                        | no                                                                                                                                                                                   | `connectors:read`             | MCP `loxtep_connect`                                         |
| `list_connectors`                             | no                                                                                                                                                                                   | `connectors:read`             | MCP `loxtep_connect`                                         |
| `list_templates` / `get_template`             | no                                                                                                                                                                                   | `catalog:read`                | MCP `loxtep_connect`                                         |
| `GET /dataproducts/connector-packages/{slug}` | no                                                                                                                                                                                   | `catalog:read`                | REST only                                                    |
| `list_instances` / `get_infrastructure`       | no                                                                                                                                                                                   | `instances:read`              | MCP `loxtep_workspace`                                       |
| `list_observe_bots`                           | no                                                                                                                                                                                   | `instances:read`              | MCP `loxtep_observe`                                         |
| `get_runtime_mapping`                         | no                                                                                                                                                                                   | project read                  | MCP `loxtep_build`                                           |
| `test_connector`                              | no ingest; public path may persist `last_tested_at` / `last_test_sample` when the caller also has `connectors:write`; customer-VPC path may persist `last_tested_at` without samples | `connectors:read`             | MCP / CLI / SDK / REST                                       |
| `POST /connectors/connectors/{id}/discovery`  | yes (creates an async_runs MongoDB discovery job; does not start ingest)                                                                                                             | `connectors:read`             | REST only (no MCP operation)                                 |
| `GET .../discovery-jobs/{job_id}`             | no                                                                                                                                                                                   | `connectors:read`             | REST only                                                    |
| `create_connector` / `update_connector`       | yes (credentials, metadata)                                                                                                                                                          | `connectors:write`            | MCP / SDK / REST                                             |
| `get_oauth_url` without `connector_id`        | yes (creates connector)                                                                                                                                                              | `connectors:read`             | MCP                                                          |
| `capture_samples`                             | yes (bounded source rows into metadata)                                                                                                                                              | `connectors:read`             | MCP / CLI / SDK / REST                                       |
| `reset_backfill`                              | yes (one paused MongoDB backfill checkpoint)                                                                                                                                         | `workflows:update`            | MCP `loxtep_build` / CLI / SDK / REST (pause via Observe UI) |
| `run_trigger`                                 | yes (one LeoCron `executeNow` tick)                                                                                                                                                  | `workflows:execute`           | MCP `loxtep_build`                                           |
| `confirm_connector_entity_selection`          | yes (starts PKO ingest design/deploy)                                                                                                                                                | `connectors:write`            | MCP                                                          |
| `delete_connector`                            | yes (soft-delete; owner only; blocked if in use)                                                                                                                                     | `connectors:write` + approval | MCP                                                          |
| `run_connector_action`                        | yes (third-party side effect)                                                                                                                                                        | `connectors:write` + approval | MCP                                                          |
| `deploy_project` / `deploy_workflow`          | yes (runtime bots/queues)                                                                                                                                                            | project write                 | MCP `loxtep_build` — **`loxtep-deployments`**                |
| `register_infrastructure` / `create_instance` | yes (org infra / instance)                                                                                                                                                           | instances write               | MCP `loxtep_workspace` — **`loxtep-instances`**              |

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

Ask whether the source is reachable from the public internet.

| Signal                                                                              | Connectivity |
| ----------------------------------------------------------------------------------- | ------------ |
| User says the source is on a customer VPC / private subnet / not internet-reachable | Private      |
| Connector metadata `network_binding` is `customer_vpc` or `private`                 | Private      |
| Connector metadata `require_private_network: true`                                  | Private      |
| Otherwise, and the catalog type is a public SaaS/API                                | Public       |

`mongodb-source` / `mongodb` / `mongodb-destination` (`mongodb_destination`)
**workflow deploy** routes to `connectors-private` even without
`network_binding`. Unset ingest stays `connectors-private-512`. `256`, `512`,
`1024`, `2048`, and `custom` select that private size. The **org-connector test
probe** uses the private worker only when `network_binding` is
`customer_vpc`/`private` or `require_private_network` is true, and that probe
resolves `connectors-private-512`. Set `network_binding: "customer_vpc"` when
the source is private so test and ingest use the same path.

Shared `connectors-{256,512,1024,2048}` Lambdas stay off-VPC. Private sources
must not be tested in the connectors API Lambda.

## 3. Inspect instance connector runtime (read-only)

1. `loxtep_workspace` → `list_instances` — `instance_id`, `name`, `region`,
   `status`, `instance_type`, `plan`. Status must be `active`. This payload does
   not include ARNs or VPC IDs.
2. `loxtep_workspace` → `get_infrastructure` — registered deploy roles
   (`cross_account_roles`) for self-hosted and managed. An empty list means no
   AWS account is registered. One listed account does not cover a second
   account. Register each account with `register_infrastructure` (see
   **`loxtep-instances`**).
3. If more than one instance, **ask for `instance_id`**.
4. `loxtep_observe` → `list_observe_bots` with `instance_id` — look for a bot
   whose name contains `connectors-private-512` (private) or `connectors-`
   (public shared tiers). Permission: `instances:read`.
5. After a workflow is deployed: `loxtep_build` → `get_runtime_mapping`
   (`project_id`, optional `workflow_id`) — connection containers and bot/queue
   IDs. See **`loxtep-deployments`**.

Missing networking / permissions / deploy prerequisites:

| Finding                                                  | Likely gap                                                                                                      | Owner                                                                                     |
| -------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------- |
| Instance not `active`                                    | Finish instance provisioning                                                                                    | Loxtep + customer billing/role                                                            |
| No `connectors-private-512` bot                          | Runtimes stack missing customer subnet/SG inputs, or not deployed                                               | Loxtep deploy of **runtimes**; customer supplies subnet/SG IDs                            |
| `cross_account_roles` is empty                           | No deploy role is registered                                                                                    | Customer (role), then `register_infrastructure` once per account (**`loxtep-instances`**) |
| Connector has no `network_binding` but source is private | Metadata incomplete                                                                                             | Customer + `update_connector`                                                             |
| `PRIVATE_PROBE_FAILED` / cannot resolve private Lambda   | Runtimes stack name `org-{org8}-{inst8}-runtimes` (or `runtimes_stack_identifier`) missing the private function | Loxtep                                                                                    |
| `SSM_PARAMETER_TOO_LARGE` (HTTP 400)                     | A connector secret replicated for the private-network test is longer than 8192 characters                       | Customer: shorten the secret value                                                        |

Do not change ENIs, security groups, or routes in the AWS console.

## 4. Configure private connectivity (infrastructure)

**Ownership**

| Resource                                                                         | Owner                                                               |
| -------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| Source system, credentials, TLS CA, allowlists                                   | Customer                                                            |
| VPC, private subnets, security groups, routing, NACLs, source firewall           | Customer                                                            |
| Cross-account deploy role (`get_deployment_urls` → CloudFormation/CLI/Terraform) | Customer deploys; Loxtep registers                                  |
| Instance bus (rstreams) and per-instance **runtimes** stack                      | Loxtep instance provisioner (`create_instance` / `update_instance`) |
| Private connector functions (customer subnets and security group only)           | Loxtep packaging                                                    |
| Shared `connectors-*` workers                                                    | Loxtep (stay off customer VPC)                                      |

Private connector functions attach only to customer subnets and the connector
security group: `connectors-private-256`, `connectors-private-512`,
`connectors-private-1024`, `connectors-private-2048`, and the custom private
clone. Probe, sample, and unset ingest use `connectors-private-512`. The primary
resolver still matches `connectorsprivate512`.

Instance configuration (mutating; ask first). Customer provides **two private
subnet IDs** (different AZs) and **one connector security group ID** that can
reach the source and allow Lambda ENIs. Ask for these values. Do not guess.

1. Put them on the instance as `connection_details.connector_vpc` via
   `create_instance` (new) or `update_instance` / SDK / CLI / the instance
   settings UI (existing). See **`loxtep-instances`**. When the account has
   databases in more than one VPC, add `connection_details.connector_vpcs` on
   that instance with `create_instance`, `update_instance`, or the instance
   settings UI, and set the connector's `metadata.connector_vpc_id` to that
   network's `id`. Omit `connector_vpc_id` to stay on the primary network. A
   connection value wins over the org connector. An unknown id fails the probe
   and the deploy before the function is invoked. Removing an extra network that
   a connector still uses returns 409 (`Connector network in use`). A stored
   `connector_vpcs` value that is present but invalid throws
   `Invalid connection_details.connector_vpcs` and is not read as an empty list.
2. Instance create already provisions the runtimes stack. `update_instance` with
   a `connector_vpc` change, or `force_runtimes_redeploy: true` (SDK
   `redeploy_runtimes` / CLI `loxtep instances redeploy-runtimes`), reapplies
   that stack (`force_redeploy`).
3. Confirm with `list_observe_bots` (`instance_id`) that
   `connectors-private-512` exists. Shared `botconnectors` stay off the customer
   VPC.

Security group / routing the customer must allow (ask them to confirm):

- Ingress from the connector SG to the source port (for example MongoDB 27017)
- Egress from the connector SG to the source and to AWS SSM (credential replica)
  and the instance bus
- Route tables so the chosen subnets reach the source (peering, TGW, or local
  VPC)

## 5. Create and update connectors (secrets)

Permission: `connectors:write`.

OAuth catalog types: `get_oauth_url` (not `create_connector`). Non-OAuth:
`create_connector` with `connector_type` + `metadata`. Secrets may be omitted at
create and completed later with `update_connector`.

```json
{
  "operation": "create_connector",
  "connector_type": "<slug-from-list_connector_types>",
  "metadata": {
    "name": "<display name>",
    "network_binding": "customer_vpc"
  }
}
```

Put type-specific non-secret fields in `metadata` / `metadata.custom_settings`
as required by that type's template or package. Put credentials in the same
write; the API **externalizes** sensitive keys to SSM Parameter Store
(`/loxtep/{organization_id}/connectors/{connector_id}/metadata/…`) as
`SecureString`. The write response may include `externalized_parameter_refs`
(paths only). Later `list_connectors` / GET returns `[REDACTED]` and does
**not** return the secret or, on GET, the SSM path.

SDK (Node and Python):

```ts
await client.connect.connectors.create({
  connector_type: '<slug>',
  metadata: { name: '<display name>' },
});
await client.connect.connectors.update('<connector_id>', {
  metadata: {
    /* … */
  },
});
```

REST: `POST /connectors/connectors`,
`PUT /connectors/connectors/{connector_id}`. Metadata is shallow-merged on PUT.

There is **no** `loxtep connectors create` or `loxtep connectors get` CLI
command. CLI list: `loxtep connectors list [--type sdk]`.

For SDK connectors (`connector_type: "sdk"`): `metadata.name` is required;
`metadata.instance_id` is required when the org has multiple instances.

## 6. Match authentication and TLS

Use `auth_type` / `primary_auth_schemes` from `list_connector_types`.

| Catalog `auth_type`                                        | Create path                                                                                                                               |
| ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `oauth2`                                                   | `get_oauth_url` with `connector_type` or `connector_id`; user completes browser OAuth                                                     |
| `api_key` / `basic` / `bearer` / `jwt` / `custom` / `none` | `create_connector` / `update_connector`                                                                                                   |
| rest-api family                                            | one primary in `metadata.custom_settings.auth_type`; when `oauth2` set `oauth_grant_type` to `authorization_code` or `client_credentials` |

Do not stack Basic+Bearer+OAuth2. Add only that scheme's credential fields.

TLS: follow the type package. Private database sources typically need
`tls: true` plus a customer CA (`tls.ca` or `tls.tlsCAFile`). Invalid cert or
hostname fails closed (`TLS_POLICY_VIOLATION` / `TLS_FAILURE`) unless a
documented insecure gate exists for that type. Ask the customer for the CA and
hostname policy; do not disable verification.

MongoDB connection TLS/CA stay on the **org connector**. Workflow deploy can
inherit that trust onto the connection without copying CA PEMs into workspace
files. Connector forms may serialize unset optional transport fields as JSON
null (`tls.ca`, `tlsCAFile`, `read_preference`, `socketTimeoutMS`). Deploy-time
`inheritMongoConnectionTransport` treats those nulls as absent so the runtime
schema sees omitted optional values, not JSON null. False TLS flags and actual
trust values are kept. Per-instance source policy (CDC filters,
`exclude_collections`, and similar) belongs on connection
`configuration.source_settings`, not on connector credentials. Do not put
`tls.ca`, URIs, or `custom_settings` in a source-settings overlay. See
[`docs/workflows/instance-source-settings.md`](../../../docs/workflows/instance-source-settings.md).
A platform server release that includes that resolver is required before
deploying a consuming definition.

Postgres (`postgres` / `postgresql` / `postgres-source`) also has
`custom_settings.auth_mode`:

| `auth_mode`          | Create path                                                                                                                                                                                                                                           |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `password` (default) | stored `password` or `connection_string`                                                                                                                                                                                                              |
| `iam`                | RDS IAM. Discrete `host` / `port` / `database` / `username` only. `ssl_mode=verify-full` and `ssl_ca` (CA PEM) required. Do not set `password` or `connection_string`. Do not enable CDC. `aws_region` optional when it matches runtime `AWS_REGION`. |

IAM username is the database user granted `rds_iam`, not an access key. The
runtime principal needs `rds-db:connect` on
`arn:aws:rds-db:<region>:<account>:dbuser:<proxy-resource-id>/<db-username>`.
The RDS Proxy must have IAM authentication enabled. Studio clears a stored
password and forces `verify-full` when the user picks `iam`.

Type-specific contracts (do not copy their field names into other types):

- Postgres IAM / private probe:
  `platform-backend/connectors/providers/postgres/PRIVATE_TEST.md` (minimum
  version `postgres-private-probe/1`)
- MongoDB source private probe:
  `platform-backend/connectors/providers/mongodb-source/PATCH_PRIVATE_TEST.md`
  (minimum version `mongodb-source-private-probe/2`)
- MongoDB operator notes:
  `platform-backend/connectors/providers/mongodb-source/README.md`

## 7. Test connectivity without starting ingestion

Authorized **test** only. Do not call `capture_samples`,
`confirm_connector_entity_selection`, `deploy_workflow`, `run_connector_action`,
or `trigger_bot` as part of a connectivity test.

MCP (permission `connectors:read`):

```json
{ "operation": "test_connector", "connector_id": "<uuid>" }
```

When the org has multiple instances, pass `instance_id` (required for the
customer-VPC probe):

```json
{
  "operation": "test_connector",
  "connector_id": "<uuid>",
  "instance_id": "<uuid>"
}
```

REST: `POST /connectors/connectors/{connector_id}/test` with optional
`{ "instance_id": "<uuid>" }` (connectors RestApi uri
`POST:/connectors/{connector_id}/test` plus the `connectors` microservice
prefix). HTTP **200** `{ success: true, data }` only when `passed: true`. When
`passed` is false the handler throws `WebError` and the body is
`{ success: false, error: { message, details } }` (`errorResponse`): `details`
is the failed test result (`details.passed`, `details.error.code`). Statuses
from `connectionTestActionStatus`: **401** `CONNECTOR_NOT_AUTHENTICATED`
("Connector not authenticated..."), **400** `CONNECTOR_NOT_CONFIGURED` or
`SSM_PARAMETER_TOO_LARGE` (private-network secret longer than 8192 characters),
**422** `AMBIGUOUS_CATALOG_FK`, **502** every other failure.

MCP `test_connector` POSTs that REST path. A non-2xx body with that envelope
returns `success: false` and `error: { message, details }` (the failed test
result). An unparseable non-2xx body returns
`{ message: "test_connector unexpected error envelope", details: <raw body> }`.
A 2xx body is success, including a body whose `passed` is false. Connection-test
failures are non-2xx.

CLI: `loxtep connectors test <connector_id>` — body is empty; **no**
`--instance-id`. SDK `client.connect.connectors.test(connector_id)` posts `{}`.
For a multi-instance private probe use MCP or REST.

Expected REST success payload (inside `data`):
`{ "passed": true, "tested_at": "<iso>", "details": { … } }`. Private MongoDB
probe `details.account_info` includes topology, TLS, `probe_scope`, `phases_ms`,
`deadline_ms`, `runtime_function`, `runtime_version`, `contract_version`,
`network_binding`. `collections` is `[]`. `permissions.find` and
`permissions.change_stream` are empty. Connectivity omits
`permissions.outside_allowlist` and `allowlist_match` (those appear only when
the probe returns them, e.g. discovery). Never URI, password, CA PEM, or
document payloads. Test connection does not verify collection permissions for
MongoDB. For customer-VPC MongoDB,
`POST /connectors/connectors/{connector_id}/discovery` with default
`probe_scope` `"discovery"` (then poll
`GET /connectors/connectors/{connector_id}/discovery-jobs/{job_id}`) returns
`permissions.find` and `permissions.change_stream` on a completed job. There is
no MCP operation for this path.

Postgres / MySQL (`postgres`, `postgresql`, `mysql`, `mysql-source`): after
connectivity succeeds, Test **reads the SQL catalog**. A column whose FOREIGN
KEY constraints name two tables fails REST Test with HTTP **422**,
`error.details.passed: false`, and `error.details.error.code`
`AMBIGUOUS_CATALOG_FK` (fields `table_name`, `column_name`,
`referenced_tables`). Other catalog-read failures use `CATALOG_READ_FAILED` and
HTTP **502**. Fix the duplicate constraint in the source, then Test again — a
passing TCP/TLS probe is not enough.

Customer-VPC Postgres probe (`postgres-private-probe/1`) adds
`discovery.table_catalogs` (and the same list under
`details.account_info.table_catalogs`): each entry has `table_schema`,
`table_name`, `primary_key`, and `fields` with `is_primary_key` /
`references_shape` when declared. An authorized table with no column rows fails
with `POSTGRES_TABLE_CATALOG_MISSING` and `tls.policy: "verified"` (not a TLS
rejection). An explicit table allowlist is resolved across schemas: unqualified
names use the connector's default schema, and `schema.table` entries are looked
up in the schema they name. When any allowlisted table is not visible, Test
fails with `ALLOWLIST_DISCOVERY_INCOMPLETE`, `tls.policy: "verified"`, and
`missing_tables` listing those `schema.table` names. `tables` and
`table_catalogs` still describe the tables that were visible. More than 256
catalogs is `TABLE_CATALOGS_TOO_LARGE`; Loxtep does not truncate the list.

Public `test_connector` runs in-process `testConnection()`, then the SQL catalog
read for those four types. A successful public test may persist `last_tested_at`
/ `last_test_sample` when the caller has `connectors:write`. The customer-VPC
probe does not persist samples (`sample_payloads` / `last_test_sample`). On a
passing probe with write access it does persist `last_tested_at` (and
`account_info`). It does not register LeoCron and does not write checkpoints or
data products. MongoDB Test connection does not verify collection permissions.
Use REST async discovery (`probe_scope: "discovery"`) for find / changeStream
results on customer-VPC MongoDB (see below).

**Async MongoDB discovery** (customer-VPC MongoDB only; REST; permission
`connectors:read`). Starts a job; does not start ingest. Optional body:
`probe_scope` `"discovery"` (default; find / changeStream probes) or
`"list_collections"` (listCollections only, same work as GET `.../entities`);
optional `instance_id` (uuid). 400 if the connector is not MongoDB or not
`customer_vpc` / private. 400 `error.details.code` `VALIDATION_ERROR` /
`INVALID_JSON` on bad input (WebError message `"Validation Error"`). 404
`"Connector not found"` without read access.

Success `data`: `job_id`, `run_type` `"mongodb_discovery"`, `status`
`"pending"`, `probe_scope`, `connector_id`, `poll_path`, `message`. `poll_path`
is the public path
`/connectors/connectors/{connector_id}/discovery-jobs/{job_id}`. Call it as
returned (`GET https://api.loxtep.io` + `poll_path`).

Poll `data` also includes `organization_id`, `requested_at`, `started_at`,
`completed_at`, `error_code`, `error_message`, `authorized_collections`,
`allowlist_match`, `permissions`, `topology`, `timing`. Status is `pending` |
`in_progress` | `completed` | `failed`. Missing job or a job for another
connector: 404 `"Discovery job not found"`.

Sync GET `.../entities` (`list_connector_entities`) still refuses >500
collections with `DISCOVERY_TOO_MANY_COLLECTIONS` (HTTP 422) and does **not**
start a job. The 422 message tells the client to POST discovery with
`probe_scope=list_collections` and poll discovery-jobs.

Jobs that cannot complete (connector deleted before claim, enqueue/`putAsync`
failure, or abandoned past the 15-minute poll reaper) are marked `failed` with a
poller-visible `error_code` (`DISCOVERY_CONNECTOR_NOT_FOUND`,
`DISCOVERY_ENQUEUE_FAILED`, `DISCOVERY_TIMEOUT`, …).

**Samples** (separate, retrieves source rows; ask first):

`entity_type` is still required (non-empty). Pass a **concrete collection name**
to sample that collection, or pass exact `all` or `*` (case-sensitive) to sample
**every** name in the connector allowlist:
`metadata.custom_settings.collections`, or `metadata.custom_settings.tables` if
`collections` is absent. Capture does **not** fall back to
`metadata.supported_entities`. A wildcard with an empty allowlist is HTTP
**400**:
`entity_type is required when connector has no configured collections to sample`.
SDK connectors (`connector_type: "sdk"`) refuse capture with HTTP **422**:
`SDK connectors do not support bounded sample capture via catalog runtime`
(`details: {}` — capture does not run, so there is no `entities` list).

Do not treat this like ingest sync. Sync (`resolveEntitiesToSync`) covers every
collection only when the requested entity is empty or exact `all`; `*` is
**not** a sync all-token.

Connection-node `sync_entity` is a different check
(`validateConnectionSyncEntities` on graph and entity save). When the connector
has a concrete `supported_entities` list (the list is not a single `*`),
`sync_entity` values `all` and `*` (trim, then lowercase) are valid
whole-catalog sync. They are not looked up as names in that list. An empty
`sync_entity` is still required when that list exists. File-transfer connectors
that omit `supported_entities` use `fileSpecs` keys as that list, and the same
`all` / `*` values pass. `resolveEntitiesToSync` is unchanged: `*` is not its
all-token.

For packages that opt in to scheduled catalog ingest
(`connector_package.workflow_runtime: "catalog_sync"`), deploy looks up
`sync_plan.entities[sync_entity]` and does **not** treat `all` / `*` as a
whole-catalog token. Those values fail at deploy
(`has no sync_plan entity "all"` / `"*"`). Graph save can still accept them. One
concrete entity per connection. See **Scheduled catalog workflow sources**
below.

```json
{
  "operation": "capture_samples",
  "connector_id": "<uuid>",
  "entity_type": "all",
  "limit": 10
}
```

CLI (`@loxtep/sdk`) posts `--entity-type` to the same endpoint:
`loxtep connectors capture-samples <id> --entity-type <name> [--limit N]`
(`limit` 1–25). Use a concrete name or `all` / `*`.

On success, `data.entities` is always present. It lists every collection that
was attempted (`entity_type`, `status: captured|error`, `record_count`,
`message`, and optionally `code`, `missing_segment`, `connection_id` when a
collection hits `DataPathResolutionError`), including when only one collection
was sampled. Top-level `entity_type` is that one concrete name when a single
collection was sampled; otherwise it is the request token (`all` / `*`), never a
comma list. Top-level `record_count` is the sum of captured collections.

If **any** collection fails, REST returns **422** (not 200) — mixed run or
all-fail. That body is
`{ "success": false, "error": { "message": "Capture samples failed for collections: <name>: <msg>; …", "details": { "entities": [ … ] } } }`.
`error.details.entities` lists every collection that was attempted. Successful
collections (mixed run) are still written to `metadata.sample_payloads` and
still emit semantic bootstrap.

All-fail uses the same prefix and `details.entities`. Status is on the thrown
`WebError`: 404 connector not found (`details: { connector_id }`), 400 wildcard
with no configured collections, 422 capture failures (mixed-run or all-fail,
with `details.entities`), and 422 for SDK connectors
(`SDK connectors do not support bounded sample capture via catalog runtime`,
empty details). Untyped errors are 500 with empty details. Message-text matching
(`not found` / `entity_type` / `not authenticated`) is not used.

MCP `capture_samples` does not return the success payload on those errors. The
tool sets `success: false` and `message: "capture_samples failed"`. Through MCP,
`error` is `{ message, details }` (the API body’s nested `error`). Read
`error.details.entities` for per-collection rows on mixed-run and all-fail 422.
The tool does not copy `details.entities` onto a dedicated MCP field. An
envelope that is not `{ success: false, error: { message, details? } }` is
returned as `error.message: "capture_samples unexpected error envelope"` with
the raw body in `error.details`.

Illustrative shape (from unit tests, not a live capture):

```json
{
  "success": true,
  "data": {
    "connector_id": "<uuid>",
    "entity_type": "all",
    "record_count": 3,
    "entities": [
      {
        "entity_type": "event_log",
        "status": "captured",
        "record_count": 2
      },
      {
        "entity_type": "event_data_log",
        "status": "captured",
        "record_count": 1
      }
    ]
  }
}
```

**HTTP / rest-api `data_path`:** Sample capture and ingest share
`readConnectionDataPath` and `extractRecordsFromResponse`. Set
`configuration.data_path` or `ingestion_config.data_path` (Studio ingestion
field, `save_workflow_bundle`, or `update_trigger` / `update_target`). They are
the same field and must not disagree. Parent catalog polls use
`ingestion_config.entity_loop.parent_poll.data_path` only for the parent
response. That path does not replace the connection path.

On `update_trigger` / `update_target` / REST connection PUT, send only the
`configuration` keys you want to change. Omitted keys are kept. An explicit null
removes that key. `configuration: { data_path: "$" }` keeps `base_url`, `url`,
`headers`, and auth. A top-level `configuration: null` is rejected.

On `save_workflow_bundle`, a **complete** connection file (non-empty `key`,
`name`, `type`, `status`, plus a `configuration` object) **replaces** saved
`configuration`. Removed keys stay removed. Identity, `connector_id`,
`credential_parameter_store_refs`, and omitted `ingestion_config` /
`delivery_config` stay. A compose snippet that omits those identity fields still
merges configuration (`{ ...prior, ...incoming }`), so omitted keys are kept.

- Unset + array body → that array. Unset + object body →
  `DATA_PATH_REQUIRED_FOR_OBJECT_BODY` (set `` `$` `` for the whole object as
  one record; envelope keys are not guessed).
- `` `$` `` + object → `[body]` (one record). `` `$` `` + array → that array.
  `` `.` `` is not a root token. `` `$` `` + scalar/null →
  `DATA_PATH_RESOLVED_NOT_OBJECT_OR_ARRAY`.
- Blank → `DATA_PATH_BLANK`. Missing segment → `DATA_PATH_MISSING_SEGMENT`
  (names the segment and keys present). A non-`$` path that resolves to
  object/scalar/null → `DATA_PATH_RESOLVED_NOT_OBJECT_OR_ARRAY`. Unset +
  scalar/null → `DATA_PATH_UNSET_NOT_OBJECT_OR_ARRAY`.
- Ingest throws; the run fails (entity-loop checkpoint is not saved on this
  throw — code trace). On capture, those codes land on `entities[]`.

See `docs/api/connector-guide.md` and `docs/api/HTTP_ERROR_CODES_REFERENCE.md`.

**Forbidden / do not invent:**

- `loxtep connector test` (singular)
- `loxtep connectors test … --entity … --limit …`
- `loxtep connectors create` / `loxtep connectors get`
- `loxtep test <module>` (workflow module, not a connector)
- `start_connector_ingest` (not an MCP operation)

## 8. Distinguish the layers in the reply

After each step, state which layer passed. Example: "Type is available; instance
is active; private runtime is missing; authentication not tested; ingestion not
started."

Ingestion starts only after the user authorizes **`data-workflows`**
(`save_workflow_bundle` + `deploy_workflow`) or
`confirm_connector_entity_selection` (PKO fan-out). `ingest_started` is true
only when save and deploy both succeed.

## 9. Diagnose failures (customer vs Loxtep)

| Code / symptom                                                                                                                      | Layer                | Typical owner                                                                                                                                                                                   |
| ----------------------------------------------------------------------------------------------------------------------------------- | -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Unknown `connector_type`                                                                                                            | availability         | Agent: `list_connector_types`; Loxtep if catalog/template sync stale                                                                                                                            |
| Missing credentials message                                                                                                         | authentication       | Customer (supply on manage / `update_connector`)                                                                                                                                                |
| OAuth used with `create_connector`                                                                                                  | authentication       | Agent: use `get_oauth_url`                                                                                                                                                                      |
| `TLS_POLICY_VIOLATION` / `TLS_FAILURE`                                                                                              | authentication / TLS | Customer cert/hostname/CA                                                                                                                                                                       |
| `MISSING_COLLECTION_ACCESS`                                                                                                         | authentication       | Unauthorized during MongoDB connect / `hello`. Test does not probe collection find/changeStream grants. Use REST POST `.../discovery` (`probe_scope: discovery`) for those grants.              |
| `PROBE_DEADLINE_EXCEEDED`                                                                                                           | runtime              | MongoDB Test wall clock exceeded 20000 ms. Async discovery uses 110000 ms (`MONGODB_PRIVATE_ASYNC_DISCOVERY_DEADLINE_MS`) on the bot path (`async_mode`)                                        |
| `UNSUPPORTED_STANDALONE`                                                                                                            | source topology      | Customer (replica set / mongos for CDC types)                                                                                                                                                   |
| `DISCOVERY_TOO_MANY_COLLECTIONS`                                                                                                    | source catalog       | Sync GET `.../entities` refuses >500 collections (HTTP 422). Does not auto-start a job. POST `.../discovery` with `probe_scope=list_collections` and poll discovery-jobs                        |
| `DISCOVERY_ENQUEUE_FAILED`                                                                                                          | control plane        | POST discovery `putAsync` threw; POST also errors and the job row is `failed`                                                                                                                   |
| `DISCOVERY_CONNECTOR_NOT_FOUND`                                                                                                     | control plane        | Bot could not find the connector before claim (e.g. deleted after POST); row is `failed`; bot still throws to the error queue                                                                   |
| `DISCOVERY_INVALID_PAYLOAD`                                                                                                         | control plane        | Bot rejected the queue payload before claim (when `run_id` was present)                                                                                                                         |
| `DISCOVERY_TIMEOUT`                                                                                                                 | control plane        | Poll reaper: job stayed `pending`/`in_progress` past the 15-minute wall deadline                                                                                                                |
| `DISCOVERY_INVALID_TIMESTAMPS`                                                                                                      | control plane        | Poll reaper: `pending`/`in_progress` row has missing or unparseable `requested_at`/`started_at` (cannot compute age)                                                                            |
| `DISCOVERY_INVOKE_FAILED`                                                                                                           | runtime              | Discovery bot could not invoke the private probe                                                                                                                                                |
| `DISCOVERY_FAILED`                                                                                                                  | runtime              | Probe failed with no `error.code`. Other failed jobs copy the probe code (e.g. `UNSUPPORTED_STANDALONE`, `MISSING_DISCOVERY_PERMISSION`)                                                        |
| `PRIVATE_PROBE_FAILED` / cannot resolve `connectors-private-512`                                                                    | runtime / network    | Loxtep runtimes deploy; customer if subnet/SG IDs never supplied                                                                                                                                |
| `SSM_PARAMETER_TOO_LARGE` (HTTP 400)                                                                                                | secrets              | Customer: shorten the secret value (for example an `ssl_ca` PEM over 8192 characters)                                                                                                           |
| `AMBIGUOUS_CATALOG_FK` (`table_name`, `column_name`, `referenced_tables`)                                                           | source catalog       | Customer DBA: drop or fix the duplicate FOREIGN KEY so the column points at one table                                                                                                           |
| `CATALOG_READ_FAILED`                                                                                                               | source catalog       | Customer: restore `information_schema` / catalog grants, then Test again                                                                                                                        |
| `SQL_CATALOG_CACHE_FAILED`                                                                                                          | control plane        | Loxtep: catalog was readable; writing `entity_field_schemas` failed. Re-test; if it persists, platform                                                                                          |
| `POSTGRES_TABLE_CATALOG_MISSING` (probe `tls.policy` is `verified`)                                                                 | source catalog       | Customer: the authorized table returned no column rows. Restore SELECT on columns, then Test again                                                                                              |
| `ALLOWLIST_DISCOVERY_INCOMPLETE` (`missing_tables`, probe `tls.policy` is `verified`)                                               | source catalog       | Customer: those allowlisted tables were not visible. Grant the existing role access, or correct the allowlist. Not a TLS or permission-policy change                                            |
| `auth_mode=iam` rejects `connection_string`, a stored password, any TLS mode other than `verify-full`, missing `ssl_ca`, or CDC     | authentication / TLS | Customer: discrete host fields, no password, `ssl_mode=verify-full`, CA PEM, incremental or snapshot only                                                                                       |
| `PostgreSQL auth_mode=iam requires username.`                                                                                       | authentication       | Customer: set discrete `username` (the DB user with `rds_iam`)                                                                                                                                  |
| `PostgreSQL auth_mode=iam does not allow pg_pool_options.<key>. TLS and the auth token come from the connector.`                    | authentication / TLS | Customer: remove `pg_pool_options.password`, `.connectionString`, or `.ssl` — IAM owns the token and TLS                                                                                        |
| `Failed to sign an RDS IAM auth token` / `rds-db:connect`                                                                           | authentication       | Customer (or Loxtep runtimes): grant `rds-db:connect` on the proxy DB user; confirm `aws_region` and the `rds_iam` role                                                                         |
| `TABLE_CATALOGS_TOO_LARGE` (more than 256 tables)                                                                                   | source catalog       | Customer: shrink the table allowlist; Loxtep refuses to truncate `account_info.table_catalogs`                                                                                                  |
| `DATA_PATH_*` (`REQUIRED_FOR_OBJECT_BODY`, `BLANK`, `MISSING_SEGMENT`, `RESOLVED_NOT_OBJECT_OR_ARRAY`, `UNSET_NOT_OBJECT_OR_ARRAY`) | HTTP body → records  | Customer: set `configuration.data_path` or `ingestion_config.data_path` (`$` for whole-object, or a dot path that yields an array). Studio writes the ingestion field. Disagreeing copies fail. |
| Timeout / ENI / routing to private IP                                                                                               | network              | Customer VPC routing, SG, DNS                                                                                                                                                                   |
| `403` / permission denied on MCP                                                                                                    | RBAC                 | Customer org admin (`get_current_user`)                                                                                                                                                         |
| Probe `passed: true` but no data product                                                                                            | ingestion            | Expected until authorized deploy                                                                                                                                                                |
| Shared connector Lambda testing a private host                                                                                      | network              | Agent: set `network_binding: customer_vpc` and use private runtime                                                                                                                              |

Sanitize every error string before showing it (redact URI userinfo and PEMs).

## 10. Preserve networking and configuration across upgrades

- Keep `network_binding` / `require_private_network` and SSM refs on the **org
  connector**. Workflow redeploy hydrates connection `entity_config` from
  `connector_id` (connection fields still win).
- Do not clear `credential_parameter_store_refs`. Resubmitting `[REDACTED]`
  keeps the existing SSM parameter.
- `deploy_workflow` / `force_redeploy` does not change VPC attachment. Private
  connections re-register on the private tier that matches `runtime_memory_mb`
  (`connectors-private-256`, `512`, `1024`, `2048`, or `custom`). Unset memory
  stays `connectors-private-512`.
- Keep `connection_details.connector_vpc` on the instance. Clearing it and
  saving removes `VpcConfig` from every private connector function, including
  `connectors-private-512`.
- Shared `connectors-*` workers must remain `vpc.enabled: false`.

## Generic example (discovery → successful test)

Placeholders only. Stop after test unless the user authorizes samples or ingest.

1. Session: `loxtep_session` → `get_current_user` (need `connectors:read`;
   `connectors:write` to create).
2. Discover: `loxtep_connect` → `list_connector_types`. Pick the slug the user
   named. If schema fields are unclear,
   `GET /dataproducts/connector-packages/{slug}` (`catalog:read`) or
   `list_templates` / `get_template`.
3. Ask: public or private? credentials? TLS CA? If multiple instances,
   `instance_id`?
4. Inspect instance: `list_instances`. For private: `list_observe_bots` with
   `instance_id` and confirm `connectors-private-512`. If missing, collect
   subnet/SG IDs and use **`loxtep-instances`** / operator runtimes deploy
   (section 4) — do not create the connector until the runtime exists.
5. Create (mutate; ask first). Public API-key example:

```json
{
  "operation": "create_connector",
  "connector_type": "rest-api",
  "metadata": {
    "name": "Example API",
    "custom_settings": {
      "auth_type": "api_key",
      "base_url": "https://api.example.com"
    }
  }
}
```

Private example (type-specific settings from that package; secret in the write
only):

```json
{
  "operation": "create_connector",
  "connector_type": "<private-capable-slug>",
  "metadata": {
    "name": "Private source",
    "network_binding": "customer_vpc",
    "custom_settings": {
      "tls": { "tls": true }
    }
  }
}
```

6. Confirm the response shows `connector_id` and redacted secrets.
7. Test:

```json
{
  "operation": "test_connector",
  "connector_id": "<uuid>",
  "instance_id": "<uuid-if-required>"
}
```

8. Report layers: available, runtime present, network ready, `passed: true`,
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
`use_catalog_runtime: true`). Today the unit tests and template opt-in use
`audience-view` (package version `1.1.0` in tests). Packages that omit the flag
stay Test-only for scheduled ingest.

| Step | Action                                       | Tool             | `operation`                                                       |
| ---- | -------------------------------------------- | ---------------- | ----------------------------------------------------------------- |
| 1    | Discover types                               | `loxtep_connect` | `list_connector_types`                                            |
| 2    | Create / OAuth connector                     | `loxtep_connect` | `create_connector` or `get_oauth_url`                             |
| 3    | Test                                         | `loxtep_connect` | `test_connector`                                                  |
| 4    | Compose ingest workflow; one concrete entity | `loxtep_build`   | `save_workflow_bundle` (`sync_entity` names a `sync_plan` entity) |
| 5    | Deploy (embeds package; registers LeoCron)   | `loxtep_build`   | `deploy_workflow`                                                 |
| 6    | Optional: force one tick                     | `loxtep_build`   | `run_trigger` (`connection_id`)                                   |

Do not use MCP `reset_backfill` for this path. To re-backfill, set
`backfill_reset_token` on the connection and **redeploy**.

## Scheduled catalog workflow sources

A catalog connector package (`use_catalog_runtime: true`) is a scheduled
workflow source only when it also sets
`connector_package.workflow_runtime: "catalog_sync"`
(`packageOptsIntoWorkflowRuntime` in
`platform-backend/_core/src/connectors/catalog/catalog-workflow-runtime.ts`).
Packages that omit the flag are left untouched at deploy: no `catalog_runtime`
on the connection, no LeoCron schedule from this path (unit test: "leaves
packages that do not opt in untouched"). `run_trigger` still rejects them
(`This connection cannot be run on demand`; unit test uses Shopify). Native
schedule types (`rest-api`, file-transfer, MongoDB / Postgres / MySQL sources)
keep their own runtimes and are not this path.

This repo does not ship the AudienceView template JSON. Unit tests use slug
`audience-view` and `package_version` `1.1.0`. The package that opts in is
`LoxtepInc/loxtep-project-template` `templates/connectors/audience-view`
(version 1.1.0). These notes are from development code and unit tests, not
captured from a live instance (unverified).

| Topic               | What the code does                                                                                                                                                                                                                                                                                                                                                                                         |
| ------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Opt-in**          | Both `use_catalog_runtime: true` and `workflow_runtime: "catalog_sync"`. Outbound connections skip this path.                                                                                                                                                                                                                                                                                              |
| **`sync_entity`**   | Required; must be a key on `sync_plan.entities`. Deploy errors: `Catalog connector "<slug>" needs sync_entity on the workflow connection`; `has no sync_plan entity "<x>" (have: …)`; `uses unknown action "<key>"`. `all` / `*` fail that lookup. One entity per connection. Graph save still allows `all` / `*` (`validateConnectionSyncEntities`).                                                      |
| **Schedule**        | Deploy embeds `catalog_runtime` on the connection and registers the connection's `schedule` on LeoCron (`registerConnectionNode` when `isCatalogSource`).                                                                                                                                                                                                                                                  |
| **`run_trigger`**   | Accepts opted-in catalog connections (`RunTriggerNowTool`). The workflow must already be deployed. Other types still get `This connection cannot be run on demand`.                                                                                                                                                                                                                                        |
| **Watermark**       | First tick with no checkpoint pages from the package `backfill_start` (`window_page` default `1900-01-01T00:00:00.000`). Later ticks resume the saved cursor. Checkpoint `{cursor, last_sync_at, caught_up, package_version}` in native store namespace `incremental`, key `connection_id:entity`, saved only after producer flush. Paging stops when caught up or the Lambda time budget is low.          |
| **Re-backfill**     | Set `backfill_reset_token` on the connection (`backfill_reset_token`, `ingestion_config.backfill_reset_token`, or `configuration.backfill_reset_token`) and **redeploy** so the token is on the bot's embedded config. A first-ever token on a connection that already has a checkpoint drops the saved cursor once. MongoDB MCP `reset_backfill` does **not** apply (namespace `backfill`, MongoDB-only). |
| **Template change** | The package is copied onto the connection at deploy. A template/package change takes effect only after the workflow is redeployed. The runtime Lambda does not read the template bucket.                                                                                                                                                                                                                   |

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

## SDK and CLI (actual methods)

Node:
`client.connect.connectors.list/get/create/update/delete/test/capture_samples/get_oauth_url`.
Python: the same names on `client.connect.connectors`. `test(connector_id)` does
not take `instance_id`.

CLI (`@loxtep/sdk`):

```bash
loxtep connectors list [--type sdk]
loxtep connectors test <connector_id>
loxtep connectors capture-samples <connector_id> --entity-type <name> [--limit N]
```

`--entity-type` is required and is passed through to
`POST /connectors/connectors/{connector_id}/capture-samples`. The value is a
concrete collection name or exact `all` / `*` (same as MCP).

There is still no `loxtep connector` (singular) and no
`loxtep connectors create` / `loxtep connectors get`.

MongoDB backfill restart uses the workflow connection id, not the org connector
id. Pause the runner bot first. Hosted MCP has no pause operation for that
runner. In the Loxtep app, open Observe → Catalog, select the bot, then Actions
→ Pause Bots (`/observe/catalog`). Then reset with MCP `loxtep_build` operation
`reset_backfill` (`connection_id`, optional `rebaseline_config_hash`, optional
`instance_id`) or REST
`POST /workflows/projects/{project_id}/connections/{connection_id}/reset-backfill`
(`workflows:update`). CLI (`@loxtep/sdk` 0.9.33, Python `loxtep` 0.8.1):

```bash
loxtep triggers reset-backfill <connection_id> [--rebaseline-config-hash] [--project-id] [--instance-id]
```

SDK: `client.build.triggers.reset_backfill` (Node and Python).

The reset reads `native-source-checkpoint:backfill:<connection_id>` through
Observe and writes that same item back with the top-level cursor and each
collection's `backfill_cursor` and `completed` flag removed. `last_sync_at` and
resume tokens stay. It does not invoke the runner, and it never deletes a `cdc:`
checkpoint, a snapshot cursor, or a lookup layout. When no backfill checkpoint
is stored, the call still succeeds and does not create one. It does **not**
clear a catalog_sync incremental checkpoint (`namespace` `incremental`, key
`connection_id:entity`). For those connections use `backfill_reset_token` and
redeploy (see **Scheduled catalog workflow sources**). Optional
`rebaseline_config_hash` rewrites the stored hash from the runner's live entity
config only when a checkpoint already exists. If several deployed instances
match, pass `instance_id`.

Success (200) returns `connection_id`, `namespace` (`backfill`),
`checkpoint_id`, `bot_id`, `instance_id`, `config_hash_rebaselined`,
`prior_checkpoint` (null when nothing was stored), and `audit_id`. Failures: 409
`not_paused` (pause first); 409 `ambiguous` (several instances — pass
`instance_id`); 409 `connection_mismatch`; 409 `lost_update` (this reset's write
is rejected when another writer saved the checkpoint after the reset read it;
details `{attempted_revision, expected_prior_revision}`; handler does not retry
internally; shipped message at `reset-connection-backfill.ts:648-651` tells the
caller to read it again and retry the reset); 404 `bot_not_found` / `archived` /
`project_not_found`; 400 `not_backfill` / `config`; 400 non-JSON string body
that reaches the validator (`error.message` is `Request body is not valid JSON`,
`error.details.code` is `VALIDATION_ERROR`, `error.details.message` is
`Request body is not valid JSON`, `error.details.validator_code` is
`INVALID_JSON`); 502 `unavailable`; 500 `audit_failed` (the checkpoint write
already happened, or the checkpoint was already empty, and the audit record
failed). These REST and MCP calls were not run in this docs pass — treat the
codes as read from the shipped handler, unverified against a live environment.

## Pitfalls

- **MongoDB sync list over 500 collections:** Customer-VPC GET `.../entities` /
  `list_connector_entities` returns HTTP 422 `DISCOVERY_TOO_MANY_COLLECTIONS`
  and does **not** start a job. REST
  `POST /connectors/connectors/{connector_id}/discovery` with
  `probe_scope=list_collections`, then poll `discovery-jobs` (no MCP operation).
  For find / changeStream grants use `probe_scope=discovery`.
- **Ambiguous source foreign keys (Postgres / MySQL):** If one column has
  FOREIGN KEY constraints to two different tables, Test, entity listing, and SQL
  sync all refuse that column. Do not pick a target. Drop or fix the duplicate
  constraint in the source, then Test / list / sync again.
  - **Test** (`test_connector` / REST
    `POST /connectors/connectors/{connector_id}/test` / native
    `test_connection`): `passed: false` with `error.code` `AMBIGUOUS_CATALOG_FK`
    and `table_name`, `column_name`, `referenced_tables`. REST Test throws that
    payload as HTTP **422** (`error.details`). Native `test_connection` throws
    the same `WebError` and HTTP status as REST Test (401 / 400 / 422 / 502).
    MCP `test_connector` reports the REST failure as an error (`error.message` +
    `error.details`).
  - **List** (`list_connector_entities` / REST
    `GET /connectors/connectors/{connector_id}/entities`): HTTP 422. Postgres
    **and** `mysql-source` / `mysql` listing go through the same catalog read.
    The body is the AmbiguousCatalogForeignKeyError message (table, column,
    targets); it does not repeat the structured fields.
  - **Sync:** the sync processor calls `assertReadyForSqlSync` before streaming.
    The same error is thrown onto the error queue; streaming does not start.
- **Pull without a workflow** — After Test on rest-api / file-transfer, compose
  from `connector-ingestion`, then **`save_workflow_bundle`** +
  **`deploy_workflow`** only with user authorization. Catalog packages with
  `workflow_runtime: "catalog_sync"` use the same save + deploy path, with one
  concrete `sync_entity` (not `all` / `*`).
- **`run_trigger` on a catalog connector that did not opt in** — still
  `This connection cannot be run on demand`. Only `catalog_sync` packages (plus
  native pull/poll types) pass the type gate.
- **`reset_backfill` is MongoDB-only** — it does not restart a catalog_sync
  watermark. Set `backfill_reset_token` on the connection and redeploy.
- **`file-transfer` / SFTP:** prefer credentials on the **org connector**
  (`update_connector`). Deploy hydrates transport / authentication / fileSpecs /
  `credential_parameter_store_refs` onto the connection `entity_config` by
  `connector_id` (connection fields still win).
- **`capture_samples` requires `entity_type`** — a concrete collection, or exact
  `all` / `*` for every allowlisted collection
  (`metadata.custom_settings.collections`, else `tables`). For file-transfer,
  use the entity key from connector metadata / fileSpecs. Mixed-run and all-fail
  are loud **422** with `error.details.entities`; successful collections stay on
  `metadata.sample_payloads`. SDK connectors refuse with **422** and empty
  details
  (`SDK connectors do not support bounded sample capture via catalog runtime`).
  Typed misses are 404/400; untyped errors are 500. MCP reports
  `capture_samples failed` and `{ message, details }` (including
  `details.entities` on mixed-run and all-fail 422), not a 200 payload.
  Per-collection error rows may include `code`, `missing_segment`, and
  `connection_id` when HTTP record extraction fails (`DATA_PATH_*`). Set
  `configuration.data_path` or `ingestion_config.data_path` on the connection.
  Those copies must match. On `update_trigger` / `update_target` / REST PUT,
  omitted configuration keys are kept; an explicit null removes that key. On
  `save_workflow_bundle`, a complete connection file replaces saved
  `configuration`; a compose snippet still merges. Do not invent a
  `capture_samples` `data_path` argument.
- **Private test on the API Lambda** — set `network_binding: customer_vpc` and
  use an instance whose runtimes stack has `connectors-private-512`.
- **Warehouse bind** (Snowflake / Databricks table in place) is
  **`bind-external-warehouse`**, not this skill.

## Known gaps (do not invent APIs)

- No MCP argument named `data_path` on `capture_samples`.
  `configuration.data_path` and `ingestion_config.data_path` are the same record
  path. Studio writes `ingestion_config.data_path`. On `update_trigger` /
  `update_target` / REST connection PUT, send only the keys you want to change.
  Omitted keys are kept. An explicit null removes that key.
  `configuration: { data_path: "$" }` keeps `base_url`, `url`, `headers`, and
  auth. Disagreeing copies fail the read and the deploy. `parent_poll.data_path`
  is only the parent catalog. On `save_workflow_bundle`, a complete connection
  file (non-empty `key`, `name`, `type`, `status`, plus a `configuration`
  object) replaces saved `configuration` while keeping identity, `connector_id`,
  `credential_parameter_store_refs`, and prior `ingestion_config` /
  `delivery_config` when omitted. A compose snippet still merges.
- No MCP `get_connector`; use `list_connectors` or SDK/REST GET.
- No MCP for connector packages; REST
  `GET /dataproducts/connector-packages/{slug}`.
- `list_connector_types` has no config schema, TLS, or `network_binding`.
- CLI cannot create/get/update connectors or pass `instance_id` to test.
- MCP has no pause operation for a workflow runner bot. Pause it in the Loxtep
  app UI (Observe → Catalog → select the bot → Actions → Pause Bots) before
  `reset_backfill`. That reset does not apply to catalog_sync checkpoints.
- Catalog_sync `backfill_reset_token` is read from the deployed connection
  config. Changing it in the workspace without a redeploy does not drop the
  cursor.
- SDK `test` cannot pass `instance_id`.
- Shared `connectors-*` workers stay off-VPC. Every private connector function
  (`connectors-private-256`, `512`, `1024`, `2048`, and the custom private
  clone) receives `connector_vpc`. The primary resolver still matches
  `connectorsprivate512`. Probe and sample still use `connectors-private-512`.
- Customer-VPC **test** workers are implemented for:
  - `mongodb-source` (`mongodb-source-private-probe/2`)
  - `postgres` / `postgresql` / `postgres-source` (`postgres-private-probe/1`)
    Private probes report discovery + capability (for Postgres: `wal_level`,
    `logical_replication_ready`, supported ingest modes, and additive
    `discovery.table_catalogs`). Managed ingest uses `list_connector_entities` →
    `confirm_connector_entity_selection` (not the `database-cdc` workflow
    template). Postgres **incremental** works without logical replication;
    **CDC** requires `wal_level=logical` (Aurora: `rds.logical_replication=1`).
    `GET .../entities` also lists `mysql-source` / `mysql` tables.
    Entity-selection persist (`confirm_connector_entity_selection`) stays
    postgres / mongodb / rest-api / file-transfer.

## References

- Next step: **`data-workflows`**
- Instance / VPC runtime: **`loxtep-instances`**
- Workflow deploy / mapping: **`loxtep-deployments`**
- SDK client: **`loxtep-sdk`**
- Full journey: **`loxtep-journey-orchestrator`**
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

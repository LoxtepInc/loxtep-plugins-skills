<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Test connectivity, async discovery, samples and data_path

Load this when `test_connector` fails or returns an unfamiliar status, when you
run MongoDB discovery, before `capture_samples`, or when an HTTP source needs
`data_path`.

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

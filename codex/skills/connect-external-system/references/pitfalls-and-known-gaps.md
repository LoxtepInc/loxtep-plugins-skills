<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Pitfalls and known gaps

Load this when a connector call behaves unexpectedly and the short pitfall list in SKILL.md does not cover it, or before inventing an API that may not exist.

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

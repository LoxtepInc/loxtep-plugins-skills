<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Scheduled catalog workflow sources (catalog_sync)

Load this when a connector package sets `workflow_runtime: "catalog_sync"`, when
`run_trigger` says the connection cannot be run on demand, or when you need to
re-backfill a catalog source.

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
keep their own runtimes and are not this path, except inbound rest-api source
connections carrying `configuration.project_package`, which run on the scheduled
catalog runtime (see below).

This repo does not ship the AudienceView template JSON. Unit tests use slug
`audience-view` and `package_version` `1.1.0`. The package that opts in is
`LoxtepInc/loxtep-project-template` `templates/connectors/audience-view`
(version 1.1.0). These notes are from development code and unit tests, not
captured from a live instance (unverified).

| Topic               | What the code does                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Opt-in**          | Both `use_catalog_runtime: true` and `workflow_runtime: "catalog_sync"`. Outbound connections skip this path.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| **`sync_entity`**   | Required; must be a key on `sync_plan.entities`. Deploy errors: `Catalog connector "<slug>" needs sync_entity on the workflow connection`; `has no sync_plan entity "<x>" (have: …)`; `uses unknown action "<key>"`. `all` / `*` fail that lookup. One entity per connection. Graph save still allows `all` / `*` (`validateConnectionSyncEntities`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| **Schedule**        | Deploy embeds `catalog_runtime` on the connection and registers the connection's `schedule` on LeoCron (`registerConnectionNode` when `isCatalogSource`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| **`run_trigger`**   | Accepts opted-in catalog connections (`RunTriggerNowTool`). The workflow must already be deployed. Other types still get `This connection cannot be run on demand`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| **Watermark**       | First tick with no checkpoint pages from the package `backfill_start` (`window_page` default `1900-01-01T00:00:00.000`). ID and time-window cursors resume the saved cursor across runs. Numbered-page snapshots (`query_page` or `query_page_link_next` with `page_query_param`) clear the page cursor when the snapshot completes (`caught_up`). On load, `caught_up` ignores a stale page number from an older completed checkpoint, so the next scheduled run starts at page 1 without a manual reset. A run that stops early keeps the next page from the last successful flush and resumes there; a stop before that flush can replay uncommitted work. Checkpoint `{cursor, last_sync_at, caught_up, package_version}` in native store namespace `incremental`, key `connection_id:entity`, saved only after producer flush. Paging stops when caught up or the Lambda time budget is low. |
| **Re-backfill**     | Set `backfill_reset_token` on the connection (`backfill_reset_token`, `ingestion_config.backfill_reset_token`, or `configuration.backfill_reset_token`) and **redeploy** so the token is on the bot's embedded config. A first-ever token on a connection that already has a checkpoint drops the saved cursor once. MongoDB MCP `reset_backfill` does **not** apply (namespace `backfill`, MongoDB-only).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| **Template change** | The package is copied onto the connection at deploy. A template/package change takes effect only after the workflow is redeployed. The runtime Lambda does not read the template bucket.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |

## Project-owned connector packages (rest-api)

Inbound rest-api source connections that carry `configuration.project_package`
run on this scheduled catalog runtime. Full operator instructions:
[docs/workflows/project-connector-packages.md](../../../../docs/workflows/project-connector-packages.md).

Pack offline from the platform checkout with
`pnpm exec tsx scripts/pack-project-connector.ts <dir> <entity>`. Stdout is
`{ "project_package": ... }`. Stderr prints the HTTPS origin, version, and
SHA-256 digest. Merge that object into the inbound rest-api source connection's
`configuration` with a matching `sync_entity`,
`ingestion_config.runtime_memory_mb` set to `512`, and
`ingestion_config.schedule`.

Bind a dedicated organization rest-api connector for the target instance. Set
`custom_settings.base_url` to the exact HTTPS origin without a trailing slash,
and set `custom_settings.project_package_project_id`,
`custom_settings.project_package_instance_id`, and
`custom_settings.project_package_sha256` to the reviewed values. Supply
protected `api_key` and `password` parameter store references. A versioned
deploy replicates those references as `username` and `password`.

Deployment guards:

- `catalog_runtime` on the connection configuration, or
  `entity_config.catalog_runtime`, is reserved for deployment
  (`catalog_runtime is reserved for deployment`).
- A bound connector whose `custom_settings` include `project_package_sha256`
  rejects a connection that omits `project_package`
  (`This connector requires project_package`).
- Deploy requires a versioned deployment and the shared connectors runtime.

The supported subset is a same-origin JSON POST bearer-token login and a
static-path paginated GET (`query_page`). These notes are from development code
and unit tests (unverified on a live instance).

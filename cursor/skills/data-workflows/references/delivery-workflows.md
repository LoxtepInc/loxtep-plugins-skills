<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Delivery workflows (Flow D) — full reference

Load this when you author an outbound delivery workflow: Target
`delivery_config` keys (Postgres, `mongodb-destination`), transforms between
head and Target, delivery grants, and the copy-paste bundle.

### Flow D — Delivery workflow with Target connection (S3)

Outbound flows use **`workflow_type: "delivery"`** (never `consumption`). Author
a **Target** connection in `save_workflow_bundle`, then `deploy_workflow`. List
delivery workflows with `list_workflows`.

**CLI methodology (code-first):**

```bash
loxtep ingest create …        # Trigger at ingest head
loxtep transform create …     # optional reshape
loxtep delivery create …      # Target at delivery tail (writes local package)
loxtep lint
loxtep push                   # sync local → workspace (repo-led: after commit + push)
loxtep deploy
```

**MCP methodology (primitives):**

1. Ensure source data product exists and is deployed (`get_data_product` /
   `list_data_products`).
2. Ensure destination **connector** exists (`connect-external-system` →
   `connector_id`).
3. `get_entity_schemas` with `pattern: "delivery"`.
4. Compose delivery bundle locally under `workflows/{workflow_id}/`:
   - `workflow.json` with `"workflow_type": "delivery"`
   - Head: a **`data-product-trigger`** connection that references the published
     product (`source_data_product_id`: data product id (UUID); a name is
     rejected). Do **not** put a `data-products` entity at the head — that would
     take ownership of the publisher's product node.
   - Tail: **Target** `connections/{id}.json` with `connector_id`,
     `connector_mode: "outbound"`, and write policy on **`delivery_config`**
     (`table` or alias `destination_table`, `write_mode`, upsert `primary_key`,
     `insert_batch_size`, stream-read `batch_size`, `conflict_update`, optional
     `write_concurrency` / `pool_size`, optional `column_bind_kinds`, optional
     `source_operation_field`). Postgres outbound does **not** read `dest_table`
     (that alias is for other providers). Unset `insert_batch_size` defaults to
     **1000**; stream-read `batch_size` is not applied to SQL INSERT chunking on
     this path. INSERT statements are also capped at
     `floor(65535 / column count)` rows. Auth/transport stay on the org
     connector — do **not** put write-policy keys under `configuration`. Omitted
     `write_mode` defaults to `upsert`. An unrecognized `write_mode` is refused
     at save (`invalid_write_mode`, allowed values `append`, `upsert`,
     `replace`) and throws at delivery — it does not write rows.
     `insert_batch_size` is an integer from 1 to 10000. When it is unset, save
     writes the documented default **1000**. A value outside that range,
     including 0, is refused at save (`invalid_insert_batch_size`) and throws at
     delivery. The same resolver serves the org-connector insert action
     (`custom_settings.insert_batch_size`) and this Target. A per-call
     `options.batch_size` is an insert override with the same rules. Stream-read
     `batch_size` is never the INSERT size. For a Postgres destination with
     stream `batch_size` greater than 1, the reader also stops at a fixed **~2
     MiB** byte budget (whichever first); that budget is not user-configurable.
     `write_concurrency` is an integer 1–32 (unset is **1** at delivery; save
     does not fill this default). Out of range is refused at save and throws at
     delivery. Unset `pool_size`, or a value that is not a number, is **max(2,
     write_concurrency)**; an explicit number that is not an integer, or a value
     smaller than `write_concurrency`, throws at delivery (not range-checked at
     save). Per-destination `primary_key` lanes keep per-key order /
     last-write-wins; each lane commits on its own. `column_bind_kinds` maps
     destination columns to `sql_array`, `json`, or `scalar`. When set it is
     used on every batch and the catalog lookup is skipped; unlisted columns
     bind as scalar; unset keeps the catalog lookup. An invalid map is refused
     at save and throws at delivery. Optional `source_operation_field` values
     are `insert`/`backfill`/`update`/`replace`/`delete` (untagged = insert).
     The field is stripped from SQL and is not allowed in `primary_key`. It
     requires `write_mode` upsert, a `primary_key`, and no `column_mapping` /
     `conflict_update` / `stale_guard_column` / `update_columns` (throws at
     delivery; save only checks a nonempty string). Tombstones delete.
     `update`/`replace` skip matching rows whose supplied non-key columns are
     unchanged (no update and no insert, so destination row triggers do not
     fire), update changed matching rows, and insert only missing keys. A
     key-only `update`/`replace` does not write existing rows and inserts only
     missing keys. Other live rows insert and refresh changed conflicts. A
     `delete` that still carries a live document is written.
   - **`mongodb-destination`** (alias `mongodb_destination`) is an outbound
     Target: `connector_type: "mongodb-destination"`,
     `connector_mode: "outbound"`. It runs in the customer VPC on
     `connectors-private`. Credentials are SSM refs
     (`custom_settings.connection_string`, optional `custom_settings.tls.ca`).
     Set `configuration.custom_settings.database`. `delivery_config` keys:
     `collection` (required); `key_fields` (default `["_id"]`; any other key
     needs a unique non-partial index on exactly those fields, checked on every
     batch); `revision_field` (default `"_loxtep_revision"`, cannot be a key
     field); `soft_delete_field` (default `"_deleted"`, cannot be a key field);
     `delivery_enabled` (default `false` — the reader registers paused until
     `true`; if it is resumed while `false`, events fail to the error queue and
     nothing is written). Execution is `single` or unset, or `partitioning` with
     one instance per partition, `dynamic_fanout` off, and `key.fields` under
     `key.` whose `on_missing` is not `"event_id"`. Deploy refuses every other
     layout (`NodeExecutionValidationError`). Extended JSON event contract
     (`upsert`, `patch`, `soft_delete`, `delete`), handoff via
     `set_node_checkpoint`, rollback, and Stage verification:
     [`docs/connectors/mongodb-destination.md`](../../../../docs/connectors/mongodb-destination.md).
   - Optional transforms between head and Target. When present, the Target’s
     `upstream_entity_id` / `upstream_entity_type` must point at the last
     transform (not the trigger). Deploy registers source connections, then
     mid-graph producers by upstream order, then the Target (and any other
     consumer connection) reading that producer’s output queue. Delivery grant
     embedding walks that chain back to the trigger’s `source_data_product_id` —
     do not expect the transform id itself to be the grant key.
5. `save_workflow_bundle` (`dry_run: true` → fix → persist). On a repo-led
   project (`workspace_mode: "repo"`) stop at the dry run, then commit → push →
   sync (SKILL.md, Repo-led projects).
6. **Delivery grants (required for outbound writers):** declare
   `grants/{grant_id}.json` (or `project_files` / `save_delivery_grant`) with
   `data_product_id`, consumer (`party_subject_type` + party id — e.g. domain,
   or `consuming_project_id` when the principal is one consuming project; that
   id differs from the containing `project_id`), `access_method` (e.g.
   `export`), and destination `connection_id`. Per-env destinations are
   `destination_overlays[]` on that grant (prefer `environment_key`) and/or
   `.loxtep/delivery-grant-instance-overlays.json`. Save materializes the
   subscriber into `data_product_subscribers`. Deploy upserts the overlay that
   matches the target env and fails closed when a declared grant omits that env.
   Prefer MCP `list_delivery_grants` / `get_delivery_grant` /
   `save_delivery_grant` / `update_delivery_grant` over direct REST grant calls.
7. `deploy_workflow` (Flow H) — embeds the active grant into outbound Target
   writers (D6). Grant changes need a redeploy to refresh the writer snapshot.

**Copy-paste MCP (`dry_run: true` first).** Paths are relative to
`workflows/{workflow_id}/`. Do not prefix `files` keys with `workflows/{id}/`.
Do not set top-level `role: "Target"`.

```json
{
  "operation": "save_workflow_bundle",
  "project_id": "44444444-4444-4444-8444-444444444444",
  "dry_run": true,
  "files": {
    "workflow.json": {
      "workflow_id": "11111111-1111-4111-8111-111111111111",
      "organization_id": "33333333-3333-4333-8333-333333333333",
      "project_id": "44444444-4444-4444-8444-444444444444",
      "name": "Customer webhook delivery",
      "template_id": "990e8400-e29b-41d4-a716-446655440000",
      "workflow_type": "delivery",
      "domain_id": "55555555-5555-4555-8555-555555555555",
      "status": "active",
      "created_at": "2026-10-26T00:00:00.000Z",
      "updated_at": "2026-10-26T00:00:00.000Z"
    },
    "connections/11111111-1111-4111-8111-111111111201.json": {
      "connection_id": "11111111-1111-4111-8111-111111111201",
      "organization_id": "33333333-3333-4333-8333-333333333333",
      "project_id": "44444444-4444-4444-8444-444444444444",
      "workflow_id": "11111111-1111-4111-8111-111111111111",
      "key": "from-customer-360",
      "name": "From customer_360",
      "type": "data-product-trigger",
      "status": "active",
      "upstream_entity_id": null,
      "configuration": {
        "source_data_product_id": "66666666-6666-4666-8666-666666666666"
      },
      "created_at": "2026-10-26T00:00:00.000Z",
      "updated_at": "2026-10-26T00:00:00.000Z"
    },
    "connections/11111111-1111-4111-8111-111111111202.json": {
      "connection_id": "11111111-1111-4111-8111-111111111202",
      "organization_id": "33333333-3333-4333-8333-333333333333",
      "project_id": "44444444-4444-4444-8444-444444444444",
      "workflow_id": "11111111-1111-4111-8111-111111111111",
      "key": "customer-webhook-target",
      "name": "Customer webhook target",
      "type": "webhook",
      "status": "active",
      "connector_id": "77777777-7777-4777-8777-777777777777",
      "connector_mode": "outbound",
      "upstream_entity_id": "11111111-1111-4111-8111-111111111201",
      "upstream_entity_type": "connections",
      "configuration": {
        "method": "POST",
        "headers": { "X-Source": "loxtep" }
      },
      "delivery_config": {
        "endpoint_url": "https://app.example.com/hooks/customer-update"
      },
      "created_at": "2026-10-26T00:00:00.000Z",
      "updated_at": "2026-10-26T00:00:00.000Z"
    }
  }
}
```

Then grant (`data_products:manage`) and deploy:

```json
{
  "operation": "save_delivery_grant",
  "project_id": "44444444-4444-4444-8444-444444444444",
  "grant_id": "11111111-1111-4111-8111-111111111203",
  "data_product_id": "66666666-6666-4666-8666-666666666666",
  "party_subject_type": "domain",
  "domain_id": "55555555-5555-4555-8555-555555555555",
  "access_method": "webhook",
  "connection_id": "11111111-1111-4111-8111-111111111202",
  "status": "active"
}
```

```json
{
  "operation": "deploy_workflow",
  "project_id": "44444444-4444-4444-8444-444444444444",
  "workflow_id": "11111111-1111-4111-8111-111111111111"
}
```

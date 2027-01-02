<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Enrichment, SQL derivation and multi-supplier fan-in

Load this when the workflow reads another data product (`data-product-trigger`
head), uses `zip_arrays` / `explode_array`, runs a SQL `query_trigger`, or
merges several suppliers.

### Flow F — Enrich/stage from an existing data product (enrichment workflow)

To build a **derived/staging** data product whose source is **another data
product** (e.g. dbt-style staging over an ingested product), the workflow is
`workflow_type: "enrichment"` and its **head node must be a
`data-product-trigger` connection**.

Canonical reference:
[`docs/workflows/cross-workflow-enrichment.md`](../../../../docs/workflows/cross-workflow-enrichment.md).

**Required configuration (trigger connection only):**

| Field                                  | Required | Notes                                      |
| -------------------------------------- | -------- | ------------------------------------------ |
| `type` / `connector_type`              | yes      | `data-product-trigger`                     |
| `configuration.source_data_product_id` | yes      | data product id (UUID); a name is rejected |

**Anti-patterns (do not use):**

- **`configuration.source_queue`** — ignored at deploy; validation rejects it.
- **Plain `data-products` head node** — logical only; no runtime queue feeds
  transforms.
- **`sdk` connection as source** — producer only; does not read another
  product's stream.
- **Deploy enrichment before source DP** — bound queue comes from the producing
  workflow's deploy.
- **Inline multi-supplier fan-in inside ingestion** — ingestion allows one tail;
  use Flow I instead.

1. **Deploy the producing (ingestion) workflow first** and confirm the source
   data product has `deployment_bindings.queue_name` (`get_data_product` or
   `get_runtime_mapping` on the ingestion workflow).
2. **`get_entity_schemas`** with `pattern: "enrichment"`.
3. Compose enrichment bundle: `data-product-trigger` connection + transforms +
   sink `data-products` node; wire `upstream_entity_id` chain. When the sink has
   effective quality rules and no declared quality-rules node, deploy adds one
   in memory. Declare `quality-rules/{id}.json` only to choose that node, or
   when deploy warns that it could not identify the writer of the sink's output
   queue. Point a declared node at that writer.
4. **`save_workflow_bundle`** (`dry_run: true` then persist).
5. **Deploy enrichment** (`deploy_workflow`).

The **`data-product-enrichment`** workflow template scaffolds this exact shape:
https://github.com/LoxtepInc/loxtep-project-template
(`templates/workflows/data-product-enrichment/`) (default transform: built-in
`derived_columns`).

**`zip_arrays`** — use when a source (e.g. Open-Meteo) returns parallel arrays
under one object (`daily.time`, `daily.temperature_2m_max`, …) and the product
needs one event per index. Config: `source_path`, `index_field`, optional
`index_as`, `include_fields`, `carry_fields`, and optional `primary_key` (a
non-empty list of unique field names). `source_path` may be dotted
(`hourly.data`); runtime and schema inference both walk that path. Schema
inference refuses instead of inventing `{type:'string'}` columns when the path
is missing or not an object, a carry field is missing, or a listed field is
missing, not an array, or an array without an `items` schema
(`SOURCE_PATH_MISSING`, `SOURCE_PATH_NOT_OBJECT`, `CARRY_FIELD_MISSING`,
`FIELD_MISSING`, `FIELD_NOT_ARRAY`, `SCHEMA_ITEMS_MISSING`). A deployed
transformer whose stored `input_schema` is stale fails on those codes (event
goes to the error path) instead of passing a bogus schema. `primary_key` names
output fields (`carry_fields`, `index_as`, or a zipped array) whose values, in
list order, are joined with `|` into `lx__id` on each emitted event (latitude +
longitude + `obs_date` → `40.71|-74.01|2026-01-01`). Key parts may be any
scalar: string, finite number, boolean or bigint. Objects and arrays are
refused, and so are missing, blank, non-finite and `|`-containing parts. A null
carry field is refused as `CARRY_FIELD_NULL` before key stamping — even when
that field is listed in `primary_key` (not `PRIMARY_KEY_PART_MISSING`). A null
on a zipped array used as a key part is still `PRIMARY_KEY_PART_MISSING`. If an
upstream event already carries `lx__id`, you must declare `primary_key` —
without it the split is refused (`LX_ID_WITHOUT_PRIMARY_KEY`). Carrying or
zipping `lx__id` itself is refused (`LX_ID_CARRIED`). With `primary_key` it also
refuses a listed field that is not an output field, and duplicate stamped keys
across emitted events. An incoming `lx__id` is accepted when it equals the
stamped key. It is refused only when it disagrees. All of those refusals, plus
mismatched lengths, missing/non-array fields, an empty index, null or duplicate
index values, mixed-type index values (`INDEX_MIXED_TYPES`), and a
present-but-null carry field (`CARRY_FIELD_NULL`), go to the error queue — no
silent drop. Preview (`loxtep_build` `preview_transform` and
`POST /workflows/projects/{project_id}/preview/transformation`) returns those
labelled refusals as `transformed_event: null` and
`errors: [{ message, code, field }]` (REST HTTP 200) instead of a generic
failure or 500. MCP `preview_transform` takes optional `instance_id` and, when
`transform_config` is omitted, reads the saved node from that instance workspace
(the same workspace `get_workflow_graph` reads). Omit `instance_id` to use the
session or project binding; an ambiguous dedicated instance is refused. REST
preview has no instance selection. `explode_array` cannot zip parallel arrays:
it splits one array field and copies the others whole.

**`explode_array`** — one event per element of a single array field. Set
`operation_config.on_empty` (`drop` | `keep_original` | `error`); it is required
and has no default. Missing or unknown `on_empty` is refused at validation
(`INVALID_CONFIG` from `validateTransformConfig`, `save_workflow_bundle`,
`TransformService.execute`) and at runtime (`ON_EMPTY_REQUIRED` from
`explodeArray`). `drop`: empty array emits no events (`dropped: 1`,
`drop_reason: 'empty_array'`; transformer logs `Transformer dropped events`).
`keep_original`: the source event passes through unchanged. `error`: refused
with `EMPTY_ARRAY` (event goes to the error path). A non-array `field` fails the
event (`INVALID_TYPE`); it does not pass through with `errors[]`.
`preview_transform` (MCP optional `instance_id`; REST preview has no instance
selection): `drop` on empty → `transformed_events: []`, `event_count: 0`;
`keep_original` → the source event as the one `transformed_events` item;
`error`, `INVALID_TYPE`, and missing `on_empty` throw (`success: false`; REST
422). `TransformService` wraps those runtime `ExplodeArrayError` codes as
`EXECUTION_ERROR`. Minimal config:

```json
{
  "transform_type": "explode_array",
  "operation_config": { "field": "items", "on_empty": "drop" }
}
```

**`filter`** — keep or drop one event with a JavaScript expression.
`operation_config.condition` is that expression, compiled with `event` in scope
(`new Function('event', 'return ' + condition + ';')`). A truthy result passes
the event through unchanged. A falsy result drops it (`data: []`, warning
`Event did not pass filter condition`). `preview_transform` and REST
`POST /workflows/projects/{project_id}/preview/transformation` report a drop as
`transformed_events: []` and `event_count: 0`. A throw or a compile failure
throws `EXECUTION_ERROR` (`Filter condition evaluation failed: …`).
`TransformService.execute` rethrows that as `TransformServiceError`
(`code: 'EXECUTION_ERROR'`). At runtime the original event goes to the error
queue and the bot continues through the rest of the batch. `preview_transform`
and that same REST preview reject with `TransformServiceError`
(`code: 'EXECUTION_ERROR'`). Minimal config:

```json
{
  "transform_type": "filter",
  "operation_config": { "condition": "event.status === 'active'" }
}
```

**`execute_code_function`** — custom JavaScript for one event. The body compiles
as an async function of `(event, parameters)`, so `await` and a returned promise
or thenable settle before the event is emitted. A returned non-array object
replaces the event data. A returned primitive or array is stored on
`event._result`. Returning `undefined` or `null` keeps in-place mutations to
`event`. A throw, a rejected promise, or a result that does not settle within 30
seconds fails that event only with `EXECUTION_ERROR`
(`Code execution failed: …`). At runtime the original event goes to the error
queue. `preview_transform` and REST
`POST /workflows/projects/{project_id}/preview/transformation` reject with
`TransformServiceError` (`code: 'EXECUTION_ERROR'`). Bot batching, read
checkpoints, and write checkpoints are unchanged. Saved connector credentials,
secret values, and authenticated API clients are not provided. The code can use
only `event`, `parameters`, and globals already in the process (`AsyncFunction`,
not a full sandbox). `parameters` is optional. Minimal config:

```json
{
  "transform_type": "execute_code_function",
  "operation_config": {
    "code": "return Promise.resolve({ ...event, enriched: true });",
    "parameters": { "label": "enriched" }
  }
}
```

See `get_entity_schemas` → transformation `transform_type` enum and GET
`/workflows/transforms/types`.

Scenario 2 runbook (transform derivation → queryable sink):
[`docs/runbooks/transform-enrichment-scenario-2.md`](../../../../docs/runbooks/transform-enrichment-scenario-2.md).

#### Flow F+ — SQL derivation (`query_trigger`, D14)

For **on-demand / scheduled SELECT** over warehouse catalog views (not per-event
transforms, not Store projections):

**Shape:** enrichment workflow with `trigger.query_trigger` (no
`data-product-trigger`, no `sql_materialize` transform — that type was removed).
Deploy registers the instance producer; rows land on the first-hop / sink queue
and follow the normal rstreams → transform-to-iceberg path. Pin every current
product the SELECT reads: `data_product_id` plus optional
`input_data_product_ids` (unique UUIDs; must not include `data_product_id`).
Preview does not write.

**Mode (`query_trigger.mode`, default `snapshot`):**

- `snapshot`: the SELECT returns the full result. Rows upsert by `lx__id` and
  sink keys the SELECT no longer returns are withdrawn.
- `incremental`: the SELECT returns only changed rows. It must use both
  `{{from}}` and `{{to}}`, unquoted, and needs
  `incremental: { start_at, max_window?, overlap? }`. Rows upsert; nothing is
  withdrawn. Each run reads one window, and `overlap` defaults to `1 hour`.
  Change `start_at` and redeploy to reload. Rows deleted at the source stay.
- `stream`: every row is its own event with `lx__run_id` and `lx__run_at`.
  Nothing is compared or withdrawn, and the sink needs no Iceberg table. A
  retried run can repeat events.

Never put a changed-rows-only SELECT in `snapshot` mode: every row it leaves out
is withdrawn from the sink.

`save_workflow_bundle`, entity saves and Studio refuse a mode that does not fit
its query or settings. To try a mode before saving it, pass `mode` (and
`incremental` for that mode) to `preview_query_trigger`; the saved workflow does
not change. In Studio, open the flow and select its SQL query card.

**Unique identifier (refuse the call):** `preview_query_trigger` and
`run_query_trigger` concatenate the source values named by `primary_key` with
`|` into `lx__id` (city + obs_date → `Austin|2024-06-15`). Do not concatenate
blanks into a fake `lx__id` (`Austin|`). `query_trigger.primary_key` is that
source-field list for the SQL trigger. It does not set the product storage key.

`preview_query_trigger` checks those values on the rows in its sample. The
sample is 20 rows unless you pass `limit` (1 to 100). It refuses the call when
any of those rows has a missing, empty, `null`, or object key value.
`run_query_trigger` checks the first 20 rows the query returns before it
starts the registered bot. When identifier fields or values are refused, the
error is the full reason. It begins `Materialize refused: event has no viable
unique identifier already set.` A failed, partial, or refused inspect is that
one read and does not start the bot. The bot then runs the full query. A row
past those 20 with a missing, empty, `null`, or object key value is skipped.
In `snapshot` mode, withdrawal is then refused (`refusing to withdraw sink
keys after an incomplete identity set`).

The product storage key is one identity. Fields marked `is_primary_key`,
`schema.key` (that same list, in field order), and the primary entity
`natural_key` (those names joined with commas) name the same fields. Applying a
shape writes `schema.key`. A semantic binding or a contract does not. The
Iceberg writer joins those source values with `|` and stores the row under
`lx__id`. `lx__id` is not a field to pick. When `schema.key` is absent, the
`is_primary_key` flags are the key. A fielded schema with neither fails PUT,
Iceberg enable, sync, and rebuild. A `schema.key` that disagrees with those
flags is rejected. Do not invent a uniqueness column, fill in a missing value,
or coerce an empty date to `1970-01-01` / unix 0.

1. Author an enrichment workflow with
   `trigger.query_trigger: { data_product_id, input_data_product_ids?: [other current product UUIDs the SELECT reads], query: "SELECT city, obs_date, temp_max FROM ...", primary_key: ["city","obs_date"], schedule?: "rate(1 hour)" }`.
   `primary_key` names source values concatenated into `lx__id`. Do not SELECT
   an `id` column as the key. `_eid` is only the queue event id — never the
   business key. `input_data_product_ids` must not include `data_product_id` or
   duplicates. At registration/deploy every warehouse table the SQL reads must
   be pinned (`data_product_id` or `input_data_product_ids`), else
   `Warehouse table "<name>" is data product <id> and was not pinned. Include <id> in input_data_product_ids.`
   An unused pin fails:
   `Pinned data product <id> is not read by the SQL. Remove <id> from input_data_product_ids or reference its warehouse table.`
   The primary product must be read:
   `Primary data product <id> is not read by the SQL.` Deploy records
   `derives_from` lineage from the sink to each pinned input.
2. Template: https://github.com/LoxtepInc/loxtep-project-template
   (`templates/workflows/sql-query-enrichment/`).
3. Sink is a saved data product in the same project. On `deploy_workflow`, when
   that sink has no runtime queue and no queryable warehouse table yet, deploy
   creates the catalog row and the runtime sink queue, enables Iceberg from the
   saved product schema and the target instance, then registers the query
   trigger. Do not call `enable_iceberg_table` or create the sink table before
   that first deploy. When the saved schema has no fields, top-level fields come
   from `schema.targetSchema.properties`. Nested object and array properties are
   skipped, and so are properties with no string type. If that yields no fields,
   Iceberg is not enabled and deploy continues. An unknown sink id is still
   refused
   (`sql_materialize sink <id> is not a queryable table in the warehouse catalog`).
   A sink that is already Iceberg-enabled is not enabled again. A failed enable
   fails the deploy with
   `Iceberg enable for query trigger sink <id> stopped: <reason>` and does not
   retry or poll. These skips do not fail the deploy:
   `duckdb_table_not_iceberg`, `warehouse_primary_sink`, `already_queryable`.
4. **`save_workflow_bundle`** → **`deploy_workflow`** (registers query_trigger
   producer, not shared `transformers-*`). Enable Iceberg on each source you
   will scan before running the query. Existing query-trigger workflows must be
   redeployed after this release so the sink is baked into `warehouse_tables`.
5. **`preview_query_trigger`** (dry SELECT sample) then **`run_query_trigger`**
   (emit rows to the sink queue) or wait for the cron schedule. Both read the
   workflow from the selected instance workspace. Optional `instance_id` picks
   it; omitted uses the session or project binding. Load failure:
   `Failed to load workflow <id> on instance <id|(none)>`.
   `preview_query_trigger` refuses when a sampled row's `primary_key` value is
   missing, empty, `null`, or an object. `run_query_trigger` checks identifier
   values on the first 20 rows, and the error names the full reason (it begins
   `Materialize refused: event has no viable unique identifier already set.`).
   A failed, partial, or refused inspect does not start the bot. Rows past
   that sample with a missing, empty, `null`, or object key value are skipped
   by the bot run. In `snapshot` mode that skip refuses withdrawal
   (`refusing to withdraw sink keys after an incomplete identity set`). Both
   also refuse a warehouse read whose `status` is not
   `completed`: a parquet-fallback **partial** Iceberg read is
   `SQL preview refused a partial Iceberg read` (preview) or
   `Query trigger inspect refused a partial Iceberg read` (run) — the bot is not
   triggered. Other non-completed statuses (failed timeout, DuckDB
   `memory limit exceeded` as `query_error`, cancelled) return
   `SQL preview failed` / `Query trigger inspect failed` with the warehouse
   `error` string as `message`. Preview does not write. For `incremental` it
   reads a recent `sample_window`. In `snapshot` mode, scheduled materialize and
   `run_query_trigger` add or update rows by `lx__id` and withdraw sink keys the
   SELECT no longer returns (`deleted: true`). An empty SELECT withdraws every
   sink key. Withdrawal is refused after skipped rows
   (`refusing to withdraw sink keys after an incomplete identity set`). The run
   does not wipe Iceberg and does not reload the sink queue. A sink table that
   does not exist yet (first run) has nothing to withdraw. If the sink is not a
   queryable table in the baked catalog:
   `sql_materialize sink <id> is not a queryable table in the baked warehouse catalog; redeploy the workflow`
   or
   `sql_materialize withdrawal for sink <id> requires warehouse_tables baked at deploy`.
6. Verify with **`execute_query`** on the sink data product. In `snapshot` mode,
   keys the SELECT no longer returns are withdrawn, not left in place.

Glossary: **Projection** (entity Store) ≠ **SQL derivation** (`query_trigger`) ≠
**per-event transform** (`filter` / `map` / …).

Runbook:
[`docs/runbooks/sql-materialize-scenario-3.md`](../../../../docs/runbooks/sql-materialize-scenario-3.md).

### Flow I — Multi-supplier fan-in (one enrich workflow per supplier)

When multiple external suppliers feed a shared consumer data product:

1. **One ingestion workflow per supplier** (connector → … → raw/source DP).
2. **One enrichment workflow per supplier** with its own `data-product-trigger`
   reading that supplier's source DP (`source_data_product_id` only).
3. **Separate projection/merge workflow or consumer DP** for the unified view —
   do not add multiple tails or inline fan-in inside a single ingestion graph.

See
[`docs/workflows/cross-workflow-enrichment.md`](../../../../docs/workflows/cross-workflow-enrichment.md)
for bound-queue semantics and deploy order.

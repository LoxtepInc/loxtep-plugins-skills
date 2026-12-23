<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Event transport, batch size, memory and deploy tuning errors

Load this when you set `runtime_settings`, `batch_size` or `runtime_memory_mb`, or deploy fails with `InvalidNodeRuntimeTuningError`, `NodeRuntimeTuningUnavailableError` or `CONNECTION_FIELD_CONFLICT`.

## Tune event transport, batch size, and memory

Set these on the **entity JSON** (bundle file), then `save_workflow_bundle` →
`deploy_workflow`. `get_entity_schemas` lists the same fields. A set value that
deploy cannot honor **fails the deploy** — it does not warn and default.

A connection `ingestion_config.batch_size` outside 1–10000 is also refused at
lint (`get_entity_schemas` / `connection.json`) and at `save_workflow_bundle`:
`ConnectionFieldConflictError`, code `CONNECTION_FIELD_CONFLICT`, field
`ingestion_config.batch_size`, message
`{who}: invalid batch_size {json}; expected an integer from 1 to 10000` (`who`
is `connection <connection_id>` or `connection`). Unset or null still passes.
Save refuses `configuration.batch_size` outright
(`assertNoWritePolicyKeysOnConfiguration`; use `ingestion_config.batch_size` or
`delivery_config.batch_size`). Only `ingestion_config.batch_size` is
range-checked at lint/save. Deploy range-checks `configuration.batch_size` only
on bundles saved before that refusal.

| Field                                             | Valid values                                          | What it controls                                                                                                                                                                                         |
| ------------------------------------------------- | ----------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `runtime_settings.event_writer.transport_mode`    | `default`, `fast`, `volume`                           | Event output and error write transport                                                                                                                                                                   |
| `runtime_settings.event_writer.chunk_bytes`       | integer, minimum 1                                    | Durable-mode file target size in bytes (`s3Opts.size`). Unset uses the platform default                                                                                                                  |
| `runtime_settings.event_writer.flush_ms`          | integer, minimum 1                                    | Durable-mode flush interval in milliseconds (`s3Opts.time` and `chunkTime`). Unset flushes once at the end of each run                                                                                   |
| `runtime_settings.event_writer.sections_per_file` | integer, minimum 1                                    | Durable-mode sections per file (`s3Opts.sectionCount`). Unset uses the platform default                                                                                                                  |
| `runtime_settings.timeout_threshold`              | number **> 0 and ≤ 1**; default **0.85**              | Transformation-only. Fraction of remaining Lambda time available for processing before shutdown. Invalid values fail registration. Redeploy of that entity JSON keeps a set value. There is no CLI flag. |
| `batch_size`                                      | integer **1–10000**                                   | Events per runtime handler call                                                                                                                                                                          |
| `runtime_memory_mb`                               | **256**, **512**, **1024**, **2048**, or **`custom`** | Runtime memory tier                                                                                                                                                                                      |

Transport modes have deliberate tradeoffs: `default` is durable, balanced, and
recommended; `fast` has the lowest latency but may cost more; `volume` is for
sustained high throughput and introduces delivery lag. The mode applies to the
entity's normal outputs and native error/quarantine/acknowledgement writes.
Omitting it selects `default`.

### Where to put the fields

Put `runtime_settings.event_writer` (`transport_mode`, and the durable-mode
flush fields `chunk_bytes`, `flush_ms`, `sections_per_file`) at the **top
level** of `transformations/{id}.json`. Put transformation-only
`runtime_settings.timeout_threshold` on that same top-level `runtime_settings`
object (not on connections). On a connection, put the event-writer object at
`configuration.runtime_settings.event_writer` in `connections/{id}.json` —
deploy flattens `configuration` into the runtime entity config and does not copy
a connection's top-level `runtime_settings`. CLI workflow scaffolds accept
`--transport-mode default|fast|volume`. There is no `--timeout-threshold` flag.
MCP agents read the accepted shape from `get_entity_schemas`, then persist it
with `save_workflow_bundle`.

| Entity         | Batch/memory location                                                                                                                                                                                                                                                                                                                                                                                                                                    | Unset `batch_size`                                                 | Unset `runtime_memory_mb`                                                                                                                 |
| -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------- |
| Transformation | Top-level on `transformations/{id}.json`                                                                                                                                                                                                                                                                                                                                                                                                                 | 300, except `transform_type: "route"` registers none (SDK default) | Derived from `transform_type` (see below). Registers on shared `transformers-{mb}`.                                                       |
| Validation     | Top-level on `validations/{id}.json`                                                                                                                                                                                                                                                                                                                                                                                                                     | 300                                                                | Shared runtimes segment resolvable: `connectors-256`. Otherwise `validation-handler`.                                                     |
| Quality rule   | Top-level on `quality-rules/{id}.json`                                                                                                                                                                                                                                                                                                                                                                                                                   | 300                                                                | Same as validation, except the legacy Lambda is `quality-rule-handler`.                                                                   |
| Connection     | Batch: `ingestion_config.batch_size` (lint/save range-check). Save refuses `configuration.batch_size` (`assertNoWritePolicyKeysOnConfiguration`; use `ingestion_config.batch_size` or `delivery_config.batch_size`). Older saved bundles: deploy reads `configuration.batch_size` first (`connectionConfig.batch_size ?? nested?.batch_size`) and range-checks it. Memory: `ingestion_config.runtime_memory_mb` (same key on `configuration` also works) | 100                                                                | Public: `connectors-256` when a shared segment is available; otherwise `connection-handler`. Customer VPC stays `connectors-private-512`. |

A Postgres outbound Target with stream-read `delivery_config.batch_size` greater
than 1 also ends a batch at a fixed **~2 MiB** byte budget (whichever first).
That budget is not user-configurable. See the Postgres `delivery_config` keys
above (`write_concurrency`, `pool_size`, `column_bind_kinds`,
`source_operation_field`).

Unset transformation memory is 1024 for `execute_code_function`,
`derived_columns`, `concatenate_columns`, `explode_array`, `zip_arrays`,
`array_to_column`, and `route` with `prepare`; 512 for `parse_json`,
`xml_to_json`, `extract_json_path`, `regex_extractor`, `flatten`, and `filter`;
otherwise 256. Derived unset never selects 2048.

A **set** numbered `runtime_memory_mb` (**256**, **512**, **1024**, or **2048**,
including explicit **256**) registers on `connectors-{mb}` (public connections,
validations, quality rules) or `transformers-{mb}` (transformations). A shared
runtimes Lambda is available when the instance has
`connection_details.runtimes_stack_identifier` **or** deploy can derive
`organization_id` + `instance_id`.

`"custom"` is valid on those same fields. Deploy forwards it when the instance
already has an operator-configured memory override for that family
(`connectors`, `connectors_private`, or `transformers`): an integer from 256
to 10240. Shared and multitenant instances skip the runtimes template patch
(`Shared instance — runtimes already deployed on platform stack, skipping`), so
they do not apply overrides and `"custom"` fails on them. There is no separate
shared-instance error name.

With no override, deploy throws `NodeRuntimeTuningUnavailableError`. `{who}` is
`{entity_type} {entity_id}` when the entity id is present, otherwise
`{entity_type}`:

```text
{who}: runtime_memory_mb "custom" requires connection_details.runtime_memory_overrides.{family} set to an integer from 256 to 10240; refusing silent fallback to a legacy handler
```

When an override is stored and the runtimes stack has no matching custom
function, Lambda lookup throws:

```text
Could not resolve a deployed Lambda for {surface}/{typeSlug}/custom in runtimes stack '{stackName}'.
```

The same lookup for a numbered tier uses `{mb}MB` in place of `custom`. A
customer-VPC connector network miss is:

```text
Could not resolve connector network '{id}' at connectors-private-{memoryMb} ({wantedLogicalId}) in runtimes stack '{stackName}'.
```

A connection that requires a customer VPC (`network_binding` `customer_vpc` or
`private`, `require_private_network: true`, or connector type `mongodb`,
`mongodb-source`, or `mongodb-destination` (`mongodb_destination`)) registers on
`connectors-private`. Unset stays **512 MB** (`connectors-private-512`).
**256**, **512**, **1024**, and **2048** select that private tier. `"custom"`
uses the `connectors_private` override and is not replaced with 512. Any other
value throws:

```text
Customer-VPC connectors-private supports runtime_memory_mb 256, 512, 1024, 2048, or custom; requested {requested}
```

Probe and sample stay on `connectors-private-512`.

A query trigger (`trigger.query_trigger`) stays on `sql-materialize-1024` when
`runtime_memory_mb` is unset or **1024**. `"custom"` needs the operator
`sql_materialize` override. With no override the same
`NodeRuntimeTuningUnavailableError` is thrown and `{who}` is `query_trigger`.
Any other number throws `InvalidNodeRuntimeTuningError`:

```text
query_trigger: invalid runtime_memory_mb {json}; expected unset or 1024 (sql-materialize-1024). This runtime has no per-node tier; "custom" uses the instance sql_materialize override
```

Studio shows a Memory field with batch size. On ingestion it sits under Batch
size and writes `ingestion_config.runtime_memory_mb`. Connection,
transformation, validation, and quality-rule panels put Memory in Advanced.
Transformation, validation, and quality rule write top-level
`runtime_memory_mb`. The family is `connectors_private` when the connection
requires a customer VPC, `connectors` for other connections and for validations
and quality rules, and `transformers` for transformations. Standard choices are
256, 512, 1024, and 2048. Custom appears only when that family's override is a
number. Unset shows Default. A saved `"custom"` with an override shows Custom;
with no override it shows `Custom (unavailable)` and keeps `"custom"` — deploy
still fails with `NodeRuntimeTuningUnavailableError`. A saved number or string
that is not 256, 512, 1024, or 2048 shows as `{n} (saved)`. Any other saved
value shows `Invalid`. Pick a standard size or Default, or have an operator set
`connection_details.runtime_memory_overrides.{family}`. The help text is
`Memory for this step. Default leaves the size unchanged.` Default writes null.
Custom writes `"custom"`. Studio does not offer Memory on the query trigger.

### Deploy errors

| Error                               | When                                                                                                       | Fix                                                                                                                                                                                                                                                           |
| ----------------------------------- | ---------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `InvalidNodeRuntimeTuningError`     | A field is **set** but not a valid value (e.g. `batch_size` 0 / 10001 / `"lots"`, `runtime_memory_mb` 999) | Omit the field or set a value from the table above. For `ingestion_config.batch_size`, lint/save raise `CONNECTION_FIELD_CONFLICT` first. Save refuses `configuration.batch_size` outright. Deploy range-checks it only on bundles saved before that refusal. |
| `NodeRuntimeTuningUnavailableError` | `runtime_memory_mb` is **set** (including 256 and `"custom"`) and the required runtime is absent           | Supply `organization_id` + `instance_id` (or `runtimes_stack_identifier`), or omit `runtime_memory_mb`. `"custom"` also needs the family override above.                                                                                                      |

A connection throws `InvalidNodeRuntimeTuningError` for a set
`runtime_memory_mb` that is not 256, 512, 1024, or 2048. `"custom"` is not this
error:

```text
{who}: invalid runtime_memory_mb {json}; expected one of 256, 512, 1024, 2048
```

A transformation, validation, or quality rule throws
`InvalidNodeRuntimeTuningError` for a set value that is not 256, 512, 1024,
2048, or `"custom"`:

```text
{who}: invalid runtime_memory_mb {json}; expected one of 256, 512, 1024, 2048, or "custom"
```

`batch_size` outside 1–10000 throws that class with
`expected an integer from 1 to 10000`.

A set memory value, including explicit 256 and `"custom"`, with no shared
runtimes Lambda throws `NodeRuntimeTuningUnavailableError`:

```text
{who}: runtime_memory_mb {json} requires a shared runtimes Lambda (runtimes_stack_identifier or derivable organization_id + instance_id); refusing silent fallback to a legacy handler
```

Do not put `runtime_memory_mb` on the connection entity root — the connection
schema rejects unknown top-level properties. Use `ingestion_config`.

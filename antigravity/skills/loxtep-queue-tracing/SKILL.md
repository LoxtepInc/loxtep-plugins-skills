---
name: loxtep-queue-tracing
description:
  Trace rstreams bots and queues for deployment or data-flow failures. Use when
  debugging stuck workflows, missing events, bot checkpoints, or Observe/botmon
  empty results. Read queue events from the live runtime. Trace actions through
  the platform event queues to see what actually happened. Combines
  loxtep_observe (read_queue_events) with knowledge of queue naming conventions.
  User story S7 extension. See docs/skills-user-stories.md.
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/loxtep-queue-tracing/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Queue tracing for debugging (Customer MCP)

**Pattern:** Trigger an action → read the output/error queues → understand what
happened at the system level.

## When to use

- After a **deployment** fails or behaves unexpectedly
- When a **workflow execution** produces no output or errors silently
- When **data flow** stops at a node (connection, transform, validation,
  delivery)
- When you need to verify an **event was emitted** correctly
- Debugging **"nothing happened"** scenarios where logs are insufficient

## Prerequisites

- MCP auth (`loxtep-auth`)
- Access to `read_queue_events` on **`loxtep_observe`**
- Knowledge of the instance **namespace** — ask the user, or derive from CLI
  `loxtep instances stream-config` / REST stream-config / SDK
  `client.workspace.instances.get_stream_config`, not from MCP `list_instances`
- In Studio, Observe uses the selected instance. Pass that instance's
  `instance_id` on Observe calls. With no instance selected, deploy and Observe
  are refused. The banner is `Select an instance to deploy and observe.` See
  **`loxtep-deployments`**, Studio instance selector.

## Queue naming conventions

The platform uses predictable queue names. Given an instance namespace and
microservice:

### Deployment queues

| Queue pattern                                  | Contains                                                     |
| ---------------------------------------------- | ------------------------------------------------------------ |
| `{ns}-workflows-workflow-deployment-requested` | Deployment trigger events (workflow_id, instance_id, org_id) |
| `{ns}-workflows-workflow-deployment-errors`    | Deployment failures (error messages, stack traces)           |
| `{ns}-workflows-project-deploy-requested`      | Project-level deploy triggers (fans out to per-workflow)     |

### Workflow execution queues (per deployed workflow)

Queue names include a **microservice_id** (`w-{org4}-{inst4}-{proj8}-{wf8}`) and
container_id:

| Suffix pattern                           | Node type          | Contains                               |
| ---------------------------------------- | ------------------ | -------------------------------------- |
| `{msId}-queue-{containerId}-source`      | Connection input   | Raw ingested data from external system |
| `{msId}-queue-{containerId}-ingested`    | Connection output  | Parsed/normalized data                 |
| `{msId}-queue-{containerId}-transformed` | Transform output   | Transformed records                    |
| `{msId}-queue-{containerId}-validated`   | Validation output  | Records that passed validation         |
| `{msId}-queue-{containerId}-delivered`   | Consumption output | Records delivered to target            |
| `{msId}-queue-{containerId}-err`         | Any node error     | Failed records with error details      |

### System queues

| Queue pattern                              | Contains                                    |
| ------------------------------------------ | ------------------------------------------- |
| `{ns}-workflows-customer-workspace-events` | Workspace mutations (project/workflow CRUD) |
| `{ns}-workflows-github-sync-requested`     | GitHub sync events                          |
| `{ns}-workflows-notifications`             | User notifications                          |

## `read_queue_events` response (do this first)

`loxtep_observe` `read_queue_events` calls `GET /app/observe/search` and returns
the botmon search body under **`events`**, with paging fields added
(`next_cursor`, `has_more`, `limit`). The tool also repeats `next_cursor`,
`has_more` and `limit` at the top level. The scan walks the stream **forward**
from `eid` (default: about 60 minutes before now). Matching events are appended
in that scan order — not reverse chronological, and not "most recent first."

On success the tool data looks like:

```json
{
  "queue_name": "lxappdev-workflows-workflow-deployment-errors",
  "search_eid": "z/2026/10/19/05/56/1792389360123-0000000",
  "instance_id": "9c5a188a-8e71-4bf7-b83c-362cc0e6d9bd",
  "events": {
    "results": [],
    "resumptionToken": null,
    "resumption_token": null,
    "next_cursor": null,
    "has_more": false,
    "limit": 10,
    "last_time": null,
    "count": 0,
    "scanned_count": 0,
    "agg": {},
    "scan_incomplete": false
  },
  "next_cursor": null,
  "has_more": false,
  "limit": 10
}
```

Unverified example of the response shape (not captured from a live instance).

| `events` field    | Meaning                                                                                        |
| ----------------- | ---------------------------------------------------------------------------------------------- |
| `results`         | Matching events from this page, in forward scan order. At most `limit` events                  |
| `next_cursor`     | Pass as the next request's `eid` to continue. `null` only when `has_more` is `false`           |
| `has_more`        | `true`: more events may remain, so request the next page. `false`: this window is done         |
| `limit`           | Effective page size after the server cap (at most 100)                                         |
| `resumptionToken` | Botmon's resume eid, kept for the Observe UI (also `resumption_token`). Page on `next_cursor`. |
| `scan_incomplete` | `true`: the time budget cut the scan short. `false`: the scan stopped on its own               |
| `count`           | Events **scanned on this call**, not `results.length` (same as `scanned_count`; not summable)  |
| `scanned_count`   | Explicit per-call scanned tally (same integer as `count`; resume may re-count boundary eid)    |
| `last_time`       | Timestamp of the last scanned event, or `null`                                                 |

**Empty `results` does not mean "no events"** unless `has_more` is `false`. A
window with no matching events after `eid` is a 200 with `results: []`,
`has_more: false`, `next_cursor: null`.

A 0-event `scan_incomplete` page with a `resumptionToken` later than the request
`eid` is **503** `scan_incomplete` (message includes `scanned_count is 0`).
There is no page and no `next_cursor`. `slices_completed` and `scanned_through`
do not authorize that later token when `scanned_count` is 0 — agreeing progress
fields still refuse. The request start is not substituted for the token. Retry
the same `eid`.

A token that is not later than the request `eid` may still be published as
`next_cursor` on a 200 with `has_more: true`. Pass it unchanged as the next
`eid`.

When the token is later than the start and `slices_completed` or
`scanned_through` is missing, null, zero, or not the token, the call is still
**503** `scan_incomplete` (the message names the failed check). A wrong type, an
empty `scanned_through`, or camelCase and snake_case fields that disagree is
**502** `observe_search_shape_error` (`ReadQueueEventsContractError` when the
tool shapes the page itself). Do not treat either error as an empty queue, and
do not invent a later eid.

A `scan_incomplete` page that scanned events (`count` > 0) and matched nothing
is also **503** `scan_incomplete` and does not publish a cursor.

`has_more` is `true` on a returned page when a non-later 0-event cursor was
published, when the page is full (`results.length` equals `limit`), or when
botmon reports more (for example, its 4 MB per-call response budget cut a short
page). A short page is not the end of the window unless `has_more` is `false`.

There is no separate cursor input. Continue with:

```json
{
  "operation": "read_queue_events",
  "queue_name": "lxappdev-workflows-workflow-deployment-errors",
  "eid": "z/2026/10/17/19/02/1792263751456-0000000",
  "count": 10
}
```

Use the previous page's `next_cursor` as `eid`, and repeat until `has_more` is
`false`. Unverified example of the input shape (not captured from a live
instance).

### `count`

- Default 10.
- Values above 100 are accepted and capped at 100 per call. `limit` in the
  response shows the size that was used. Page with `next_cursor` for more.
- Fractions (`1.5`), `Infinity`, `NaN` and values below 1 are rejected with a
  validation error. They are never rounded or defaulted.

### `eid`

**MUST:** Never invent an `eid` — no zero-ms pads (`…/0000000000000-0000000`),
no path-only `z/YYYY/MM/DD/HH/mm/`, and the path UTC minute must match the
millisecond (mismatches fail loud; do not rewrite).

Since #3451 (#3436) and #3740. The check is `queueEidPathTimestampMismatch`. The
check does not rewrite the path, replace the timestamp, or fall back to another
read. A supplied eid must be a full `z/YYYY/MM/DD/HH/mm/<ms>[-<ordinal>]`. `z/`
is refused here. Botmon `searchQueue` orders and bounds the slice by the eid
date path; a numeric terminal refines sub-minute time only in that same UTC
minute, and an eid with no date path or a bound that does not move forward
returns 500 `slice_bounds_error` with no unbounded start-to-now read. Checked
against `lambda/botmon/searchQueue/index.js` and
`lambda/botmon/searchQueue/test/index.test.ts`, not a live call.

After the check passes, `ReadQueueEventsTool` calls `resolveObserveSearchEid`
(`platform-backend/_core/src/observe/search-eid.ts`). That normalization is the
same as before #3451. `normalizeTimelineEidForBotmonSearch` trims the eid and
appends `-0000000` when the last segment is a bare millisecond of 10 or more
digits. An omitted or blank eid becomes the default anchor.

Accepted: omitted or blank; a full `z/YYYY/MM/DD/HH/mm/<ms>[-<ordinal>]`
(trailing slash optional) whose numeric terminal is greater than 10000 and whose
UTC minute equals the path.

Refused: `z/`; a path prefix (`z/2026/`, `z/2026/10/17/19/02/`); a seconds
checkpoint whose terminal is `<= 10000`; a path/timestamp mismatch; a malformed
value (`not-an-eid`, `z/foo`, `z/2026/10/25/00/00/nope`). The message is
`eid <eid> path and timestamp disagree` (`<eid>` is the trimmed value).

Through `loxtep_observe` the refusal is input validation, before HTTP: 400
`invalid_tool_input`. The composed message is not asserted end to end. From
`validateInput` it is
`Validation failed: eid: eid <eid> path and timestamp disagree`, with `details`
`{ "tool_name": "read_queue_events", "mcp_facade": "loxtep_observe", "code": "invalid_tool_input" }`.

Pass the previous page's `next_cursor` unchanged, or build the eid from one
timestamp (the path is the UTC minute of the millisecond). A path prefix such as
`z/` or `z/2026/10/17/19/02/` is refused.

`loadQueueSampleWindow` in `_core/src/observe/load-queue-samples.ts` runs the
same `queueEidPathTimestampMismatch` check. A supplied eid that fails throws
`QueueEidPathTimestampMismatchError` before the Observe proxy. The code is
`eid_path_timestamp_mismatch` and the message is
`eid <eid> path and timestamp disagree`. An omitted eid still uses that loader's
lookback anchor.

### Errors (non-2xx)

Non-2xx Observe/botmon responses are MCP failures: `error` is
`Observe search returned HTTP <status>`; `message` carries the downstream body
(or a stringified `downstream_response`).

| HTTP | `code`                       | What to do                                                                                                                                                                                                                                                                                                                           |
| ---- | ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 503  | `scan_incomplete`            | No cursor was published: the budget expired before any event was scanned, events were scanned and nothing matched, or a 0-event token later than the start (`scanned_count is 0`; `slices_completed` / `scanned_through` do not authorize it). Retry the same `eid`. Do not treat it as an empty queue and do not invent a later eid |
| 502  | `stream_read_failed`         | Stream read failed (e.g. DynamoDB capacity). Retry later; do not treat as an empty queue                                                                                                                                                                                                                                             |
| 502  | `observe_search_shape_error` | Botmon page broke the paging contract (e.g. `has_more` missing). Report it; do not treat as an empty queue                                                                                                                                                                                                                           |
| 400  | `invalid_filter_expression`  | `search_text` was treated as a bad filter expression. Drop or simplify `search_text`                                                                                                                                                                                                                                                 |

An eid refusal is not in this table: it fails input validation before HTTP (400
`invalid_tool_input`). Direct `GET /app/observe/search` callers get 400
`eid_path_timestamp_mismatch`.

For `observe_search_shape_error`, the MCP `message` is the contract error text
(for example `Missing required field: has_more`), not the code. If the MCP
tool's own check of the page fails, the error is `ReadQueueEventsContractError`
with that text and no HTTP status.

Unverified example of a 503 downstream body (not captured from a live instance):

```json
{
  "success": false,
  "code": "scan_incomplete",
  "error": "Search time budget expired before any event was scanned; no resume position. Retry the request.",
  "queue": "ops-alert-requested",
  "start": "z/2026/10/17/19/00/",
  "scanned": 0
}
```

## Happy-path flows

JSON call shapes below are unverified templates (placeholders such as `{ns}`),
not live captures.

### Flow — Debug a failed deployment

1. Trigger or identify the deployment that failed.
2. Check the error queue:
   ```json
   {
     "operation": "read_queue_events",
     "queue_name": "{ns}-workflows-workflow-deployment-errors",
     "count": 5
   }
   ```
3. If `has_more` is `true`, call again with `eid` set to `next_cursor` until
   `has_more` is `false` or you have the event you need. Handle 503/502 as above
   — do not stop on empty `results`.
4. Read the event payload — it contains the error message, workflow_id, and
   context.
5. Cross-reference with the deployment-requested queue to see the triggering
   event:
   ```json
   {
     "operation": "read_queue_events",
     "queue_name": "{ns}-workflows-workflow-deployment-requested",
     "count": 5
   }
   ```

### Flow — Verify data flow through a workflow

1. Identify the microservice_id from `get_runtime_mapping` or deployment logs.
2. Read the connection's output queue to confirm data is being ingested:
   ```json
   {
     "operation": "read_queue_events",
     "queue_name": "{msId}-queue-{containerId}-ingested",
     "count": 3
   }
   ```
3. Check downstream: transform output, then validation output.
4. If data stops at a node, check that node's error queue (`*-err`).

### Flow — Trace "nothing happened"

1. Start at the trigger queue (e.g., `*-deployment-requested` or `*-source`).
2. Call `read_queue_events`. **Do not conclude the queue is empty** from
   `events.results: []` alone:
   - `has_more: true` → continue with `eid` = `next_cursor`.
   - MCP error `Observe search returned HTTP 503` with `code: scan_incomplete` →
     retry the same `eid`. The cursor was not published. Do not treat the queue
     as empty and do not invent a later eid.
   - MCP error `Observe search returned HTTP 502` with
     `code: stream_read_failed` → retry later; the stream was not proven empty.
   - `has_more: false` → this window really has no matching events.
3. Once a complete page says the trigger event exists (or truly does not), walk
   downstream queue by queue until you find where events stop.
4. Check the error queue for the last node that received events.

### Flow — Verify event emission after code change

1. Make your change and trigger the action.
2. Read the expected output queue:
   ```json
   {
     "operation": "read_queue_events",
     "queue_name": "{ns}-workflows-{expected-queue}",
     "count": 1
   }
   ```
3. Continue from `next_cursor` while `has_more` is `true`. Then verify the event
   payload matches expectations.

## Tracing tips

- **Forward from `eid`:** omitted `eid` anchors about 60 minutes before now.
  Results are in scan order (older → newer in that window), not reverse
  chronological and not "most recent first."
- **Continue with `eid`:** pass `next_cursor` as `eid`. The input schema has
  `eid` only — no separate cursor field. Each call returns at most 100 events.
- **Use `search_text`** to filter for specific workflow_id, organization_id, or
  error messages. A `search_text` that looks like a `$.…` filter expression can
  400 with `invalid_filter_expression`.
- **Error queues are gold:** When something fails silently, the error queue
  (`*-err`) almost always has the real error with stack trace.
- **Queue names from deployment:** Use `get_runtime_mapping` (loxtep_build) to
  get exact queue names for a deployed workflow.
- **Do not scrape instance infra from `list_instances`.** That operation returns
  id/name/region/status/type/plan only. Queue prefixes come from
  `get_runtime_mapping`. Bus physical names: `loxtep instances stream-config`,
  not MCP.
- **Upstream lineage of one event:** `read_queue_events` shows an event's
  payload, not which upstream events produced it. For a data product that keeps
  Iceberg event history, `trace_iceberg_event` (`data_product_id` + the event's
  `eid`) walks it upstream hop by hop over history tables and says why it
  stopped (`no_upstream`, `source_history_not_enabled`, …). Retained queue
  events still need `read_queue_events`; trace only sees events in history.

## Ranged trace events

To export queue events, call `GET /app/observe/trace/{queue_id}/events`. This is
a separate read from `read_queue_events`.

Leave both `start` and `end` off when you want the raw Observe search page for
the default window. That body shape is unchanged.

Set `start` when you want an export, with or without `end`. `start=0` is the
start of the queue (`historySearchAnchorEid`). The 200 body is `events`, `next`,
`next_start`, `next_cursor`, `scan_incomplete`, and `range_complete`. `next`,
`next_start`, and `next_cursor` are the same exclusive resume cursor: the last
collected eid plus a space. A finished window sets those three to `null` and
`range_complete` to `true`.

Omit `end` to read one Observe search page per request. Each request returns up
to 100 events. When more remains, pass `next_cursor` back unchanged as the next
`start`, including the trailing space. An open `start` also accepts timeline
prefixes. The handler unit test uses `z/2026/09/22/17` as that open start. The
eid-mismatch check does not run on an open start.

`end` without `start` is HTTP 400 `start_required`. When `end` is set, a
malformed eid, or `end` before `start`, is HTTP 400
(`eid_path_timestamp_mismatch` or `range_end_before_start`) and does not call
Observe. For `start=0`, the start compared with `end` is the history anchor, not
`0`. Every bounded read (`end` is set) first reads the queue event settings,
`GET /api/eventsettings/{queue}`. A bounded export completes with HTTP 200 when
the scan reaches the requested end or the queue head, with `range_complete` true
and null `next`, `next_start`, and `next_cursor`. A malformed `max_eid` returns
HTTP 502 `observe_queue_head_unreadable` (`Observe queue head is unreadable`). A
failed eventsettings read that is not already a `WebError` returns
`trace_events_upstream_failed`. The status is the downstream HTTP status when it
is 400–599, otherwise 502. A page that is not an Observe search result is HTTP
502 `observe_search_shape_error`. An incomplete scan with nothing collected is
HTTP 503 `scan_incomplete` while the scan has not reached the requested end or
the queue head. A token that jumps over unread time inside the bound stays
that 503. Neither error is an empty finished window. Events already collected
before that stop are returned with `scan_incomplete: true` and the resume
cursors set. Pass `next_cursor` unchanged as the next `start`.
With `end` set, the export stops at the requested end or the current queue head. Once `start` is at either bound, stop paging: the response is HTTP 200 with `range_complete` true and null `next`, `next_start`, and `next_cursor`, not 503. A queue head that is not a non-empty trimmed string is HTTP 502 `observe_queue_head_unreadable` (`Observe queue head is unreadable`). That 502 is in the handler source and is not asserted by the route's unit tests. An incomplete scan with nothing collected is HTTP 503 `scan_incomplete` while `start` is still inside both bounds.

This route was checked against the handler and unit tests, not a live instance.
Unverified against a running Observe bus.

## `list_runtime_queues`

`loxtep_observe` `list_runtime_queues` takes `instance_id` (UUID) and calls
`GET /app/observe/queues` with `x-loxtep-instance-id`. The tool result is
`instance_id` and `queues`, and `queues` is the route's `data` list. The route
returns that same filtered list on `data` and `queues`. An empty list is `[]`. A
body that is not a list, or a queue-list read that throws, is HTTP 502
`QUEUE_LIST_LOOKUP_FAILED`. The route accepts `include_archived` and `archived`.
This operation does not send those flags. See
[HTTP error codes](../../../docs/api/HTTP_ERROR_CODES_REFERENCE.md). This call
was not sent (unverified).

## `get_node_checkpoint`

Read a node's source position with `loxtep_observe` operation
`get_node_checkpoint`. Pass the deployed `instance_id` and the registered
`bot_id`. The read does not migrate state and does not change it. Attribute the
call to `loxtep-queue-tracing`.

A system CDC capture node (MongoDB CDC, PostgreSQL CDC, and other system CDC
sources) returns `kind: native_source`. A stored document with
`kind: mongodb_cdc` is the same checkpoint. `location` is `node` when the
position is on `checkpoints.read[<system source>].checkpoint`, `legacy` when
only `native-source-checkpoint:cdc:<connection_id>` remains, or `empty` when
neither store has a checkpoint. `revision` is `0` when the checkpoint is empty.
`checkpoint.sync_state` is the opaque connector cursor (MongoDB resume tokens, a
PostgreSQL LSN, or another source cursor). Do not invent that cursor from a time
or a queue EID.

A native `backfill`, `snapshot`, or `incremental` source node (including
`postgres_incremental`, and a node with `backfill.enabled: true`) returns
`kind: native_source`. `checkpoint_id` is
`native-source-checkpoint:<namespace>:<connection_id>`. `postgres_incremental`
is returned as namespace `incremental`. `location` is `leosettings` when the
LeoSettings record exists, or `empty` when it does not. `stream_position` is the
node's `z/…` read entry, or `null`. It is not the resume key. `checkpoint` is
`null` when empty. Otherwise `checkpoint.sync_state` is the stored cursor, with
secret URIs redacted to `[REDACTED]`. `set_node_checkpoint` is read-only for
these namespaces. It returns 409 `unsupported_source` and names that
`checkpoint_id`. It does not write.

A queue reader returns `kind: rstreams` and `position`, a map of each configured
queue to its current EID, or `null` before the first read.

Saving a CDC capture position is `set_node_checkpoint` in **`data-workflows`**.
The node must be paused and idle, and the save requires `confirm: true`.
`position` replaces `sync_state` wholesale. Pause and unpause with `save_bot`
(`paused: true|false`). See
[Node source checkpoints](../../../docs/observe/source-checkpoints.md).

Example call shape (unverified):

```json
{
  "operation": "get_node_checkpoint",
  "instance_id": "<deployed-instance-uuid>",
  "bot_id": "<registered-node-id>",
  "_metadata": { "skill_name": "loxtep-queue-tracing" }
}
```

## MCP operations used

| Operation             | Facade             | Purpose                                              |
| --------------------- | ------------------ | ---------------------------------------------------- |
| `read_queue_events`   | `loxtep_observe`   | Read actual event payloads from any queue            |
| `list_runtime_queues` | `loxtep_observe`   | List queues on one instance (`instance_id` required) |
| `trace_iceberg_event` | `loxtep_observe`   | Walk one event upstream over history                 |
| `get_queue_info`      | `loxtep_observe`   | Get queue metadata for a data product                |
| `get_node_checkpoint` | `loxtep_observe`   | Read the node source checkpoint                      |
| `get_runtime_mapping` | `loxtep_build`     | Resolve deployed queue/bot names                     |
| `list_instances`      | `loxtep_workspace` | Confirm instance_id / status / type                  |

## Pitfalls

- **Do not hand-build a mismatched `eid`.** A path and a millisecond from
  different instants, a prefix such as `z/`, or a truncated token is refused and
  not rewritten. Pass `next_cursor` unchanged, or build both parts from one
  timestamp. See `eid` above.
- **Empty `results` is not "nothing happened":** only `has_more: false` means
  this window has no matching events. A 503 `scan_incomplete`, 502
  `stream_read_failed` or 502 `observe_search_shape_error` is not an empty
  queue.
- **Namespace matters:** Queue names are namespace-prefixed. Using the wrong
  namespace can look empty — still apply the completeness check above before
  concluding that.
- **Queue observability required:** `read_queue_events` needs your instance to
  support queue inspection. If unavailable, use the Loxtep UI or contact
  support.
- **Queue may not exist:** If a workflow was never deployed or a node was
  removed, its queues won't exist in the runtime.
- **Event retention:** Queues retain events based on the instance's retention
  policy. Very old events may be unavailable.
- **Do not invent a source cursor.** `get_node_checkpoint` returns the stored
  `sync_state` (MongoDB resume tokens, a PostgreSQL LSN, or another connector
  cursor). A queue EID, a timestamp, or a guessed token is not that cursor.
  `set_node_checkpoint` replaces `sync_state` wholesale, so keep fields such as
  `mongodb.config_hash` and scope keys in the object you send. Hand an
  intentional change to **`data-workflows`**.

## Skill attribution (required)

MCP tool calls need a resolvable skill name. Prefer
`_metadata: { "skill_name": "loxtep-queue-tracing" }`; otherwise the server
infers from the operation map or `X-Skill-Name`. Unresolvable calls are denied
(`MISSING_SKILL_ATTRIBUTION`). The skill name also drives scope checks.

## Auth

`loxtep-auth` / login.

## References

- [loxtep-workspace Agent-Scope Skill](../loxtep-workspace/SKILL.md)
- [loxtep-deployments Agent-Scope Skill](../loxtep-deployments/SKILL.md)
- [User story catalog](../../../docs/skills-user-stories.md)

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Native execution parallelism (fanout and partitioning)

Load this when a node needs more than one worker, or the user asks to change `partition_count` / `transition_partitions`.

## Choose native execution parallelism

Before selecting a count, state the key, ordering/replay requirements, freshness
objective and measured bottleneck. Keep one worker when it meets the objective.

- **Fanout:** one stream and one checkpoint; multiple Lambda invocations process
  work and converge to that checkpoint. Choose it for independent, repeatable
  work that benefits from parallel processing with one logical consumer. Fixed
  `instances` includes the processing parent, or set `dynamic_fanout` instead of
  a fixed count. A slower invocation can constrain the common checkpoint; output
  can be visible before convergence and repeated on retry. Key routing within a
  run is not durable ownership or a general per-key ordering guarantee.
- **Partitioning:** a fixed number of workers split key ownership; each worker
  maintains its own checkpoint. Optional `instances` (integer 1–20, default 1,
  including that partition's parent) runs native fanout inside each partition,
  or set `dynamic_fanout` instead of a fixed count; checkpoint convergence stays
  within the partition. Changing only `instances` or the dynamic policy is
  ordinary save/deploy and reuses worker identities. Choose it for stable key
  ownership and independent progress on a durable input queue. Preserve
  downstream per-key ordering/idempotency. Hot keys are not split and no global
  order is promised.

Read
[native node execution](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md)
and the target's canonical schemas before authoring. These controls are
introduced by Loxtep #5250 and SDK/CLI #134; #5446 applies them at the shared
stream layer for every stream consumer, including routes. Verify deployed/schema
support before use. The top-level node `execution` field supports `single`;
fanout with `key` and either `instances` (1–20) or `dynamic_fanout` (not both);
or partitioning with `partition_count` (1–256) and either a payload/event-id
`key` (same union as fanout) plus optional `instances` (1–20, default 1,
including the parent) or `dynamic_fanout` instead of a fixed count, **or**
`key: "queue_file"` with no `instances` and no `dynamic_fanout`.
`dynamic_fanout: { enabled: true, min?, max?, queue_position? }` defaults to min
1, max 10, queue_position 2 (min/max integers 1–20, min ≤ max; `queue_position`
number > 0). See
[Dynamic fanout](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md#dynamic-fanout).
The payload/event-id `key` union is `event_id`, `mongodb_document_id`, or
`{ fields: [1–16 unique payload dot paths], on_missing?: error|event_id }`.
`on_missing` defaults to `error`. Selected JSON values keep their types; equal
keys stay on the same worker. MongoDB lookup commonly uses
`mongodb_document_id`. `key: "queue_file"` assigns each live S3 queue file to
one worker (SHA-256 of the S3 key, first 32 bits modulo count). It is
partitioning-only, live contiguous metadata only (archive and snapshot reads
fail), and orders per worker only. Studio’s Ownership key control does not list
Queue file; set it on the node JSON. Studio Execution settings appear for all
nodes and always offer partitioning. Fanout and partitioning require a durable
input queue. Omission preserves current single-worker behavior.

Save through the existing bundle/entity path. Do not ask customers for worker
indexes, generated bot IDs or checkpoint locations. An established partition
layout cannot be resized by ordinary deployment, by changing group identity, or
by resetting checkpoints. Use the explicit `transition_partitions` operation for
count changes from 1 through 256 (increase or decrease) on any stream node, or
for a same-count switch to `target_key: "queue_file"`. Supply `node_id` (or
`connection_id` for existing clients — exactly one), `instance_id`, and
`partition_count`. Optional `target_key: "queue_file"` keeps the current count
and worker ids: original workers drain through a shared live queue-file
boundary, then registrations switch key in place (checkpoints kept, no replay).
Apply of `target_key` requires the saved execution to already have
`key: "queue_file"`. Native apply also requires active fixed **route** workers
at that count (not paused, not already `queue_file`, no per-partition
`instances`/`dynamic_fanout`). Legacy `connection_id` callers get
`connection_id` back in the result. Preview the exact instance, save desired
execution, then apply with the plan_token. A count cutover manages pause/idle,
preserves old cursors, creates replacements at the oldest committed checkpoint
and unpauses after ownership is committed. Reprocessing is possible and requires
owner authorization. Resume incomplete phases with the same token, count, and
`target_key`; never manually unpause a pending group. An older native stack
needs the cutover API that understands `target_key` (rstreams-platform-cdk
#184); do not bypass `native_cutover_unavailable` or
`unsupported_key_transition`. Use `loxtep-deployments` to verify the complete
native worker set and configured/effective checkpoint model after an authorized
deployment.

Memory, read batch size, lookup query size/concurrency and S3 chunk size remain
separate controls. Multiply per-invocation resources by active workers when
estimating load; do not increase parallelism to conceal source throttling or
destination failures. Neither pattern changes checkpoint cadence or makes a
latest-state source reconstruct historical document versions.

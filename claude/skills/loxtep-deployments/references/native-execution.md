<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Verify native execution settings after deploy

Load this when a deployment changes node parallelism (fanout, partitioning,
`dynamic_fanout`, `partition_count`) and you must verify the native worker set
and checkpoints.

## Verify native execution settings

When a deployment changes node parallelism, read the target's canonical schemas
and existing native registration first. Controls introduced by Loxtep #5250 and
SDK/CLI #134 use top-level node `execution`; #5446 applies fanout and
partitioning at the shared stream layer for every stream consumer, including
routes. Confirm those capabilities are deployed rather than assuming a local
schema proves runtime support. Use `data-workflows` for choosing the pattern and
authoring the setting.

- **Fanout:** one stream and one checkpoint; multiple invocations converge to
  it. Fixed `instances` includes the processing parent, or set `dynamic_fanout`
  instead of a fixed count. Preserve the logical bot and checkpoint when
  changing the supported fanout count or dynamic policy.
- **Partitioning:** fixed workers split key ownership and each maintains its own
  checkpoint. Optional `instances` (1–20, default 1, including that partition's
  parent) fans out inside each partition, or `dynamic_fanout` instead of a fixed
  count; changing only `instances` or the dynamic policy is ordinary save/deploy
  and reuses worker identities. Payload/event-id `key` is `event_id`,
  `mongodb_document_id`, or payload `fields` with optional `on_missing` (`error`
  default, or `event_id`). `key: "queue_file"` is partitioning-only (no
  `instances`/`dynamic_fanout`): each live S3 queue file maps to one worker.
  Studio does not list Queue file; set it on the node JSON. Deployment generates
  the worker set; customers do not supply worker indexes, generated bot IDs or
  checkpoint locations. An established layout change requires a supported
  transition, including returning multiple partitions to one worker. Use
  `loxtep_build` → `transition_partitions` on the exact instance with `node_id`
  (or legacy `connection_id` — exactly one), `instance_id`, and
  `partition_count`. Optional `target_key: "queue_file"` is a same-count key
  switch (drain through a shared live file end, keep worker ids and checkpoints,
  no replay). Apply of `target_key` requires the saved execution to already have
  `key: "queue_file"` and active fixed **route** workers at that count. Preview
  first, save the desired execution, then apply the returned plan_token. A count
  cutover pauses the old group, waits for idle, preserves its cursors, seeds
  replacement workers at the oldest committed checkpoint, commits ownership and
  unpauses. Reprocessing requires owner authorization. Repeat the same token,
  count, and `target_key` while incomplete; deploy the saved layout after
  completion to refresh the snapshot. Older native stacks report
  `native_cutover_unavailable` or `unsupported_key_transition`; report that
  prerequisite rather than changing group IDs, deleting workers or resetting
  cursors.

A matching registered bot with no `entity_config` fails deploy with:

```text
Cannot verify the registered execution layout: entity_config is missing
```

That bot lost its runtime settings (checkpoint recovery is one cause). Deploy
records it as `Connection <connection_id> registration failed: ` or
`Transformation <node_id> registration failed: ` followed by that sentence. For
a single-worker request, deploy restores the saved settings onto that identity
and keeps every existing checkpoint when the bot is the original unarchived
reader, scope/env and input/output checkpoints match the request, and there is
no partition, fanout, transition, or competing owner. Partitioned, fanout,
transitioning, and ambiguous cases still fail with this message. Deploy does not
infer a lost partition layout. Redeploy is the restore; there is no separate
recovery command. See the
[execution guide](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md#if-deployment-fails-with-entity_config-is-missing).

After an authorized deployment, read `loxtep_observe` → `list_observe_bots` on
the exact target instance. Compare `execution_settings` configured deployment
snapshot with effective native mode, instance_count (total invocations;
partitions × instances_per_partition when partitioning and dynamic is not
enabled), instances_per_partition, key, checkpoint model and workers. When
`dynamic_fanout` is enabled, workers carry `dynamic_fanout_decision` and
`selected_instances`. Effective `instance_count` is the sum of last-selected
counts only when the worker set is complete and every worker has a valid
decision; otherwise it is null. `instances_per_partition` is that common
last-selected count only when every worker selected the same count; otherwise
null. Effective includes the `dynamic_fanout` policy and `max_instance_count`
(partitions × max). Registration `execution_effective` (`executionSummary`)
stores `instance_count` and `instances_per_partition` as null and adds
`max_instance_count`. Readback is `unknown` when dynamic is enabled with an
invalid policy or with mode `single`. Partition completeness compares the
dynamic policy instead of `instances`. Readback compares instances_per_partition
and the dynamic policy; a mismatch there is reported as mismatch. Runtime
mappings store `execution_effective` on registered bots. Check the complete
worker set: fanout has one logical checkpoint, partitioning has an independent
checkpoint for each worker. Unknown, incomplete or mismatched values remain
unresolved; a Studio draft or successful deployment status is not enough. Read
available worker lag and registered memory separately. Do not sum duplicated
partition scans as unique input throughput.

Use an existing suitable Stage fixture to verify required ordering/retry/output
behavior and source load. Registration readback proves configuration
propagation, not execution correctness. Keep any unavailable live evidence
explicit and preserve checkpoints. See the
[execution guide](https://github.com/LoxtepInc/loxtep/blob/development/docs/guides/node-execution.md)
for selection criteria, tuning scopes and transition restrictions.

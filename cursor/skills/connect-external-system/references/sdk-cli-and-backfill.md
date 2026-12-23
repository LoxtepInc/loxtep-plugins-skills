<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# SDK, CLI and MongoDB backfill reset

Load this for SDK/CLI connector methods, or when the user wants to restart a paused MongoDB backfill (`reset_backfill`) and you need its responses and failure codes.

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

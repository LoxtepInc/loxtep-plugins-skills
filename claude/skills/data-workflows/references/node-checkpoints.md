<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Node source checkpoints and bot pause

Load this when the user authorizes moving a node's source position (`set_node_checkpoint`) or pausing/unpausing a bot (`save_bot`).

## `set_node_checkpoint`

Change a node's source position only after the user authorizes that change. Call
`loxtep_observe` operation `set_node_checkpoint` and attribute it to
`data-workflows` (`instances:update`). Pause the node and wait until its
invocation has finished. Read the current position first with
`get_node_checkpoint` (**`loxtep-queue-tracing`**). The server checks that the
node is paused and idle inside the write. The node stays paused. The save does
not resume it. A running bot fails with `error.details.error_code`
`node_not_idle`.

Pause or unpause a bot by saving it, the same call Studio makes:
`loxtep_observe` `save_bot` with `instance_id`, `bot_id` and `paused` (`true`
pauses, `false` unpauses), or CLI
`loxtep observe save-bot <bot-id> --paused true|false --instance <uuid>`. Both
send exactly `{ "id": "<bot id>", "paused": true|false }` to
`POST /app/observe/cron/save` and need `instances:update`. Do not use
`update_custom_bot` or `loxtep bots update --paused`; they manage BYOL custom
Lambdas only.

MongoDB CDC capture requires `expected_revision` from that read, `confirm: true`
(boolean), and `position`. Database scope takes the resume-token object.
Collection scope takes a map with one token for every existing collection. One
configured collection that still stores a single `resume_token` takes that token
object. The node must already have a checkpoint on the node entry or in the
legacy CDC item. An absent checkpoint is refused. The write keeps the
configuration fingerprint and the existing scope. It does not query MongoDB and
it does not clear the checkpoint. Tokens are opaque. Never fabricate a token
from a time or a queue EID. MongoDB checks the token on the next capture
invocation.

A queue reader takes one queue at a time: `position` is
`{ "<queue key>": "<new EID>" }`, and `expected_checkpoint` is the same key
mapped to the current EID or `null` from `get_node_checkpoint`, plus
`confirm: true`. The save compares that exact position. It does not create a
MongoDB revision and it does not write a LeoSettings source item.

See [Node source checkpoints](../../../../docs/observe/source-checkpoints.md).

Example call shapes (unverified):

```json
{
  "operation": "set_node_checkpoint",
  "instance_id": "<deployed-instance-uuid>",
  "bot_id": "<registered-node-id>",
  "expected_revision": 1,
  "position": { "_data": "<opaque-resume-token>" },
  "confirm": true,
  "_metadata": { "skill_name": "data-workflows" }
}
```

```json
{
  "operation": "set_node_checkpoint",
  "instance_id": "<deployed-instance-uuid>",
  "bot_id": "<registered-node-id>",
  "position": { "queue:<id>": "z/2026/01/01/00/01/1767225660000" },
  "expected_checkpoint": { "queue:<id>": "z/2026/01/01/00/00/1767225600000" },
  "confirm": true,
  "_metadata": { "skill_name": "data-workflows" }
}
```

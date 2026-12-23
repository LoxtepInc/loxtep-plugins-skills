<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Environment keys, cross-environment deploy and consumption

Load this when you set or clear `environment_key`, promote stage to prod, or deploy fails closed on an environment mismatch (`environment_key_mismatch`, undeclared bindings).

## Set / clear environment_key

Same `logical_key` + different `environment_key` are sibling products. Unset or
blank is **env missing** (empty Products peer list; do not invent `prod` or
invent peers). Aliases only: `staging`→`stage`, `production`→`prod`. Set or
clear the instance key with the REST PUT in **`loxtep-instances`**. Hosted MCP
`update_instance` on this tree rejects `metadata` and `environment_key`. CLI
`--environment-key` and SDK `instances.update` `environment_key` are
[loxtep-sdk#127](https://github.com/LoxtepInc/loxtep-sdk/pull/127) (open;
published npm not checked — unverified). Configure Instance has a free-text
Environment key field. Blank clears (stores `""`). The dialog lowercases and
applies the two aliases before the PUT. HTTP create stores `dev` when the key is
omitted. That default is a convenience, not a closed vocabulary.

**Composable bindings (#4876):** Declare stage/prod connectors in the project
package — `bindings[]` on each connection (prefer `environment_key`; optional
`instance_id` for geo) and/or `.loxtep/connection-bindings.json`. Do not stuff
two connectors into one scalar `connector_id`. `loxtep lint` validates the
declaration; deploy upserts `connection_instance_bindings` for the target
env/instance and still **fails closed** if prod is undeclared. Legacy
`connector_id` seeds the home instance only. `set_connection_instance_binding`
syncs into the package by default.

**Composable data-product runtime slots (#4877):** Declare expected
queues/bots/storage per env as `runtime_slots[]` on each data product (prefer
`environment_key`; optional `instance_id` for geo) and/or
`.loxtep/data-product-runtime-slots.json`. Optional `queue_name` / `bot_id` /
`storage` pin known handles; omit them when deploy resolves from topology. Lint
validates the declaration; deploy matches the target env and upserts
`data_product_runtime_bindings` — **fails closed** if a product declares slots
but omits the target env (no silent stage→prod copy).

**Composable catalog sibling environments (#4878):** Declare which environments
a logical product exists in as `sibling_environments[]` on each data product
(`{ "environment_key" }` only) and/or `.loxtep/data-product-siblings.json`. Same
`logical_key` + different `environment_key` are sibling catalog products (new
UUIDs). Do not put `instance_id` on a sibling environment — same-env geo stays
on `runtime_slots[]`. Lint validates the declaration. Deploy applies a matching
env through the catalog sibling write (new UUID on cross-env, no copy of stage
runtime binding rows) and **fails closed** when a product declares siblings but
omits the target env (no silent catalog sibling). A product with no
`sibling_environments` keeps the legacy catalog path.

**Cross-environment consumption:** A consumer (for example a
data-product-trigger) whose instance `environment_key` differs from the only
catalog row of the upstream product, with no catalog sibling for the target env,
fails closed with `Cross-environment consumption blocked` — unless
`data_product_runtime_bindings` already holds a binding with a queue for that
catalog row on that exact consuming instance. Then deploy succeeds: it attaches
to that existing queue; the queue and checkpoints are not replaced; no catalog
row is created or written. Without that binding it still fails closed. To
remediate, declare a target-env catalog sibling for the same `logical_key` with
a `runtime_slots[]` entry (`environment_key` of the target env, `queue_name` =
the existing queue), deploy that sibling first, then redeploy the consumer.

**Composable delivery-grant overlays (#4880):** Declare per-env destinations as
`destination_overlays[]` on each grant (prefer `environment_key`; optional
`instance_id` for geo) and/or `.loxtep/delivery-grant-instance-overlays.json`.
Each overlay’s `destination_config` is non-empty. `grant_id` is the subscriber
id. Lint validates the declaration; deploy upserts
`delivery_grant_instance_overlays` for the target env/instance and **fails
closed** if a grant declares overlays but omits the target env (no silent
stage→prod copy). A grant with no declaration keeps the existing per-instance
resolve path and does not invent a destination.

**Composable webhook ingress (#4879):** Declare per-env ingress as
`webhook_ingress_bindings[]` on each webhook-catch connection (prefer
`environment_key`; optional `instance_id` for geo) and/or
`.loxtep/webhook-ingress-bindings.json`. Optional `bot_id` / `output_queue` /
`container_id` pin known handles; omit them when deploy fills them from
topology. A present empty pin is refused. Lint validates the declaration; deploy
upserts `webhook_ingress_bindings` for the target env/instance and **fails
closed** if a connection declares bindings but omits the target env (no silent
stage→prod copy, and no DB-only invention). A connection with no declaration
keeps the topology persist path. A manifest entry for a connection this deploy
does not register is left for that connection's deploy.

Deploy **requires** `instance_id` for the instance you are targeting (no soft
`prefer_instance_id`, no silent “primary” / prior-deploy pin). Omit is allowed
only when the organization has exactly one unambiguous active target. Deploy
**fails closed** when `instance_id` is omitted under ambiguity (HTTP 409
`ambiguous_instance`), when `expected_environment_key` disagrees with the
instance’s `metadata.environment_key` (HTTP 409 `environment_key_mismatch`),
when required connection bindings, data-product runtime slots, declared catalog
sibling environments, declared delivery-grant destination overlays, or declared
webhook ingress bindings are missing for the target instance, or when product /
binding `environment_key` disagrees with the instance — except the
already-applied runtime-binding case under **Cross-environment consumption**
above.

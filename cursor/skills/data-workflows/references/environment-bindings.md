<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Environment bindings, runtime slots and per-instance declarations

Load this when a bundle declares per-environment or per-instance bindings (connection `bindings[]`, `source_settings`, `runtime_slots[]`, `sibling_environments[]`, grant `destination_overlays[]`, `webhook_ingress_bindings[]`), when you promote stage to prod, or when deploy fails closed because an environment is undeclared.

**Connection nodes** are slots (`key`, type, sync). Bind credentials per
environment with `bindings[]` (prefer `environment_key`; optional `instance_id`
for geo) and/or project `.loxtep/connection-bindings.json` — not two connectors
in one scalar `connector_id`. Legacy `connector_id` is the home-instance default
only. See ADR 0013 §5 / #4876.

Per-instance **source** policy (CDC, collection filters, and other
non-credential fields) is `configuration.source_settings`, not `bindings[]`.
Exact `instance_id` wins over `environment_key`. Entries cannot override
`custom_settings`, credentials, TLS CA, execution, or checkpoints. MongoDB `cdc`
in a source-settings entry is a top-level `configuration` field. Deploying a
consuming definition requires a platform release that includes the resolver. See
[`docs/workflows/instance-source-settings.md`](../../../../docs/workflows/instance-source-settings.md).

**Data-product runtime slots** declare expected queues/bots/storage per env as
`runtime_slots[]` on the data-product entity (prefer `environment_key`; optional
`instance_id` for geo) and/or `.loxtep/data-product-runtime-slots.json`. Deploy
upserts `data_product_runtime_bindings` from those declarations and **fails
closed** if the target env is undeclared — do not treat DB-only bindings as the
package. See ADR 0013 §5 / #4877.

**Catalog sibling environments** declare which envs a logical product exists in
as `sibling_environments[]` on `data-products/{id}.json` (`environment_key`
only) and/or `.loxtep/data-product-siblings.json`. Same `logical_key` +
different `environment_key` are sibling catalog products (new UUIDs). Deploy
applies a matching env and **fails closed** if the target env is undeclared — do
not treat a catalog row created only at promote time as the package, and do not
copy stage runtime bindings onto prod. A product with no `sibling_environments`
keeps the legacy catalog path. Same-env geo stays on `runtime_slots[]`, not
`instance_id` here. See ADR 0013 §5 / #4878.

**Delivery-grant destination overlays** declare per-env destinations as
`destination_overlays[]` on `grants/{grant_id}.json` (prefer `environment_key`;
optional `instance_id` for geo) and/or
`.loxtep/delivery-grant-instance-overlays.json`. Each `destination_config` is
non-empty. `grant_id` is the subscriber id. Deploy upserts
`delivery_grant_instance_overlays` from those declarations and **fails closed**
if the target env is undeclared — do not treat DB-only overlays as the package,
and do not copy a stage destination onto prod. A grant with no declaration keeps
the existing resolve path. See ADR 0013 §5 / #4880.

**Webhook ingress bindings** declare per-env ingress as
`webhook_ingress_bindings[]` on a webhook-catch `connections/{id}.json` (prefer
`environment_key`; optional `instance_id` for geo) and/or
`.loxtep/webhook-ingress-bindings.json`. Optional `bot_id`, `output_queue`, and
`container_id` pin known handles; omit them when deploy fills them from
topology. A present empty pin is refused. Deploy upserts
`webhook_ingress_bindings` from those declarations and **fails closed** if the
target env is undeclared — do not treat DB-only rows as the package, and do not
copy a stage bot onto prod. A connection with no declaration keeps the topology
persist path. See ADR 0013 §5 / #4879.

**Connection nodes** reference org **connectors** via `connector_id` (legacy) or
`bindings[]` inside the bundle (`connections/{connection_id}.json`) — Trigger at
ingest head, Target at delivery tail.

**Design-time vs runtime vs global (ADR 0013):**

| Layer            | What lives there                                                                                                                                      |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Global (org)** | Meaning, RBAC, billing, connector catalog                                                                                                             |
| **Design-time**  | Project / workflow graph, stable Connection / DP keys, declared catalog sibling environments (`sibling_environments[]`), and webhook ingress bindings |
| **Runtime**      | Per-instance bindings (connector, queues/storage, webhook ingress). Results are instance-scoped                                                       |

**Environment ≠ instance:** `environment_key` is an open string (franchise,
location, `stage`, `prod`, `dev`, or any other lowercase slug), not a closed
set. Same `logical_key` + different `environment_key` are sibling products. Geo
/ HA is the same key on multiple instances (one logical product, N runtime
binding rows). Unset or blank on the instance is **env missing** (empty Products
peer list; do not invent `prod`). Aliases only: `staging`→`stage`,
`production`→`prod`. Deploy fails closed when connection bindings, product
`environment_key`, a declared catalog sibling environment, or a declared webhook
ingress binding disagree with the target instance’s `environment_key`, except
the already-applied runtime-binding case in **`loxtep-deployments`**
(Cross-environment consumption).

### Set / clear environment_key

Set or clear the instance key with the REST PUT in **`loxtep-instances`** (Set /
clear environment_key). Hosted MCP `update_instance` on this tree rejects
`metadata` and `environment_key`. Do not invent an MCP argument. CLI
`loxtep instances update <id> --environment-key <slug>` (empty clears) and SDK
`instances.update` `environment_key` are
[loxtep-sdk#127](https://github.com/LoxtepInc/loxtep-sdk/pull/127) (open;
published npm not checked — unverified). Configure Instance has a free-text
Environment key field. Blank clears (stores `""`). The dialog lowercases and
applies the two aliases before the PUT. HTTP create stores `dev` when the key is
omitted. That default is a convenience, not a closed vocabulary.

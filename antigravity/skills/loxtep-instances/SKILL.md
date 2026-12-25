---
name: loxtep-instances
description:
  'Use when the user works with Loxtep runtime instances via Customer MCP -
  list_instances, create_instance, instance provisioning, shared vs managed,
  free / stack_fee / sh_stack_fee plans, plan_id, Stripe Checkout, regions, or
  "create a Loxtep instance". Self-hosted install flow: get_deployment_urls,
  deploy LoxtepCrossAccountDeploymentRole, register_infrastructure once per
  remote AWS account with that RoleArn as cross_account_role_arn. That call
  records the same ARN as meter_role_arn, bus_lifecycle_role_arn, and
  workflow_deploy_role_arn on the cross_account_roles entry whose arn equals
  that RoleArn, and sets control_plane_attached, when that entry''s meter and
  bus ARNs are empty or already that RoleArn. Other entries in the same AWS
  account keep their tier fields. A stored meter or bus ARN on that entry that
  differs returns 409 tier_role_conflict and writes nothing. Registration leaves
  a detached instance unchanged, and leaves an instance unchanged when its
  stored cross_account_role_arn differs. A later infrastructure PUT does not
  restore bus or workflow ARNs that detach cleared. Then create_instance with
  the same ARN on cross_account_role_arn. Update the existing cross-account role
  stack before the next bus install. get_infrastructure lists every registered
  account. Do not skip a second account because one role is already listed. BYOL
  custom Lambda registration: register_custom_bot / list_custom_bots /
  deregister_custom_bot / reconcile_custom_bots (dedicated instances only). Also
  inspect whether an instance''s connector runtime is ready for public or
  customer-VPC (private-network) sources. Stop managing an instance is REST
  detach (status detached), not an MCP tool.'
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/loxtep-instances/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Loxtep instances (Customer MCP)

## Tool shape

- **MCP tool:** `loxtep_workspace`
- **Arguments:**
  `{ "operation": "list_instances" | "create_instance" | "update_instance" | "get_deployment_urls" | "register_infrastructure" | "get_infrastructure" | "register_custom_bot" | "list_custom_bots" | "get_custom_bot" | "update_custom_bot" | "deregister_custom_bot" | "reconcile_custom_bots", ...fields }`

There is no MCP operation to detach an instance or to delete an instance. Do not
invent one. Stop managing uses the REST call in
[Stop managing an instance](#stop-managing-an-instance). A customer org member,
including an org admin with `instances:delete`, does not see **Stop managing**
or **Delete** on `/org/instances`.
`POST /organizations/instances/{instance_id}/detach` returns **403**
`You can't stop managing this instance.` (`error.details.code`
`platform_staff_required`). `DELETE /organizations/instances/{instance_id}`
returns **403** `You cannot delete this instance.` (`error.details.code`
`instance_delete_forbidden`). `instances:delete` does not authorize either call.
Only a platform-organization `super_admin` or `support_agent` stops managing or
deletes an instance, from Platform Admin.

### Paid provisioning — Stripe Checkout

- Never ask for card numbers, CVV, bank details, Stripe Price IDs, or saved
  payment-method IDs in chat.
- Paid `create_instance` calls reserve a `payment_pending` instance. Direct the
  user to the Loxtep billing UI to complete Stripe Checkout. Provisioning starts
  only after Stripe confirms the subscription.

## Stop managing an instance

`list_instances` can return `status` `detached`. Stop managing (REST
`POST /organizations/instances/{instance_id}/detach`) and delete are platform
staff actions only; customers get **403**. A detached instance refuses
`update_instance` with **409** `INSTANCE_DETACHED`; deploying a project attaches
it again. Detail: [references/stop-managing.md](references/stop-managing.md).

## list_instances

```json
{ "operation": "list_instances" }
```

Returns **only** `instance_id`, `name`, `region`, `status`, `instance_type`, and
`plan`. It does **not** include ARNs, `external_id`, namespaces, API Gateway
URLs, or rstreams physical resource names — those must not land in chat
transcripts. Role + external id: `get_infrastructure` / `get_deployment_urls`.
Bus table names for engineers: Node CLI
`loxtep instances stream-config [<instance_id>]`, SDK
`client.workspace.instances.get_stream_config` (Node or Python), or REST
`GET /organizations/instances/{instance_id}/stream-config` (`instances:read`),
not MCP.

## create_instance

Pass **flat** fields (not nested `instance_config`) — the platform maps them.

### Deployment vs billing (read this)

| `instance_type`   | Meaning                                          | Create requirements                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ----------------- | ------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **`shared`**      | Default **free-tier playground** (multi-tenant). | Omit `plan_id` or send **`free`**. Paid **`stack_fee`** is also valid on shared (`validatePlanInstanceTypePair`). Never send self-hosted plan IDs. Do not send role or secret coordinates. Prices: `docs/pricing.md`.                                                                                                                                                                                                                                             |
| **`managed`**     | Paid **dedicated** bus operated by Loxtep.       | **`stack_fee`** (also valid on shared). Same-account managed omits `cross_account_role_arn` and stays on platform credentials. A customer role ARN (not `ObserveProxyRole`) uses the same registered-account meter and bus check as self-hosted create (empty meter and bus fall back to the entry `arn`; a one-sided gap is **400** `missing_tier_role`; both stored copies them). Provisioning writes secret and proxy-role ARNs.                               |
| **`self-hosted`** | Customer-operated dedicated bus in customer AWS. | **`sh_stack_fee`** (self-hosted only) and **`connection_details.observe_api.cross_account_role_arn`** (deployment role `RoleArn`). Create copies recorded meter, bus, and workflow ARNs when both meter and bus are stored. When both are empty, create uses the entry `arn` for meter, bus, and workflow (stored `workflow_deploy_role_arn` if present). Exactly one of meter or bus stored is **400** `missing_tier_role`. The customer pays AWS for the stack. |

### Field summary

| Field                             | Notes                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`, `region`, `instance_type` | Required.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `plan_id`                         | Top-level only. New instances: `free` (shared), `stack_fee` (shared or managed), `sh_stack_fee` (self-hosted). Legacy credit ids (`starter`, `growth`, `managed_pro`, `scale`, `scale_plus`, `max`, `sh_starter`, `sh_core`, `sh_production`, `sh_scale`, `sh_scale_plus`) stay resolvable for existing subscriptions and are not listed. `sh_enterprise` is contact-sales. Do not send plan fields under `metadata`. See `docs/pricing.md`.                                                                                                |
| `connection_details`              | **Self-hosted:** nested `observe_api` with `cross_account_role_arn` required. **Managed:** omit for same-account; send a customer role ARN only for remote-account managed. Do not send `meter_role_arn`, `bus_lifecycle_role_arn`, or `workflow_deploy_role_arn` on create (`observe_api` is `.strict()`). `rstreams_secret_arn`, `rstreams_auth_arn`, and `code_bucket` are written by provisioning; callers do not send them. Namespace, `api_url`, and `stack_id` are always server-derived. Sending `observe_proxy_role_arn` is a 400. |

### Correct examples

**Free playground (shared)**

```json
{
  "operation": "create_instance",
  "name": "My playground",
  "region": "us-east-1",
  "instance_type": "shared"
}
```

**Paid `stack_fee` (managed, same-account)** — omit `cross_account_role_arn`;
the bus runs in the Loxtep control-plane account:

```json
{
  "operation": "create_instance",
  "name": "Production mesh",
  "region": "us-east-1",
  "instance_type": "managed",
  "plan_id": "stack_fee"
}
```

**Paid `stack_fee` (managed, remote customer account)** — same observe_api role
shape as self-hosted after `register_infrastructure`:

```json
{
  "operation": "create_instance",
  "name": "Production mesh",
  "region": "us-east-1",
  "instance_type": "managed",
  "plan_id": "stack_fee",
  "connection_details": {
    "observe_api": {
      "cross_account_role_arn": "arn:aws:iam::123456789012:role/LoxtepCrossAccountDeploymentRole"
    }
  }
}
```

Self-hosted create needs `name`, `region`, `instance_type: "self-hosted"`,
`plan_id: "sh_stack_fee"` and
`connection_details.observe_api.cross_account_role_arn` (the deployment role
`RoleArn` from **Self-hosted install** below). Do not send platform-owned fields
(`api_url`, `stack_id`, `metadata.routing`, `observe_api.namespace`,
`observe_api.observe_proxy_role_arn`, `code_bucket`) or plan metadata. Unknown
keys are a **400** `Unrecognized key`, not stripped. Full self-hosted shape and
every refused pattern:
[references/create-instance-validation.md](references/create-instance-validation.md).

### Workspaces and the selected instance

Managed and self-hosted instances keep workflow code and each project's
workspace in their own code bucket (`org-{org8}-{inst8}-{account}-code`); shared
instances use the platform bucket. Each instance holds its own copy of a
project's workspace.

Studio has one instance selector. The selected instance is where you edit,
deploy and observe. With no instance selected, deploy and Observe are refused.
The banner is `Select an instance to deploy and observe.` See
**`loxtep-deployments`**, Studio instance selector. A project with no copy on
the selected instance fails workspace reads with **409**
`project_metadata_unavailable`; Pull from GitHub on that instance to create it.

Bucket permissions, workspace resolution and every bucket error:
[references/workflow-code-bucket.md](references/workflow-code-bucket.md).

## Set / clear environment_key

`metadata.environment_key` is an open string (`stage`, `prod`, `dev`, or any
lowercase slug such as `franchise-austin`). Aliases only: `staging`→`stage`,
`production`→`prod`. Unset or blank is **env missing**; do not invent `prod`.
Hosted MCP `update_instance` rejects `metadata` and `environment_key`; set it
with the REST PUT. API, CLI, SDK and Studio detail:
[references/environment-key.md](references/environment-key.md).

## update_instance

`update_instance` (PUT `/organizations/instances/{instance_id}`) needs
`instances:update`; changing `upgrade_mode` needs `instances:admin`. The observe
namespace cannot be changed after creation (**400**). Before any update, read
[references/update-instance.md](references/update-instance.md) for the current
permission behavior, `aws_tags`, the Iceberg commit interval default
(`iceberg_default_commit_interval_seconds`; REST PUT only — Hosted MCP
`update_instance` does not expose it), `connector_vpc` / `connector_vpcs`,
upgrades and the Botmon Lite allowlist on a self-hosted upgrade.

## Self-hosted install flow

```text
1. get_deployment_urls → one_click_url, cli_command, terraform_code
2. user deploys the cross-account role stack and copies RoleArn
3. user updates that existing stack before the next bus install
4. register_infrastructure with RoleArn as cross_account_role_arn
   (once per remote AWS account; get_infrastructure lists every account)
5. create_instance with observe_api.cross_account_role_arn = that RoleArn
6. user completes Stripe Checkout in the app
7. poll list_instances until status = "active" (~20–30 minutes)
```

`register_infrastructure` returns **409** `tier_role_conflict` (and writes
nothing) when a stored meter or bus ARN on that entry differs. Every step's
arguments, responses and the role-stack update:
[references/self-hosted-install.md](references/self-hosted-install.md).

## Connector runtime on an instance (read-only first)

Public connectors run on shared `connectors-*` Lambdas off any VPC. Private
sources need `connectors-private-512` (probe, sample and unset ingest), which
attaches only to customer private subnets and a connector security group.
Inspect without mutating: `list_instances` (`active`), `get_infrastructure`,
`list_observe_bots` with `instance_id`. If the private function is missing,
collect two private subnet IDs (different AZs) and one connector security group
ID from the customer, then set `connection_details.connector_vpc` (ask first).
Detail: [references/connector-runtime.md](references/connector-runtime.md).

## Bring your own Lambda (BYOL)

Register a customer-deployed Lambda with LeoCron without a Studio workflow:
`register_custom_bot`, `list_custom_bots`, `get_custom_bot`,
`update_custom_bot`, `deregister_custom_bot`, `reconcile_custom_bots`. Dedicated
instances only; shared instances are rejected. Flow, arguments and failure
codes: [references/byol.md](references/byol.md).

<!-- BEGIN loxtep skill-scope (skill-package-v1) -->

## Agent-Scope Skill scope (`.loxtep/skills/loxtep-instances.yaml`)

Resource scope and operation permissions for this Agent-Scope Skill, conformant
with the [`skill-package-v1`](https://loxtep.io/schemas/skill-package-v1.json)
schema. Any resource type or operation not listed is **denied (fail-closed)**.
Identifier lists are empty placeholders — fill them with the specific resources
in your workspace. This declaration does not change the hosted MCP config
(`mcp.loxtep.io`).

```yaml
# .loxtep/skills/loxtep-instances.yaml
# Conforms to https://loxtep.io/schemas/skill-package-v1.json
# Fail-closed: this skill's facades are RBAC-governed and carry no data-mesh resource scope.
name: loxtep-instances
description: Runtime instance provisioning — RBAC/billing-governed; no data-mesh resource scope.
scope:
  data_products: []
  connectors: []
  workflows: []
  domains: []
  queues: []
permissions: {}
```

<!-- END loxtep skill-scope (skill-package-v1) -->

## Skill attribution (required)

MCP tool calls need a resolvable skill name. Prefer
`"_metadata": { "skill_name": "loxtep-instances" }` alongside other fields;
otherwise the server infers from the operation map or `X-Skill-Name`.
Unresolvable calls are denied (`MISSING_SKILL_ATTRIBUTION`). The skill name also
drives scope checks.

## Auth

If MCP returns missing JWT / auth errors, reconnect the Loxtep MCP server to
re-trigger OAuth (Agent-Scope Skill **loxtep-auth**).

## References

- [User story catalog](../../../docs/skills-user-stories.md) (story **S11**)
- Private connector path: **`connect-external-system`**
- Workflow deploy onto `connectors-private`: **`loxtep-deployments`**

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Connector runtime on an instance

Load this when you check whether an instance can run public or customer-VPC connectors, configure `connector_vpc` / `connector_vpcs`, or diagnose a missing `connectors-private-512` function.

## Connector runtime on an instance (read-only first)

Public SaaS connectors run on shared `connectors-{256,512,1024,2048}` Lambdas
(`vpc.enabled: false` on the runtimes microservice). Sources that are not
internet-reachable need a private connector function, which attaches only to
customer private subnets and a connector security group. Unset ingest and the
connectivity probe use `connectors-private-512`. Sizes `256`, `1024`, `2048`,
and `custom` also attach only to those subnets.

**Inspect (do not mutate):**

1. `list_instances` — confirm `status: active` and record `instance_id`. The
   payload has no VPC IDs, subnet IDs, or ARNs.
2. `get_infrastructure` — `cross_account_roles` and the external ID for managed
   and self-hosted. An empty list means no account is registered. One listed
   account does not cover a second account.
3. `loxtep_observe` → `list_observe_bots` with `instance_id` (permission
   `instances:read`). Look for `connectors-private-512` when the source is
   private. That name is the primary and probe function. Other private sizes
   attach to the same subnets.

```json
{ "operation": "list_observe_bots", "instance_id": "<uuid>" }
```

**Ownership:** the customer owns the VPC, two private subnet IDs, the connector
security group, routing, and source firewall rules. Loxtep packages the private
connector functions. The instance provisioner attaches every private tier when
`connection_details.connector_vpc` is set. Unset ingest and the probe use
`connectors-private-512`.

Additional networks go on `connection_details.connector_vpcs`: up to 7 entries,
each `{ "id", "subnet_ids", "security_group_id" }`. `id` is 1–16 characters
`[a-z0-9]` and `default` is reserved. A subnet or security group belongs to one
network. Each extra network gets its own copy of each private connector
function. The 512 copy, and unset, is `BotConnectorsPrivateAtt{Id}`. Other sizes
append the megabytes (`BotConnectorsPrivateAtt{Id}256`, `1024`, `2048`).
`custom` appends `Custom` (`BotConnectorsPrivateAtt{Id}Custom`). That attachment
logical id must not contain `connectorsprivate512`, because the primary 512
resolver matches that substring. A connector stays on the primary network unless
its metadata sets `connector_vpc_id` to an extra id. `connector_vpcs: null`
clears extras only. `connector_vpc: null` clears the primary network. Shared
instances reject both. Removing an extra network that a connector still uses
returns **409** (`Connector network in use`). The message names those connectors
and says to clear `connector_vpc_id` on them first.

A stored `connector_vpcs` that is absent or null means no extra networks. A
present value that does not match the list shape throws
`Invalid connection_details.connector_vpcs` and is not read as an empty list.

Set networking on the **instance** (ask the customer for two private subnet IDs
in different AZs and one security group ID):

At create:

```json
{
  "operation": "create_instance",
  "name": "<name>",
  "region": "<region>",
  "instance_type": "self-hosted",
  "plan_id": "sh_stack_fee",
  "connection_details": {
    "observe_api": {
      "cross_account_role_arn": "arn:aws:iam::123456789012:role/LoxtepCrossAccountDeploymentRole"
    },
    "connector_vpc": {
      "subnet_ids": ["subnet-0123456789abcdef0", "subnet-0fedcba9876543210"],
      "security_group_id": "sg-0123456789abcdef0"
    }
  }
}
```

On an existing instance (MCP `update_instance`, SDK, CLI, or the instance
settings UI):

```json
{
  "operation": "update_instance",
  "instance_id": "<uuid>",
  "connection_details": {
    "connector_vpc": {
      "subnet_ids": ["subnet-<az1>", "subnet-<az2>"],
      "security_group_id": "sg-<id>"
    }
  }
}
```

Reapply the runtimes stack without changing VPC (retry a failed attach, pick up
a new runtimes package):

```json
{
  "operation": "update_instance",
  "instance_id": "<uuid>",
  "force_runtimes_redeploy": true
}
```

If that call returns 500
`The instance update was not saved because the runtimes-deployment-requested event was not sent.`
(`error.details.code` `runtimes_deployment_requested_event_not_emitted`), the
update was not saved. `instances-updated` may already be on the bus and is not
recalled. Call `update_instance` again with the same arguments. Do not add
`force_runtimes_redeploy` only because this send failed. The example above is a
runtimes reapply when the networks stay the same, not the retry for a failed
send. See [update_instance](update-instance.md). This 500 sentence was not
captured from a live call (unverified).

Same fields on other surfaces (permission `instances:update` /
`instances:create`):

```ts
await client.workspace.instances.create({
  name, region, instance_type: 'self-hosted', plan_id: 'sh_stack_fee',
  connection_details: { observe_api: { cross_account_role_arn }, connector_vpc: { subnet_ids: [...], security_group_id } },
});
await client.workspace.instances.update(instanceId, {
  connection_details: { connector_vpc: { subnet_ids: [...], security_group_id } },
});
await client.workspace.instances.redeploy_runtimes(instanceId);
```

```bash
loxtep instances create --name <n> --region <region> --type self-hosted \
  --plan-id sh_stack_fee --cross-account-role-arn <arn> \
  --rstreams-secret-arn <arn> --rstreams-auth-arn <arn> \
  --subnet-id subnet-<az1> --subnet-id-2 subnet-<az2> --security-group-id sg-<id>
loxtep instances update <instance_id> \
  --subnet-id subnet-<az1> --subnet-id-2 subnet-<az2> --security-group-id sg-<id>
loxtep instances redeploy-runtimes <instance_id>
```

The HTTP API only requires `plan_id` and `cross_account_role_arn` at create. The
current CLI still implements the retired billing contract. On loxtep-sdk `main`
(`de6bc7c0e7380f3d1afee9556d5a5b6bd2b0dd4b`), `parseCreateInstanceArgs` L297–302
throws
`self-hosted requires --cross-account-role-arn, --rstreams-secret-arn, and --rstreams-auth-arn`
without `--rstreams-secret-arn` and `--rstreams-auth-arn`. The example includes
those flags only to document the old CLI limitation. Provisioning writes the
secret ARNs; prefer MCP or the app for paid creation. The TypeScript/CLI
snippets above use placeholders (`name`, `<n>`, `<uuid>`) and were **not** run
through the schemas. The JSON create and `register_infrastructure` bodies in
this skill were **not** re-checked against the schemas for this update
(unverified). Tracked at https://github.com/LoxtepInc/loxtep-sdk/issues/71 (CLI
still requires both secret ARNs and retired plan names).

The platform reapplies the per-instance runtimes stack (`force_redeploy`). The
customer does not run a Loxtep microservice deploy. Shared `connectors-*`
workers stay off the customer VPC.

CloudFormation `UPDATE_COMPLETE` is not proof that VPC attached. Confirm the
primary private connector Lambda (`botconnectorsprivate512…`) `VpcConfig`
SubnetIds and SecurityGroupIds match `connection_details.connector_vpc`. The
other private logical IDs (`connectors-private-256`, `1024`, `2048`, and the
custom private clone) receive the same `VpcConfig`. If a stack completed without
`VpcConfig`, retry after the organizations runtimes provisioner includes the
logical-ID template patch:

```bash
loxtep instances redeploy-runtimes <instance_id>
```

Runtimes upgrades keep `connector_vpc` on the instance record. Connector
create/test is **`connect-external-system`**. Workflow deploy onto the private
Lambda is **`loxtep-deployments`**.

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Private connectivity, runtime inspection and upgrades

Load this when the source is not reachable from the public internet, when
`connectors-private-512` is missing, or before an instance upgrade or redeploy
that could change VPC attachment.

## 2. Public vs private connectivity

Ask whether the source is reachable from the public internet.

| Signal                                                                              | Connectivity |
| ----------------------------------------------------------------------------------- | ------------ |
| User says the source is on a customer VPC / private subnet / not internet-reachable | Private      |
| Connector metadata `network_binding` is `customer_vpc` or `private`                 | Private      |
| Connector metadata `require_private_network: true`                                  | Private      |
| Otherwise, and the catalog type is a public SaaS/API                                | Public       |

`mongodb-source` / `mongodb` / `mongodb-destination` (`mongodb_destination`)
**workflow deploy** routes to `connectors-private` even without
`network_binding`. Unset ingest stays `connectors-private-512`. `256`, `512`,
`1024`, `2048`, and `custom` select that private size. The **org-connector test
probe** uses the private worker only when `network_binding` is
`customer_vpc`/`private` or `require_private_network` is true, and that probe
resolves `connectors-private-512`. Set `network_binding: "customer_vpc"` when
the source is private so test and ingest use the same path.

Shared `connectors-{256,512,1024,2048}` Lambdas stay off-VPC. Private sources
must not be tested in the connectors API Lambda.

## 3. Inspect instance connector runtime (read-only)

1. `loxtep_workspace` → `list_instances` — `instance_id`, `name`, `region`,
   `status`, `instance_type`, `plan`. Status must be `active`. This payload does
   not include ARNs or VPC IDs.
2. `loxtep_workspace` → `get_infrastructure` — registered deploy roles
   (`cross_account_roles`) for self-hosted and managed. An empty list means no
   AWS account is registered. One listed account does not cover a second
   account. Register each account with `register_infrastructure` (see
   **`loxtep-instances`**).
3. If more than one instance, **ask for `instance_id`**.
4. `loxtep_observe` → `list_observe_bots` with `instance_id` — look for a bot
   whose name contains `connectors-private-512` (private) or `connectors-`
   (public shared tiers). Permission: `instances:read`.
5. After a workflow is deployed: `loxtep_build` → `get_runtime_mapping`
   (`project_id`, optional `workflow_id`, optional `instance_id` for the
   instance you deployed to) — connection containers and bot/queue IDs. See
   **`loxtep-deployments`**.

Missing networking / permissions / deploy prerequisites:

| Finding                                                  | Likely gap                                                                                                      | Owner                                                                                     |
| -------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------- |
| Instance not `active`                                    | Finish instance provisioning                                                                                    | Loxtep + customer billing/role                                                            |
| No `connectors-private-512` bot                          | Runtimes stack missing customer subnet/SG inputs, or not deployed                                               | Loxtep deploy of **runtimes**; customer supplies subnet/SG IDs                            |
| `cross_account_roles` is empty                           | No deploy role is registered                                                                                    | Customer (role), then `register_infrastructure` once per account (**`loxtep-instances`**) |
| Connector has no `network_binding` but source is private | Metadata incomplete                                                                                             | Customer + `update_connector`                                                             |
| `PRIVATE_PROBE_FAILED` / cannot resolve private Lambda   | Runtimes stack name `org-{org8}-{inst8}-runtimes` (or `runtimes_stack_identifier`) missing the private function | Loxtep                                                                                    |
| `SSM_PARAMETER_TOO_LARGE` (HTTP 400)                     | A connector secret replicated for the private-network test is longer than 8192 characters                       | Customer: shorten the secret value                                                        |

Do not change ENIs, security groups, or routes in the AWS console.

## 4. Configure private connectivity (infrastructure)

**Ownership**

| Resource                                                                         | Owner                                                               |
| -------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| Source system, credentials, TLS CA, allowlists                                   | Customer                                                            |
| VPC, private subnets, security groups, routing, NACLs, source firewall           | Customer                                                            |
| Cross-account deploy role (`get_deployment_urls` → CloudFormation/CLI/Terraform) | Customer deploys; Loxtep registers                                  |
| Instance bus (rstreams) and per-instance **runtimes** stack                      | Loxtep instance provisioner (`create_instance` / `update_instance`) |
| Private connector functions (customer subnets and security group only)           | Loxtep packaging                                                    |
| Shared `connectors-*` workers                                                    | Loxtep (stay off customer VPC)                                      |

Private connector functions attach only to customer subnets and the connector
security group: `connectors-private-256`, `connectors-private-512`,
`connectors-private-1024`, `connectors-private-2048`, and the custom private
clone. Probe, sample, and unset ingest use `connectors-private-512`. The primary
resolver still matches `connectorsprivate512`.

Instance configuration (mutating; ask first). Customer provides **two private
subnet IDs** (different AZs) and **one connector security group ID** that can
reach the source and allow Lambda ENIs. Ask for these values. Do not guess.

1. Put them on the instance as `connection_details.connector_vpc` via
   `create_instance` (new) or `update_instance` / SDK / CLI / the instance
   settings UI (existing). See **`loxtep-instances`**. When the account has
   databases in more than one VPC, add `connection_details.connector_vpcs` on
   that instance with `create_instance`, `update_instance`, or the instance
   settings UI, and set the connector's `metadata.connector_vpc_id` to that
   network's `id`. Omit `connector_vpc_id` to stay on the primary network. A
   connection value wins over the org connector. An unknown id fails the probe
   and the deploy before the function is invoked. Removing an extra network that
   a connector still uses returns 409 (`Connector network in use`). A stored
   `connector_vpcs` value that is present but invalid throws
   `Invalid connection_details.connector_vpcs` and is not read as an empty list.
2. Instance create already provisions the runtimes stack. `update_instance` with
   a `connector_vpc` change, or `force_runtimes_redeploy: true` (SDK
   `redeploy_runtimes` / CLI `loxtep instances redeploy-runtimes`), reapplies
   that stack (`force_redeploy`).
3. Confirm with `list_observe_bots` (`instance_id`) that
   `connectors-private-512` exists. Shared `botconnectors` stay off the customer
   VPC.

Security group / routing the customer must allow (ask them to confirm):

- Ingress from the connector SG to the source port (for example MongoDB 27017)
- Egress from the connector SG to the source and to AWS SSM (credential replica)
  and the instance bus
- Route tables so the chosen subnets reach the source (peering, TGW, or local
  VPC)

## 10. Preserve networking and configuration across upgrades

- Keep `network_binding` / `require_private_network` and SSM refs on the **org
  connector**. Workflow redeploy hydrates connection `entity_config` from
  `connector_id` (connection fields still win).
- Do not clear `credential_parameter_store_refs`. Resubmitting `[REDACTED]`
  keeps the existing SSM parameter.
- `deploy_workflow` / `force_redeploy` does not change VPC attachment. Private
  connections re-register on the private tier that matches `runtime_memory_mb`
  (`connectors-private-256`, `512`, `1024`, `2048`, or `custom`). Unset memory
  stays `connectors-private-512`.
- Keep `connection_details.connector_vpc` on the instance. Clearing it and
  saving removes `VpcConfig` from every private connector function, including
  `connectors-private-512`.
- Shared `connectors-*` workers must remain `vpc.enabled: false`.

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Self-hosted install flow

Load this for the full self-hosted install: `get_deployment_urls`, deploying and
updating the cross-account role stack, `register_infrastructure` (including
`tier_role_conflict`), `get_infrastructure`, and `create_instance` with the
role.

## Self-hosted install flow (new operations)

Self-hosted instances run the entire rstreams data plane in the customer AWS
account. Three operations drive the install end-to-end from MCP — no raw REST or
AWS console needed (though the user must still deploy the IAM role in their AWS
account, which they do via the one-click URL the operation gives them).

### 1. `get_deployment_urls` — step 1

No arguments (the organization is resolved from the authenticated session).

```json
{ "operation": "get_deployment_urls" }
```

The HTTP body is `{ "success": true, "data": <onboarding package> }`. `data`
fields from `generateOnboardingPackage` are `organization_id`, `region`,
`external_id`, `loxtep_account_id`, `role_name_suffix`, `deployment_role_name`,
`deployment_stack_name`, `deployment_options` (`one_click_url`,
`template_download_url`, `cli_command`, `terraform_code`), `instructions`, and
`next_steps`. `deployment_role_name` is `LoxtepCrossAccountDeploymentRole` plus
`role_name_suffix`. `cli_command` prints stack output `RoleArn`. After the stack
completes, the user copies `RoleArn`.

This operation also persists `external_id` into `organizations.attributes` and
Secrets Manager (`loxtep/org/{org_id}/external-id`). Bus install reads that
secret, so this call is **required** before step 3. `role_name_suffix` is the
first 8 characters of the organization id when the generator supplies one.

### 2. `register_infrastructure` — once per remote AWS account

Send the stack output `RoleArn` as `cross_account_role_arn`, `meter_role_arn`,
and `bus_lifecycle_role_arn` (the same ARN). Send `workflow_deploy_role_arn`
with `attach_control_plane: true` when workflow deploy should store that field.
Do this before relying on the tier fields. A body that sends only
`cross_account_role_arn` records that ARN as `meter_role_arn`,
`bus_lifecycle_role_arn`, and `workflow_deploy_role_arn` on the
`cross_account_roles` entry whose `arn` equals that RoleArn, and sets
`control_plane_attached` to true, when that entry's `meter_role_arn` and
`bus_lifecycle_role_arn` are empty or already that RoleArn. Other entries in the
same AWS account keep their tier fields. A stored meter or bus ARN on that entry
that differs returns **409** `tier_role_conflict`. `details.fields` lists
`meter_role_arn` and/or `bus_lifecycle_role_arn`. One field differs with
`Registered meter_role_arn differs from this RoleArn. Send explicit tier ARNs.`
Both differ with
`Registered meter_role_arn and bus_lifecycle_role_arn differ from this RoleArn. Send explicit tier ARNs.`
Nothing is written. Workflow deploy and `control_plane_attached` are not part of
that check. `cross_account_role_arn` is the account key. All ARNs must be the
same AWS account. Call again for another account. Earlier accounts stay. A new
account past 32 returns **400**
`An organization can register at most 32 AWS accounts.` The Create Instance
dialog **Register** button sends only `cross_account_role_arn`. That records the
three tier roles on that same entry. Entering an ARN that is already registered
with both `meter_role_arn` and `bus_lifecycle_role_arn` set selects that account
without a PUT even when `workflow_deploy_role_arn` is empty (toast:
`This instance will use that AWS account.`). Entering a registered pre-tier ARN
(no meter or bus) registers it again, which fills its tier roles. Entering a
registered ARN with only one of meter or bus set also registers it again (PUT).
That PUT returns **409** `tier_role_conflict` if the stored meter or bus ARN
differs from the RoleArn.

A body that also sends `meter_role_arn`, `bus_lifecycle_role_arn`,
`workflow_deploy_role_arn`, or `attach_control_plane` uses those fields instead
of writing the single `RoleArn` into every tier. Meter and bus are both
required. `workflow_deploy_role_arn` is stored on that path only when
`attach_control_plane` is true.

A successful single `RoleArn` registration records `meter_role_arn`,
`bus_lifecycle_role_arn`, and `workflow_deploy_role_arn` on the
`cross_account_roles` entry whose `arn` equals that RoleArn, and copies those
ARNs onto an instance whose candidate ARN is in that AWS account, whose stored
`cross_account_role_arn` is unset or equals the sent ARN, and whose `status` is
not `detached`. A detached instance stays unchanged. An instance in that account
that names a different `cross_account_role_arn` stays unchanged. A later
infrastructure PUT does not restore bus or workflow ARNs that detach cleared on
a detached instance. Other entries in the same AWS account keep their tier
fields. The **409** writes nothing and does not copy. When meter and bus ARNs
are present, the handler records those fields on that same entry and copies them
onto those same instances, and copies `workflow_deploy_role_arn` when
`attach_control_plane` is true. The organization row, the instance copies, and
the `organization-infrastructure-registered` event are one database transaction.
Bad `connection_details` JSON or a candidate ARN that is not an IAM role ARN
returns **500**
`Cannot copy tier roles onto instance ${instance_id}: ${detail}`.
`error.details.code` is `instance_tier_copy_failed` and
`error.details.instance_id` is that instance id. The transaction rolls back. The
organization row and instance rows stay as they were before the call, and the
event is not sent.

Tier **400** messages:

- `meter_role_arn is required when registering tier roles`
- `bus_lifecycle_role_arn is required when registering tier roles`
- `workflow_deploy_role_arn is required when attach_control_plane is true`
- `attach_control_plane must be true to record workflow_deploy_role_arn`
- `All role ARNs in one registration must belong to the same AWS account`

On the explicit tier path, send `workflow_deploy_role_arn` with
`attach_control_plane: true` to store that field. Use the same `RoleArn`. A
registration that sends meter and bus without `attach_control_plane: true`
clears `workflow_deploy_role_arn` on the `cross_account_roles` entry whose `arn`
equals the sent `cross_account_role_arn`, and on instances that receive that
copy. Other entries in the same AWS account keep their tier fields. A detached
instance stays unchanged. An instance whose stored `cross_account_role_arn` is
set and differs from the sent ARN stays unchanged. A single `RoleArn`
registration that is accepted stores the workflow role and sets
`control_plane_attached` to true on that same entry.

```json
{
  "operation": "register_infrastructure",
  "cross_account_role_arn": "arn:aws:iam::987654321098:role/LoxtepCrossAccountDeploymentRole",
  "region": "us-east-1"
}
```

`region` is optional and defaults to the organization's preferred region, or
`us-east-1`. The response lists every account. Each entry can include
`meter_role_arn`, `bus_lifecycle_role_arn`, `workflow_deploy_role_arn`, and
`control_plane_attached`. `cross_account_role_arn` on the response is the
account key just sent. The stored first account key stays the first `arn`. These
JSON bodies were not run (unverified).

### Update the existing cross-account role stack

Before the next bus install, the customer updates the stack that already created
the role. A new stack does not replace the role the instance uses.

```bash
aws cloudformation update-stack \
  --stack-name <existing-cross-account-role-stack> \
  --template-body file://cross-account-role-template.yaml \
  --parameters ParameterKey=LoxtepAccountId,UsePreviousValue=true \
               ParameterKey=ExternalId,UsePreviousValue=true \
               ParameterKey=RoleNameSuffix,UsePreviousValue=true \
  --capabilities CAPABILITY_NAMED_IAM
```

The bus stack attaches managed policy
`LoxtepDeployObserveApiInvoke-<stack name>`. The boundary allows
`iam:AttachRolePolicy` and `iam:DetachRolePolicy` on the deployment role only
when `iam:PolicyARN` is
`arn:aws:iam::<account>:policy/LoxtepDeployObserveApiInvoke-*`.
`iam:DeleteRolePolicy` stays denied. Inline policy
`LoxtepDeploymentRoleObserveApiInvokePolicy` is retained. Its IAM name is
`<stack name>-deploy-observe-api-invoke`.

A stack in `ROLLBACK_FAILED` or `DELETE_FAILED` because CloudFormation is
deleting that inline policy needs an administrator who is not the deployment
role. Use the role name from `RoleArn` when `RoleNameSuffix` is set.

```bash
aws iam delete-role-policy \
  --role-name LoxtepCrossAccountDeploymentRole \
  --policy-name <stack-name>-deploy-observe-api-invoke
aws cloudformation continue-update-rollback --stack-name <bus-stack-name>
aws cloudformation delete-stack --stack-name <bus-stack-name>
```

`continue-update-rollback` is for `UPDATE_ROLLBACK_FAILED`. `delete-stack` is
for `ROLLBACK_FAILED` and `DELETE_FAILED`. If the stack is still the three-role
template, the update removes `LoxtepMeterRole`, `LoxtepBusLifecycleRole`, and
`LoxtepWorkflowDeployRole`. Record the stack output `RoleArn` as
`cross_account_role_arn`, `meter_role_arn`, and `bus_lifecycle_role_arn` (the
same ARN). Send `workflow_deploy_role_arn` with `attach_control_plane: true`
when workflow deploy should store that field. Do this before relying on the tier
fields. A body that sends only `cross_account_role_arn` records that ARN as
`meter_role_arn`, `bus_lifecycle_role_arn`, and `workflow_deploy_role_arn` on
the `cross_account_roles` entry whose `arn` equals that RoleArn, and sets
`control_plane_attached` to true, when that entry's meter and bus ARNs are empty
or already that RoleArn. Other entries in the same AWS account keep their tier
fields. A stored meter or bus ARN on that entry that differs returns **409**
`tier_role_conflict` and writes nothing. The Terraform snippet does not create
`LoxtepMaxPermissionsBoundary`. These commands were not run in a customer
account (unverified).

### 3. `get_infrastructure` — list registered accounts

No arguments. Returns `cross_account_roles` and the external ID.
`cross_account_role_arn` is the first registered role. An empty
`cross_account_roles` list means no account is registered yet. One listed
account does not cover a second account. Do not skip `register_infrastructure`
for stage or production because this call already shows one role.

```json
{ "operation": "get_infrastructure" }
```

### 4. `create_instance` — pass the chosen role

See the [self-hosted example](create-instance-validation.md). Pass the role ARN
for the account this instance runs in. After the two registrations above, a
production instance sends the production ARN:

```json
{
  "operation": "create_instance",
  "name": "Production mesh",
  "region": "us-east-1",
  "instance_type": "self-hosted",
  "plan_id": "sh_stack_fee",
  "connection_details": {
    "observe_api": {
      "cross_account_role_arn": "arn:aws:iam::987654321098:role/LoxtepCrossAccountDeploymentRole"
    }
  }
}
```

`rstreams_secret_arn` and `rstreams_auth_arn` are written by provisioning;
callers do not send them. The create returns `payment_pending`; the user
completes Stripe Checkout in the app. AWS resources remain billed separately to
the customer account. An ARN that is not registered returns **400**
`Register this AWS account before creating the instance.` When both meter and
bus are empty on the matched entry, create succeeds and uses that entry's `arn`
for meter, bus, and workflow (stored `workflow_deploy_role_arn` if present).
Exactly one of meter or bus stored and the other empty returns **400**
`missing_tier_role` and does not reserve `payment_pending`.
`details.missing_tiers` names the missing tier. The message names that field.

### Full flow in one agent turn

```text
user:   "Let's set up a self-hosted Loxtep instance in my AWS account."
agent:  1. get_deployment_urls → one_click_url, cli_command, terraform_code
        2. user deploys the stack and copies RoleArn
        3. user updates that existing stack before the next bus install
        4. register_infrastructure with RoleArn as cross_account_role_arn
        5. create_instance with observe_api.cross_account_role_arn set to that RoleArn
        6. directs the user to complete Stripe Checkout in the app
        7. polls list_instances until status="active" (~20–30 minutes)
```

Bus install assumes `bus_lifecycle_role_arn` with the external ID from step 1
and deploys the rstreams stack. Observe signing uses `meter_role_arn`, then
`cross_account_role_arn`, then `observe_proxy_role_arn`.

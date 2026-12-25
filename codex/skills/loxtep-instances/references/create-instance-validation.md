<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# create_instance: self-hosted shape and refused patterns

Load this when you create a self-hosted instance, or `create_instance` returns a
400 (`Unrecognized key`, platform-owned field, plan/hosting mismatch,
`missing_tier_role`).

### Self-hosted example (shape)

**Required fields for self-hosted** (validated in
`_core/src/validation/organizations-instances-post.ts`):

- `name`, `region`, `instance_type: "self-hosted"`
- `plan_id`: `sh_stack_fee` for new instances (legacy self-hosted credit ids
  stay resolvable for existing subscriptions)
- `connection_details.observe_api.cross_account_role_arn` — the deployment role
  `RoleArn` for the AWS account this instance runs in. Self-hosted create
  matches a registered account whose `arn` or `bus_lifecycle_role_arn` equals
  that value. A miss returns **400**
  `Register this AWS account before creating the instance.` When both meter and
  bus are empty on that entry, create succeeds and sets `meter_role_arn`,
  `bus_lifecycle_role_arn`, and `workflow_deploy_role_arn` on the instance to
  the entry's `arn` (workflow uses the stored `workflow_deploy_role_arn` when
  present). When both meter and bus are stored, create copies them and, when
  stored, `workflow_deploy_role_arn`. Exactly one of meter or bus stored and the
  other empty returns **400** `missing_tier_role` before an instance row or a
  `payment_pending` reservation. `details.missing_tiers` names the missing tier
  (`meter` or `bus_lifecycle`). `details.field` and `details.tier` name that
  role. The message names the missing field
  (`Missing bus_lifecycle_role_arn for self-hosted instance create. Record the deployment role ARN from the cross-account template.`
  when bus is missing). Leave meter, bus, and workflow fields off create.
- Do **not** send `rstreams_secret_arn` or `rstreams_auth_arn` — they are
  written by provisioning from the deployed stack's outputs. Sending
  `observe_proxy_role_arn` is a 400.

```json
{
  "operation": "create_instance",
  "name": "Customer VPC mesh",
  "region": "us-east-1",
  "instance_type": "self-hosted",
  "plan_id": "sh_stack_fee",
  "connection_details": {
    "observe_api": {
      "cross_account_role_arn": "arn:aws:iam::123456789012:role/LoxtepCrossAccountDeploymentRole"
    }
  }
}
```

Only `cross_account_role_arn` is required on `observe_api` at create.
`rstreams_secret_arn`, `rstreams_auth_arn`, and `code_bucket` are written by
provisioning; callers do not send them. See
[Workflow code bucket](workflow-code-bucket.md).

### Wrong patterns (validation / API error)

Each hit is a **400** (one issue per field). MCP `create_instance` maps to the
same `PostInputSchema`. `CreateInstanceMcpFlatInputSchema`, `PostInputSchema`,
and `InstanceConfigSchema` are `.strict()`: an unknown key is
`Unrecognized key: "<key>"` (`unrecognized_keys`). A top-level MCP `api_url` is
that 400, not dropped (`Validation failed: : Unrecognized key: "api_url"` after
the facade strips `operation`; HTTP `details.field` is `"root"`).
`connection_details` is still `.passthrough()`. `observe_api` is `.strict()`. A
strict failure reports only the unknown key; platform-owned field refusals on
the same request are not listed until the unknown keys are removed (for example
MCP `instance_typo` plus `observe_api.namespace` returns only
`Unrecognized key: "instance_typo"`).

- A plan ID paired with the wrong hosting model is invalid.
- `payment_method_id` and `price_id` are not accepted create arguments.
- **Self-hosted** without
  **`connection_details.observe_api.cross_account_role_arn`** — **invalid**.
  Same-account managed may omit it.
- Platform-owned fields — do **not** send `api_url`, `stack_id`,
  `metadata.routing`, `observe_api.namespace`, or
  `observe_api.observe_proxy_role_arn`. Messages:
  `api_url is set by the platform; do not send it.`,
  `stack_id is set by the platform; do not send it.`,
  `metadata.routing (observe namespace) is set by the platform; do not send it.`,
  `observe_api.namespace is derived by the platform; do not send it.`,
  `observe_api.observe_proxy_role_arn is written by provisioning; do not send it.`
- Plan metadata — do **not** send `metadata.subscription`, `metadata.tier`,
  `metadata.plan_id`, `metadata.limits`, or `metadata.subscription_details`.
  Message:
  `metadata.<key> is set by the platform from plan_id; send plan_id instead.`
- Shared instances: `cross_account_role_arn`, `external_id`,
  `rstreams_secret_arn`, and `rstreams_auth_arn` are refused
  (`observe_api.<key> is not accepted for shared instances.`).
- Managed / self-hosted: `cross_account_role_arn` must be
  `arn:aws:iam::<12 digits>:role/...`. `rstreams_secret_arn` and
  `rstreams_auth_arn` are written by provisioning; callers do not send them.
- Unknown keys on the MCP flat input, the HTTP body, or `instance_config` (for
  example `instance_typo`, top-level MCP `api_url`, HTTP `paymentMethodId`) are
  a **400** `Unrecognized key: "<key>"`, not stripped. Unknown `observe_api`
  keys (for example `api_base_url`) are the same. Extra keys under
  `connection_details` (other than `observe_api`) are still allowed.
  `code_bucket` is one of those extra create keys. Do not send it. Provisioning
  replaces whatever is stored with the computed bucket name when it records the
  field. Update rejects `code_bucket` (`Unrecognized key: "code_bucket"`).

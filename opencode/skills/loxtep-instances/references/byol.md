<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Bring your own Lambda (BYOL)

Load this when the user registers, updates, lists, deregisters or reconciles a
customer-deployed Lambda (`register_custom_bot` and related) on a dedicated
instance, or a BYOL call fails.

## Bring your own Lambda (BYOL)

Register a customer-deployed Lambda with LeoCron **without** Studio workflow
deploy. Dedicated instances only. Customer accounts need `external_id` and
either `workflow_deploy_role_arn` or `cross_account_role_arn`. A recorded
workflow ARN wins. Both empty returns **500** with `MissingTierRoleError`
(`Missing workflow_deploy_role_arn for bot registration. Record the deployment role ARN from the cross-account template.`).
A missing `external_id` returns **400**
`Instance is missing dedicated BYOL prerequisites: connection_details.observe_api.external_id. Complete self-hosted/managed provisioning (cross-account role + external_id) first.`
Shared instances are rejected.

**Projects / Studio deploy are not required for the function.** Registration
creates `{bot_id}-in` / `-out` / `-errors`. Bind a catalog data product to the
publish queue (`{bot_id}-out`) afterward. Do not create a Studio workflow to
“connect” the Lambda. Do not pass `source_queue` / `destination_queue` as a
workflow container queue (`w-…-queue-…`).

**When to use which (hybrid OK):** BYOL = customer-owned Lambda on the bus.
Connector **Trigger** ingest / **Target** delivery = Loxtep workflow hops
(`connect-external-system`, `data-workflows`, delivery guide). Studio custom
code (MicroVM) = Loxtep hosts the hop. Mix on one dedicated instance; join via
queue name + catalog bind — not by retargeting BYOL cron onto `w-…-queue-…`.

Customer guide: `/docs/guides/bring-your-own-lambda` (section **When to use
which**).

### Agent flow

1. `list_instances` — confirm instance type is not `shared`.
2. Ensure the Lambda is in the **same AWS account/region** as the instance bus.
3. `loxtep instances stream-config` / REST stream-config for bus resource names
   (not over MCP). Tell the customer to set `RSTREAMS_CONFIG_SECRET` and
   `LEOAUTH_CONFIG_SECRET` on the function.
4. Register (leave queues default):

```json
{
  "operation": "register_custom_bot",
  "instance_id": "<uuid>",
  "name": "My Worker",
  "slug": "my-worker",
  "lambda_name": "my-company-worker",
  "paused": true,
  "_metadata": { "skill_name": "loxtep-instances" }
}
```

5. Return `iam_policy` + checklist from the response; customer attaches IAM to
   the Lambda role.
6. **Bind a data product to `{bot_id}-out`** (not `-in` / `-errors`):
   - Prefer dry-run then run
     `POST /dataproducts/dataproducts/runtime-queue-reconciliation`
     (`instance_id`, `dry_run`). Needs `system:admin` | `data_products:admin` |
     `instances:update` (skill **data-product-modeling**). Do not instruct
     customers to set internal storage queue fields — bindings come from
     reconciliation or deploy.
   - Stub insert needs an active org project (placeholder deployment/workflow is
     DB-only). If there is no project, say stub insert will skip until one
     exists — still do not invent a Studio graph for the Lambda.
   - List stubs: `GET /dataproducts?synthetic_visibility=include`.
7. Unpause in Observe (LeoCron `paused` is runtime SoT after first register).
8. Optional: `reconcile_custom_bots` for catalog ↔ LeoCron drift.

CLI (SDK): `loxtep bots register|list|get|update|deregister|reconcile`.

Permissions: `instances:bots:write` / `instances:bots:read`.

### Failure codes

Custom-bot MCP tools keep a distinct `error_code` (copied to
`error.details.code` on tools/call). Codes below are from unit tests, not live
calls.

| Condition                                                     | REST | MCP HTTP                | `error_code`                   | Fix                                                                                                                                               |
| ------------------------------------------------------------- | ---- | ----------------------- | ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| Expired or missing session                                    | 401  | 401 (`unauthenticated`) | `session_expired`              | Re-authenticate (`loxtep-auth`)                                                                                                                   |
| Lacks `instances:bots:read` / `write`                         | 403  | 403 (`forbidden`)       | `missing_grant`                | Ask an admin for the grant                                                                                                                        |
| AWS refused a call on the caller's behalf                     | 403  | 403 (`forbidden`)       | `runtime_authorization_failed` | Check the instance cross-account role                                                                                                             |
| Bot id is not a BYOL custom bot (for example `bot:w-…-xfm-…`) | 422  | 400 (`validation`)      | `unsupported_bot_type`         | Do not call `update_custom_bot` / `loxtep bots` with `paused`. Pause a workflow-managed bot with `loxtep_observe` `save_bot` (`instances:update`) |

`paused` on `update_custom_bot` / `loxtep bots update` applies only to BYOL
custom bots. `get_custom_bot` refuses a workflow-managed id with
`unsupported_bot_type` (not 404), before any registration or Observe call.

<!-- SCOPE_BLOCK -->

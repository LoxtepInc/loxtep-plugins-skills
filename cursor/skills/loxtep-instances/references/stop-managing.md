<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Stop managing (detach) and delete an instance

Load this when an instance shows `status: detached`, a call returns `INSTANCE_DETACHED`, or the user asks to stop managing or delete an instance (platform staff only).

## Stop managing an instance

`list_instances` can return `status` `detached`.

**Stop managing** calls `POST /organizations/instances/{instance_id}/detach`.
Only an active platform-organization `super_admin` or `support_agent` can call
it. `instances:delete` does not authorize detach. Anyone else receives **403**
`You can't stop managing this instance.` (`error.details.code`
`platform_staff_required`). A failed staff lookup returns **500**
`Could not verify who can stop managing this instance.` (`error.details.code`
`platform_staff_lookup_failed`). `bots` is `leave` (default) or `pause`.
Platform Admin's Stop managing control sends only that `bots` field. It does not
send `cross_account_access`. When the instance is self-hosted, or `observe_api`
holds a customer role ARN (a value that is not `ObserveProxyRole`), the body
also needs `cross_account_access`: `meter` or `none`. Omitting it returns
**400**
`Choose cross_account_access meter or none before detaching this instance.`
`meter` keeps `meter_role_arn` and `cross_account_role_arn` and removes
`bus_lifecycle_role_arn` and `workflow_deploy_role_arn`. `none` removes all
four. Detach does not delete IAM roles and does not change the organization
registration. It stores `metadata.cross_account_access`, sets
`metadata.control_plane` to `detached`, and sets `metadata.deploy_role_use` to
`stopped`. An already-detached instance returns **200** with `data.idempotent`
`true` and does not apply the choice again. A later
`PUT /organizations/organizations/{org_id}/infrastructure` does not restore the
cleared `bus_lifecycle_role_arn` or `workflow_deploy_role_arn` on a detached
instance. Registration leaves that instance unchanged.

While `status` is `detached`:

- `update_instance` and `PUT /organizations/instances/{instance_id}` return
  **409** `INSTANCE_DETACHED`:
  `This instance is not managed. Deploy a project to attach it again.`
- `POST /organizations/instances/{instance_id}/upgrade` returns **409**
  `INSTANCE_DETACHED`:
  `This instance is not managed. Deploy a project to attach it again before upgrading.`
- `POST /organizations/instances/{instance_id}/context-refresh` returns **409**
  `INSTANCE_DETACHED`:
  `This instance is not managed. Deploy a project to attach it again before requesting a context refresh.`
- Health is degraded: `Loxtep is not managing this instance. It keeps running.`
  Deep health (`GET /organizations/instances/{instance_id}/health?deep=true`)
  does not poll the instance.

Deploying a project or a workflow to that instance attaches it again (`status`
returns to `active`).

A customer org member, including an org admin with `instances:delete`, does not
call `DELETE /organizations/instances/{instance_id}`. That call returns **403**
`instance_delete_forbidden`. Only a platform-organization `super_admin` or
`support_agent` deletes, from Platform Admin. For that caller, DELETE returns
**400** `STACK_TEARDOWN_CONFIRMATION_REQUIRED` when the instance is self-hosted
(`metadata.instance_type` or `connection_details.type`) and metadata has a
non-empty `stack_name`, `rstreams_stack_prefix`, or `runtimes_stack_name`,
unless the body is `{ "confirm_stack_teardown": true }`. `stack_id` alone does
not require that flag. Platform Admin sends that body only when **Remove the
stack for this instance** is checked. An unchecked control omits the body.

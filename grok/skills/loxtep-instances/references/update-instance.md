<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# update_instance: permissions, namespace, tags, VPC, upgrades

Load this before `update_instance` (403 permission issues, observe namespace
refusals, `aws_tags`, `connector_vpc`, upgrade mode, Botmon Lite allowlist on a
self-hosted upgrade).

## update_instance

Intended policy: `update_instance` / **PUT**
`/organizations/instances/{instance_id}` needs `instances:update` alone for
non-upgrade fields. Changing `upgrade_mode` needs `instances:admin` (or
`system:admin`). The Admin role is granted both.

> **Known issue:** Today that PUT also requires `organizations:write`, so
> Engineer-role users currently get **403** on any instance PUT. Admin is
> unaffected because `ADMIN_PERMISSIONS` also includes `organizations:write`
> (`20260621120000_rbac_consolidation.js`). `instances:admin` plus
> `instances:update` alone would still 403. This is a bug tracked in #4747. Do
> not treat the extra `organizations:write` check as policy.

A detached instance returns **409** `INSTANCE_DETACHED`
(`This instance is not managed. Deploy a project to attach it again.`) before
any save. See [Stop managing an instance](stop-managing.md).

Observe namespace is set at instance creation. `update_instance` (PUT
`/organizations/instances/{instance_id}`, SDK
`client.workspace.instances.update`, CLI `loxtep instances update`) rejects any
attempt to set, change, or remove it with **400** (`ValidationFailed`:
`Observe namespace is set at account creation and cannot be changed`). Do not
send `metadata.observe_namespace`, `metadata.observeNamespace`, or
`metadata.routing.observe_namespace` / `observeNamespace`, and do not send
`routing: {}` or `routing: null` to wipe it.

**AWS tags.** `aws_tags` (PUT body field, not `metadata`) is the customer's list
of AWS tags for a managed or self-hosted instance:
`[{"key": "CostCenter", "value": "1234"}]`. It is separate from the billing
category, which is only for Loxtep's own reports. It replaces the stored list,
and `[]` clears it. On create, send the same list as `metadata.aws_tags`.
`metadata.aws_tags` on update is refused.

Install and upgrade merge the list under the Loxtep system tags onto the
instance's rstreams bus stack, runtimes stack, the Loxtep-owned `cdk-loxtep`
toolkit stack and the Iceberg S3 Tables bucket. `organization_id`, `instance_id`
and every `loxtep:*` key are set by Loxtep and win. Resources a stack already
holds get the tags, because the upgrade updates the existing stack. A changed
list is saved and a same-version upgrade is requested
(`reason: aws_tags_updated`), like the Botmon Lite allowlist.

Refused with **400**, nothing saved: an `aws:` or `loxtep:` key (any case),
`organization_id`, `instance_id`, a key over 128 characters, a value over 256, a
repeated key, a character AWS does not allow, more than 45 tags, and any tags on
a shared instance. **409** when the instance has no core version yet. Removing a
tag removes it from the bus, runtimes and Iceberg bucket. It stays on
`cdk-loxtep`, because Loxtep cannot tell which tags on that stack it added.
These statuses and sentences come from the handler and its tests. They were not
captured from a live API call (unverified).

**Iceberg commit interval default.** `iceberg_default_commit_interval_seconds`
(PUT body field, not `metadata`) is the instance default for the minimum seconds
between Iceberg commits once a data product's writer has caught up: an integer
from 10 to 3600, or `null` to clear it to the built-in 60. A data product's
`iceberg_config.commit_interval_seconds` overrides it. Lower makes data visible
sooner and costs more, because each commit writes up to one data file and one
delete file per touched partition. It is saved as
`metadata.iceberg_default_commit_interval_seconds` and applied to the instance
in the same transaction through botmon
`PUT /api/settings/iceberg_writer_settings`. The writer reads it within a
minute. No upgrade. **400** on a shared instance (its bus serves other
organizations), on a value out of range, and on
`metadata.iceberg_default_commit_interval_seconds`. **502** when the instance
does not accept it; nothing is saved. These come from the handler and its tests,
not a live call (unverified).

The row update and the sends run in one database transaction. A failed send
rolls the update back. The raw exception is logged. The client gets the sentence
and `error.details.code`. These sentences were not captured from a live API call
(unverified).

The update sends `instances-updated` after the row write. If that send throws,
the call returns HTTP **500** with message
`The instance update was not saved because the instances-updated event was not sent.`
`error.details.code` is `instance_updated_event_not_emitted` and
`error.details.instance_id` is the instance id. Nothing from this call is saved.
`runtimes-deployment-requested` and the Botmon Lite upgrade request are not
sent. Send the same update again. A later attempt sends `instances-updated`
again with a new timestamp. The handler does not skip that send.

`runtimes-deployment-requested` is sent only after `instances-updated` returns,
and only for `managed` or `self-hosted` when connector networks changed or
`force_runtimes_redeploy` is `true`. Shared instances do not send it. If that
send throws, the call returns HTTP **500** with message
`The instance update was not saved because the runtimes-deployment-requested event was not sent.`
`error.details.code` is `runtimes_deployment_requested_event_not_emitted` and
`error.details.instance_id` is the instance id. The update is not saved.
`instances-updated` may already be on the bus and is not recalled. Send the same
update again. The stored networks did not change, so the same body still queues
`runtimes-deployment-requested` when it changes the networks or sets
`force_runtimes_redeploy` to `true`. Do not add `force_runtimes_redeploy` only
because this send failed. That flag is how a caller asks for a runtimes update
when the networks did not change. The handler does not deduplicate either event.
The runtimes event sets `metadata.force_redeploy` to `true`, and the runtimes
bot updates a stack that is already deployed when that flag is set. That submit
also records `connection_details.code_bucket`. See
[Workflow code bucket](workflow-code-bucket.md).

A changed Botmon Lite allowlist has no compensating restore. A missing
`metadata.core_version` is still **409** before the update (see below). If the
upgrade request itself fails, the call returns HTTP **500**
`Botmon Lite allowlist was not applied because the upgrade request failed. The instance update was not saved.`
`error.details.code` is `instance_upgrade_requested_event_not_emitted` and
`error.details.instance_id` is the instance id. It has no `rollback_failed`. The
update is not saved. Earlier sends from that call can already be on the bus.
Send the same update again.

### Botmon Lite allowlist on a self-hosted upgrade

A detached instance returns **409** `INSTANCE_DETACHED`
(`This instance is not managed. Deploy a project to attach it again before upgrading.`)
and does not queue the upgrade. See
[Stop managing an instance](stop-managing.md).

`POST /organizations/instances/{instance_id}/upgrade` queues
`instances-upgrade-requested` and returns `upgrade_status` `accepted`. The
allowlist check runs in the upgrade bot.

On a self-hosted upgrade, a stored `metadata.botmon_lite_allowed_cidrs` is sent
as `BotmonLiteAllowedCidrs`. A missing list and an explicit empty list are
deny-all: Observe Lite stays closed and the upgrade continues. A corrupt stored
list fails before the stack update. `process-instances-upgrade-requested` throws
`upgradeAttemptError` and does not record the failed upgrade.
`process-instances-upgrade-failed` sets `metadata.upgrade_status` to `failed`,
`metadata.upgrade_error` to the message, and `metadata.upgrade_failed_at`. It
emits `instance.upgrade.failed`. `metadata.core_version` stays unchanged. Read
those fields on `GET /organizations/instances/{instance_id}`. Messages:

- `Invalid allowed IP '<value>': expected an IPv4 address or CIDR like 203.0.113.7 or 10.0.0.0/8`
- `Invalid allowed IP '<value>': octet or prefix out of range`

Add addresses afterward with `update_instance` (or Instances → Configure →
Allowed IP addresses). When that call succeeds, the changed list is saved and
the call queues the upgrade with `reason` `botmon_lite_allowlist_updated` and
`target_core_version` set to the stored core version. A failed send saves
nothing. See [update_instance](#update_instance).

When `metadata.core_version` is missing, blank, or not a string, that update
returns **409**
`Botmon Lite allowlist was not applied because this instance has no core version. Upgrade the instance before changing the allowlist.`
and saves nothing. The check reads only `metadata.core_version`. Upgrade the
instance first. Observe Lite stays closed until the list is saved.

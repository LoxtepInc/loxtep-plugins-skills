<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Workflow code bucket and per-instance workspaces

Load this when a dedicated instance deploy or workspace call fails on its code
bucket (`dedicated_bucket_missing`, `target_instance_missing`,
`project_metadata_unavailable`), or you need how Studio, Pull and reindex pick
an instance's workspace copy.

### Workflow code bucket

Managed and self-hosted runtimes deploys create
`org-{org8}-{inst8}-{account}-code` in the account the runtimes stack runs in
(your account for self-hosted, the Loxtep account for managed). `org8` and
`inst8` are the first 8 hex characters of the organization id and instance id
with dashes removed. `account` is that stack's 12-digit account id. The bucket
uses SSE-S3, blocks public access, and requires TLS. The runtimes role can read
that bucket only: `s3:GetObject` on its objects, and `s3:ListBucket` and
`s3:GetBucketLocation` on the bucket. The deployment role identity policy allows
`arn:aws:s3:::org-*`. Code upload assumes `workflow_deploy_role_arn`, or
`cross_account_role_arn` when that field is empty.

Provisioning writes `connection_details.code_bucket` to that name when it
submits the runtimes stack. Callers do not send it. A stored value, including
one accepted on create because `connection_details` is passthrough, is replaced
by the computed name. Shared and multitenant instances skip the per-instance
runtimes deploy and do not get this field.

- **Create.** The HTTP create handler does not write the field. After the core
  stack finishes, `runtimes-deployment-requested` submits the runtimes stack and
  records the name immediately before that submit.
- **Upgrade.** Intended policy: Engineers edit non-upgrade instance fields with
  `instances:update` alone. Changing `upgrade_mode` needs `instances:admin` (or
  `system:admin`). Run, schedule, and cancel upgrade need `instances:admin`. The
  Admin role is granted both `instances:admin` and `instances:update`. Engineers
  with only `instances:update` get **403** on upgrade POST and schedule
  POST/DELETE, and on PUT when the body changes `upgrade_mode`. Set a schedule
  with `POST /organizations/instances/{instance_id}/upgrade/schedule`, not
  `metadata.upgrade_scheduled_at` (**400**). **Known issue:** Today that PUT
  also requires `organizations:write`, so Engineer-role users currently get
  **403** on any instance PUT. Admin is unaffected because `ADMIN_PERMISSIONS`
  also includes `organizations:write` (`20260621120000_rbac_consolidation.js`).
  `instances:admin` plus `instances:update` alone would still 403. Tracked in
  #4747. Do not treat that extra permission as policy.
  `POST /organizations/instances/{instance_id}/upgrade` only queues
  `instances-upgrade-requested`. For managed, and for self-hosted when a
  runtimes stack or the control plane is recorded, the upgrade bot records the
  name in `sync-runtimes-import-release` when that step runs with a database
  connection, and again when the follow-on runtimes deploy submits. A recorded
  runtimes stack, `control_plane_attached`, or a recorded
  `workflow_deploy_role_arn` emits `runtimes-deployment-requested`. The role is
  `workflow_deploy_role_arn`, or `cross_account_role_arn` when the workflow
  field is empty and a runtimes stack or the control plane is recorded. That
  event sets `metadata.force_redeploy` to `true`, so an already-deployed
  runtimes stack is updated. Without that flag the runtimes bot skips an
  existing stack and does not write `code_bucket`. A bus-only self-hosted
  upgrade (no runtimes stack, control plane not attached, no
  `workflow_deploy_role_arn`) skips the import release and does not emit that
  event. Bus install reads the instance `bus_lifecycle_role_arn` and throws
  `MissingTierRoleError`
  (`Missing bus_lifecycle_role_arn for bus lifecycle. Record the deployment role ARN from the cross-account template.`)
  when that field is empty. A self-hosted upgrade uses `bus_lifecycle_role_arn`
  when it is set, otherwise `cross_account_role_arn`, then looks up the
  organization registration. A registered `bus_lifecycle_role_arn` that equals
  that ARN wins. Surrounding whitespace on either ARN is ignored. An entry with
  no `bus_lifecycle_role_arn` matches when its account `arn` equals that ARN. A
  stored `bus_lifecycle_role_arn` that differs does not fall back to the account
  `arn`. No match throws `RegisteredBusRoleMismatchError`
  (`Instance bus_lifecycle_role_arn <arn> does not match a registered cross-account role. Registered bus_lifecycle_role_arn: <list or none>. Registered account role without bus_lifecycle_role_arn: <list or none>.`).
  `process-instances-upgrade-requested` throws that error as
  `upgradeAttemptError` and does not record the failed upgrade.
  `process-instances-upgrade-failed` records `upgrade_status` `failed`,
  `upgrade_error` as that message, and `upgrade_failed_at`. It emits
  `instance.upgrade.failed`. `metadata.core_version` stays unchanged. A
  self-hosted upgrade that needs a workflow role and has neither
  `workflow_deploy_role_arn` nor `cross_account_role_arn` fails the same way,
  and `metadata.core_version` stays unchanged. It needs that role when
  `metadata.runtimes_stack_name` is set, or when `control_plane_attached` is
  true on metadata or `connection_details.observe_api`. With no recorded
  runtimes stack, `process-instances-upgrade-requested` resolves the role after
  infrastructure and throws `upgradeAttemptError` before it writes success.
  `process-instances-upgrade-failed` sets `upgrade_status` to `failed`,
  `upgrade_error` to
  `Missing workflow_deploy_role_arn for runtimes deployment. Record the deployment role ARN from the cross-account template.`,
  and `upgrade_failed_at`. It emits `instance.upgrade.failed`.
  `upgrade_infra_completed_at` and `upgrade_infra_completed_version` may already
  be set, and the failed record keeps them. Record `workflow_deploy_role_arn`
  with `PUT /organizations/organizations/{org_id}/infrastructure`
  (`register_infrastructure`) and retry the upgrade. When the checkpoint is for
  that target, the retry skips CloudFormation and finalizes. A recorded runtimes
  stack with both roles empty fails during the import release, before the
  checkpoint, with
  `Missing workflow_deploy_role_arn for runtimes import release. Record the deployment role ARN from the cross-account template.`
  `process-instances-upgrade-requested` throws that as `upgradeAttemptError` and
  does not record the failed upgrade. `process-instances-upgrade-failed` records
  the same failed fields, emits `instance.upgrade.failed`, and leaves
  `core_version` unchanged. Record the role with the same PUT and retry. That
  retry runs the infrastructure step again.
- **`force_runtimes_redeploy: true`** (or a connector-network change) on
  `update_instance` sends the same forced runtimes event and records the name on
  submit.

If `connection_details` is not a JSON object, recording throws
`Cannot record code_bucket: instances.connection_details must be a JSON object`
and does not replace the stored details.

The project workspace for a managed or self-hosted instance is stored in this
bucket: entity JSON, project export, GitHub pull and push, workspace reindex,
deployment manifests, templates, transformations, workspace save, and workflow
graph read and save. Shared instances keep the workspace on the platform bucket.
Postgres stores a derived index of the workspace. A missing object is
`NoSuchKey`, `NotFound`, or a bare 404 (`$metadata.httpStatusCode` is 404 and
there is no `name`, `code`, or `Code`). A non-object error is not absence.
`NoSuchBucket`, `AccessDenied`, `AllAccessDisabled`, `InvalidBucketName`,
`PermanentRedirect`, and `SignatureDoesNotMatch` on `name`, `code`, or `Code`
are not absence. Any other read, parse, or bucket failure is not absence and
fails the request. The index does not fill in for an object that could not be
read.

A dedicated instance with no `code_bucket` fails these calls with HTTP 500
(`dedicated_bucket_missing`). `POST /workflows/projects` stores
`projects.instance_id` when the body names a live instance. Omitting it when the
organization has more than one live dedicated instance returns HTTP 409
(`ambiguous_instance`) and does not insert the project.

Studio has one instance selector. The selected instance is where you edit,
deploy and observe. Each instance holds its own copy of a project's workspace.
With no instance selected, deploy and Observe are refused. The banner is
`Select an instance to deploy and observe.` See **`loxtep-deployments`**, Studio
instance selector.

Studio workspace calls (entities GET, workspace PUT, single-entity
GET/PUT/DELETE, workflow graph GET/PUT) and reindex POST accept optional
`instance_id` (query; reindex also JSON body). Studio sends the selected
instance. Any live instance of the organization may be named; it opens that
instance's copy. Current selection does not return HTTP 409
`instance_id_mismatch` for a different live instance. The domain code stays
mapped if a bucket error carries it. Workspace handlers do not silently open
another instance bucket or the platform bucket. Reindex POST runs the same
selection before enqueue and does not open S3. An explicit id that is not a live
instance of the organization is HTTP 404 `target_instance_missing` and nothing
is enqueued. When `instance_id` is omitted, the selection is the one live
dedicated instance with a deployment row, then stored `projects.instance_id`,
then the oldest live dedicated instance (earliest `created_at`; a missing date
sorts last; ties use `instance_id`). That is workspace resolution, not deploy
targeting, and it does not return HTTP 409 `ambiguous_instance`. On success the
event includes the resolved dedicated `instance_id`, including when the caller
omitted it. A stored `projects.instance_id` that is no longer live is HTTP 404
`target_instance_missing` and nothing is enqueued. `POST /workflows/deployments`
does not use that selection: an omitted `instance_id` is one dedicated instance,
or one active instance when none are dedicated, and several targets return HTTP
409 `ambiguous_instance` before the workspace opens. See
**`loxtep-deployments`**
([references/dedicated-instance-code-bucket.md](../../loxtep-deployments/references/dedicated-instance-code-bucket.md))
for the messages and the `code_bucket` fix (upgrade or
`force_runtimes_redeploy`).

In Studio, a workspace open uses the selected instance's `code_bucket`. It does
not copy the project prefix from the platform bucket. When
`.loxtep/project.json` is missing on that bucket, readers fail closed with HTTP
409 `project_metadata_unavailable`, including when the platform bucket still has
the file. Materialize with pull from git / Studio on that instance. Pull and
restore must send that instance's `instance_id`. With no instance selected,
Studio Pull throws `Select an instance to deploy and observe.` and does not POST
(`postGithubPull` in `platform-frontend/src/helpers/api/projects.ts`). Restore
calls that same pull. Pull `PostInputSchema` requires `instance_id` (UUID). A
missing, blank, or non-UUID `instance_id` is HTTP 400 from validation. CLI/SDK
Pull require `instance_id` (fail closed; loxtep-sdk#125). MCP `restore_version`
requires `version_id` and `instance_id` (UUID of the target instance). It
forwards both to Pull (`commit_sha` + `instance_id`) and restores into that
instance's workspace bucket. A missing, blank, or non-UUID `instance_id` fails
validation. Export and unbound clone return that 409 when the opened dedicated
bucket lacks the file. Calls that omit `instance_id` on export, unbound clone,
GitHub push, CLI `loxtep push`, and SDK `projects.reindex` open the resolved
instance bucket and do not copy from the platform bucket.
`POST /workflows/projects/{project_id}/workflow-bundle` accepts an optional
`instance_id` query (since #5465) and saves into that instance's workspace with
the same organization, live-instance, and dedicated-bucket checks; a refused
selection writes nothing. Hosted MCP `save_workflow_bundle` accepts optional
`instance_id` (UUID). Precedence: explicit argument, then session `instance_id`,
then that same project resolve (deployment row, stored id, oldest). A non-live
target fails the call and writes nothing, including on `dry_run` (no fallback to
the platform bucket). tools/call maps `target_instance_missing` to HTTP 404
`tool_failed` with `error.details.error_class` `not_found`. If a bucket error
carried `ambiguous_instance` or `instance_id_mismatch`, the map is HTTP 400
`tool_failed` with `error.details.error_class` `validation` (from code, not a
live API call). Current selection does not raise `instance_id_mismatch` for a
different live instance. Wrapper `error.details.code` stays `tool_failed`; the
domain code is not copied. Hosted MCP `reindex_workspace` accepts optional
`instance_id` and, when omitted, uses that same resolve. It does not fail closed
with `ambiguous_instance`. Reindex POST runs that selection before enqueue, then
returns `{ project_id, enqueued, correlation_id }` with the resolved dedicated
`instance_id` on the event. An explicit non-live id is HTTP 404
`target_instance_missing` and nothing is enqueued. A stored
`projects.instance_id` that is no longer live is HTTP 404 `tool_failed` with
`error.details.error_class` `not_found`. `error.details.code` stays
`tool_failed`; the domain code is not copied. CLI `loxtep push` reindex and SDK
`projects.reindex` POST `{}` and use that same omit selection. They do not
receive HTTP 409 `ambiguous_instance` from the POST. These calls were not sent
(unverified). The indexer bot opens the bucket named by `instance_id` on the
event and does not copy from the platform bucket. A missing
`.loxtep/project.json` there is `RuntimeError` `Indexing failed` with the
reader's message. `POST /workflows/deployments` passes the resolved target id
into the same open and reads that bucket only, including when the body omitted
`instance_id` and the organization has one dedicated instance. Full messages are
in **`loxtep-workspace`** and **`loxtep-deployments`**.

A workflow deploy copies code into the bucket and leaves an object that is
already there in place. The platform read and the instance-bucket check both
treat the object as absent for `NoSuchKey`, `NotFound`, or a bare 404
(`$metadata.httpStatusCode` is 404 and there is no `name`, `code`, or `Code`). A
non-object error is not absence. `NoSuchBucket`, `AccessDenied`,
`AllAccessDisabled`, `InvalidBucketName`, `PermanentRedirect`, and
`SignatureDoesNotMatch` on `name`, `code`, or `Code` are not absence. Any other
read or bucket failure is not absence. That copy moves workflow `code_key`
objects into the instance bucket. It does not copy the project workspace from
the platform bucket. After `code_bucket` is set and the runtimes stack update
has finished, deploy each workflow again (**`loxtep-deployments`**).

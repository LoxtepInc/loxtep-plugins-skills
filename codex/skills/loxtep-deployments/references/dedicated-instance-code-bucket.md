<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Dedicated instance code bucket and workspace storage

Load this when a managed or self-hosted deploy fails on the code bucket, a workspace object is missing (`NoSuchKey`, 404, `project_metadata_unavailable`), or a bucket error appears (`AccessDenied`, `NoSuchBucket`).

## Dedicated instance code bucket

Managed and self-hosted deploys upload the workflow code bundle and each
`code_key` object to `connection_details.code_bucket`
(`org-{org8}-{inst8}-{account}-code`) and set `entity_config.code_bucket` on the
nodes they register. Shared instances keep workflow code and the project
workspace on the platform bucket. Provisioning writes `code_bucket`; callers do
not send it. See **`loxtep-instances`** ([references/workflow-code-bucket.md](../../loxtep-instances/references/workflow-code-bucket.md)).

The project workspace for a managed or self-hosted instance is the objects in
that same bucket: entity JSON, project export, GitHub pull and push, workspace
reindex, deployment manifests, templates, transformations, workspace save
(`PUT /workflows/projects/{project_id}/workspace`), and workflow graph read and
save. Postgres stores a derived index of those objects. A missing object is
`NoSuchKey`, `NotFound`, or a bare 404 (`$metadata.httpStatusCode` is 404 and
there is no `name`, `code`, or `Code`). A non-object error is not absence.
`NoSuchBucket`, `AccessDenied`, `AllAccessDisabled`, `InvalidBucketName`,
`PermanentRedirect`, and `SignatureDoesNotMatch` on `name`, `code`, or `Code`
are not absence. Any other read, parse, or bucket failure is not absence and
fails the request. The index does not fill in for an object that could not be
read.

Studio and deploy open the bucket with the instance's deployment role. A managed
instance with no deployment role uses the platform credentials, and the bucket
is still the instance code bucket. A self-hosted instance with no deployment
role fails the workspace open with HTTP 500. `error.message` is the sentence
below. `error.details` has the request id (`project_id` or `workflow_id`) and no
`code` or `name`:

```text
Self-hosted instance code upload requires a deployment role in connection_details. Refusing to upload workflow code with platform credentials. ObserveProxyRole is execute-api:Invoke only.
```

These failures return `success: false`. `error.message` is the sentence below.
For the bucket errors, `error.details.code` and `error.details.name` are set as
shown, plus `project_id` or `workflow_id`. The HTTP 400 sets
`error.details.organization_id` to the organization id.

`deploy_workflow` calls `POST /workflows/deployments` and sends `instance_id`.
The body's `instance_id` is the deploy target, and that instance selects the
bucket. Pass the instance you are deploying to. In Studio that target is the
selected instance. With no instance selected, deploy is refused.

An omitted `instance_id`, an empty string, or the nil UUID
`00000000-0000-0000-0000-000000000000` is allowed only when the organization has
exactly one unambiguous live target: one live dedicated instance, or (when none
are dedicated) one active instance. Soft prefer is forbidden: prior
`deployments.instance_id` pins and stored `projects.instance_id` are **not**
used to choose a deploy target when several instances exist.

When the organization has no active instance, the response is HTTP 400
(`no_active_instance` / `No active instance found for organization`). When more
than one dedicated (or more than one active with no dedicated) remains and
`instance_id` is omitted, the response is HTTP 409 `ambiguous_instance`. The
handler does not choose the earliest `created_at`, a prior deploy pin, or a
“preferred” instance.

Optional `expected_environment_key` on deploy fails closed with HTTP 409
`environment_key_mismatch` when the target instance’s `metadata.environment_key`
disagrees (aliases: staging→stage, production→prod).

A dedicated target uses only that instance's `connection_details.code_bucket`. A
shared target uses the platform bucket.

No `code_bucket` on the dedicated instance. The response is HTTP 500.

```text
Dedicated instance <id> (<type>) has no connection_details.code_bucket. Refusing to read or write the project workspace on the platform bucket.
```

`<id>` is the instance id. `<type>` is the instance type stored on the record,
in lower case, such as `managed` or `self-hosted`. `error.details.code` is
`dedicated_bucket_missing`. `error.details.name` is
`InstanceWorkspaceBucketError`.

Fix: upgrade the instance
(`POST /organizations/instances/{instance_id}/upgrade`) or `update_instance`
with `force_runtimes_redeploy: true`, wait until the runtimes stack update
finishes and `connection_details.code_bucket` is set, then retry. An
already-deployed runtimes stack is updated only when that runtimes request sets
`force_redeploy`.

An explicit `instance_id` that is not an active instance of this organization
returns HTTP 404 before the workspace opens. An active instance has `deleted_at`
null and status `active` (a blank status counts). Status `deleted`, `deleting`,
and `detached` are not deploy targets.

```text
Instance <id> is not an active instance for this organization. Refusing to fall back to another instance for deploy.
```

`<id>` is the instance id. `error.details.code` is `target_instance_missing`.
`error.details.name` is `InstanceWorkspaceBucketError`.

`POST /workflows/projects` stores `instance_id` when the body names a live
instance of this organization. Omitting it when two or more live dedicated
instances exist returns HTTP 409 `ambiguous_instance` and does not insert the
project. One dedicated instance, or none, stores no binding.

Studio workspace reads, saves, graph, and reindex accept optional `instance_id`.
Studio sends the selected instance on those calls. Any live instance of the
organization may be named; it opens that instance's copy of the workspace.
Workspace handlers do not silently open another instance bucket or the platform
bucket. Reindex POST runs the same selection before enqueue and does not open
S3. An explicit id that is not a live instance of the organization is HTTP 404
`target_instance_missing` and nothing is enqueued. When `instance_id` is
omitted, the selection is the one live dedicated instance with a deployment row,
then stored `projects.instance_id`, then the oldest live dedicated instance —
workspace resolution, not deploy targeting. On success the event includes the
resolved dedicated `instance_id`, including when the caller omitted it. Hosted
MCP `reindex_workspace` accepts optional `instance_id` and runs the same resolve
before emit. A stored `projects.instance_id` that is no longer live is HTTP 404
`tool_failed` with `error.details.error_class` `not_found`. `error.details.code`
stays `tool_failed`; the domain code is not copied.

In Studio, workspace storage is the selected instance's bucket. Open never
copies from the platform bucket onto a dedicated `code_bucket`. When
`.loxtep/project.json` is missing on the opened instance bucket, readers fail
closed with HTTP 409 `project_metadata_unavailable`, including when the platform
bucket still has a copy. Materialize with pull from git / Studio on that
instance. Pull and restore must send that instance's `instance_id`. Studio Pull
sends the selected instance and never omits `instance_id`. Pull
`PostInputSchema` requires `instance_id` (UUID). A missing, blank, or non-UUID
`instance_id` is HTTP 400 from validation. CLI/SDK Pull require `instance_id`
(fail closed; loxtep-sdk#125). MCP `restore_version` requires `version_id` and
`instance_id` (UUID of the target instance). It forwards both to Pull
(`commit_sha` + `instance_id`) and restores into that instance's workspace
bucket. A missing, blank, or non-UUID `instance_id` fails validation. The
entities GET message is `Project metadata is unavailable at <key>`.
`migratePlatformWorkspaceToDedicatedInstance` throws if called
(`Platform→dedicated migrate-on-open is deprecated (#5024).`).

`POST /workflows/deployments` passes the resolved target instance id into this
open, including when the body omitted `instance_id` and the organization has one
dedicated instance (or, with no dedicated instance, one active instance). That
open reads that instance bucket only. A missing `code_bucket` is still HTTP 500
`dedicated_bucket_missing`. Reindex POST runs the full selection before enqueue.
An explicit non-live id is HTTP 404 `target_instance_missing` and nothing is
enqueued. Success returns `{ project_id, enqueued, correlation_id }` and the
event includes the resolved dedicated `instance_id` even when the caller omitted
it. When the event includes `instance_id`, the indexer bot opens that instance
bucket only. A missing `.loxtep/project.json` there is `RuntimeError`
`Indexing failed`, with the reader's message on the error payload.

Export and unbound clone return 409 `project_metadata_unavailable` when the
opened dedicated bucket lacks `.loxtep/project.json`.

**Deploy** (`POST /workflows/deployments`,
`POST /workflows/projects/{id}/deploy`, `deploy_project` / `deploy_workflow`,
`loxtep deploy`) requires an explicit instance for the target environment when
more than one live target exists. Several live dedicated instances with no
`instance_id` on deploy return HTTP 409 before a deployment is requested:

```text
Organization has N dedicated instances and the deployment target is ambiguous. Pass instance_id for the instance you are deploying to. Refusing soft prefer.
```

`N` is the count of dedicated instances with `deleted_at` null and status
`active` (a blank status counts). `error.details.code` is `ambiguous_instance`.
`error.details.name` is `InstanceWorkspaceBucketError`. Status `deleted`,
`deleting`, and `detached` are left out of that count. When no dedicated
instance remains and more than one active instance remains, the message is
`Organization has N active instances and the deployment target is ambiguous. Pass instance_id for the instance you are deploying to. Refusing soft prefer.`

On HTTP 500 `Failed to initiate deployment` from `POST /workflows/deployments`,
read `error.details.deployment_id` and check it with `get_deployment` /
`GET /workflows/deployments/{deployment_id}`. The row is `failed` with
`deployment.errors` `Failed to emit deployment event: <message>`
(`error.details.error` is that `<message>`; the queue write is bounded at 15s).
Redeploy rather than waiting on it. If the row could not be marked failed, the
message is
`Failed to initiate deployment and could not mark tracking row failed` and
`error.details` is `{ deployment_id, emit_error }`. `webWrapper` maps `WebError`
context onto `error.details`.

`copyCodeKeysToInstanceBucket` leaves an object that is already in the instance
bucket in place. The source `GetObject` and the instance `HeadObject` both use
the same absence check: `NoSuchKey`, `NotFound`, or a bare 404
(`$metadata.httpStatusCode` is 404 and there is no `name`, `code`, or `Code`). A
non-object error is not absence. `NoSuchBucket`, `AccessDenied`,
`AllAccessDisabled`, `InvalidBucketName`, `PermanentRedirect`, and
`SignatureDoesNotMatch` on `name`, `code`, or `Code` are not absence. Any other
platform read fails the copy, including when the instance key is already there:

```text
Dedicated instance code object s3://<platform-bucket>/<key> could not be read (<message>). Refusing to leave the runtime on the platform bucket.
```

A platform object that is absent, and an instance object that is also absent:

```text
Dedicated instance code object s3://<platform-bucket>/<key> is not in the platform bucket, and it is not in the instance bucket <instance-bucket>. Refusing to leave the runtime on the platform bucket.
```

A check of the instance object that fails for a reason other than that absence:

```text
Could not check instance bucket object s3://<instance-bucket>/<key> (<message>). Refusing to copy the platform object over it.
```

The code-bundle copy above leaves an object already in the instance bucket in
place. It copies workflow `code_key` objects during deploy. A workspace open
does not copy a project prefix from the platform bucket.

If `code_bucket` is missing, the workflow deploy fails before upload:

```text
Cannot deploy to <type> instance <id>: connection_details.code_bucket is not set. The instance runtimes stack creates this bucket. Refusing to upload workflow code to the platform bucket.
```

`<type>` is `managed` or, for a self-hosted instance, `customer`. `<id>` is the
instance id. Use the same upgrade or `force_runtimes_redeploy` fix, then
`deploy_workflow` again. The next workflow deploy materializes from the selected
instance workspace, copies that bundle and `code_key` objects, and keeps any
object already in the instance bucket.

On a dedicated runtime, custom-code and MicroVM nodes without
`entity_config.code_bucket` throw:

```text
Dedicated instance runtime requires entity_config.code_bucket. Refusing platform bucket fallback (DATA_PRODUCTS_BUCKET_NAME, LOXTEP_S3_BUCKET, loxtep-code-storage).
```

Shared instances do not throw this. Deploy the workflow again after the instance
bucket is recorded so the node config gets `code_bucket`.

<!-- SCOPE_BLOCK -->

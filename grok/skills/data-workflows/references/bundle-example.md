<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Compose and save a workflow bundle — full example

Load this when you need a complete copy-paste `save_workflow_bundle` payload
(connection, quality evaluation node, data product) or the approval-node file
contract.

### Flow E — Compose and save a workflow JSON bundle (CRITICAL — preferred agent path)

Agents **must not** build new flows with sequential `patch_workflow_graph`
calls. The studio is **S3-first composable JSON**: write the full flow, validate
on save.

**Step 1 — Read types:**

```json
{
  "operation": "get_entity_schemas",
  "project_id": "<project_id>",
  "pattern": "ingestion"
}
```

**Step 2 — Write local files, then build `files` map:**

Create JSON on disk under `workflows/{workflow_id}/` (see layout above). Read
those files into the `files` argument — **do not** skip writing to disk.

**Step 3 — Validate then save** (`dry_run: true` first):

```json
{
  "operation": "save_workflow_bundle",
  "project_id": "<project_id>",
  "dry_run": true,
  "files": {
    "workflow.json": {
      "workflow_id": "<uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "name": "SDK Orders Ingestion",
      "template_id": "990e8400-e29b-41d4-a716-446655440000",
      "workflow_type": "ingestion",
      "domain_id": "<domain_id>",
      "status": "active",
      "configuration": {},
      "metadata": {},
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    },
    "connections/<connection_id>.json": {
      "connection_id": "<uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "workflow_id": "<workflow_uuid>",
      "connector_id": "<connector_uuid>",
      "key": "sdk-input",
      "name": "SDK Input",
      "type": "sdk",
      "status": "active",
      "configuration": { "sdk_type": "nodejs", "event_type": "orders" },
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    },
    "quality-rules/<quality_rule_id>.json": {
      "quality_rule_id": "<uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "workflow_id": "<workflow_uuid>",
      "data_product_id": "<data_product_uuid>",
      "name": "Evaluate orders quality",
      "rule_type": "completeness",
      "rules": {},
      "severity": "warning",
      "upstream_entity_id": "<connection_uuid>",
      "upstream_entity_type": "connections",
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    },
    "data-products/<data_product_id>.json": {
      "data_product_id": "<data_product_uuid>",
      "organization_id": "<org_id>",
      "project_id": "<project_id>",
      "workflow_id": "<workflow_uuid>",
      "upstream_entity_id": "<connection_uuid>",
      "upstream_entity_type": "connections",
      "domain_id": "<domain_id>",
      "name": "orders",
      "status": "draft",
      "owner": {},
      "governance": {
        "classification": "internal",
        "pii_fields": [],
        "compliance_requirements": [],
        "tags": []
      },
      "metadata": {},
      "created_at": "2026-01-15T00:00:00.000Z",
      "updated_at": "2026-01-15T00:00:00.000Z"
    }
  }
}
```

**Step 4 — Validate then save:** run with `dry_run: true`; fix
`validation_errors`, `relationship_errors`, or `topology_errors`; then
`dry_run: false` on a hosted project only. On a repo-led project
(`workspace_mode: "repo"`) the dry run is the last MCP step: commit → push →
sync, then deploy.

The example's one quality evaluation node covers the `orders` product's
effective rules. It reads the same connection output queue named by the product
and records live measurements; do not create one workflow node per inherited
catalog rule. Set `rules: {}` to use that product's effective rules; deploy
fills them into the running node and leaves the saved file unchanged. If you
deployed the workflow before this change, deploy it again to start recording
measurements.

**Rules:**

- Pre-assign all UUIDs; wire nodes with **`upstream_entity_id`** (not separate
  connect steps).
- `workflow_id` must be a fresh UUID or one this project already owns. Copying
  another project's `workflow.json` (and its `workflow_id`) is refused
  (`WORKFLOW_ID_OWNED_BY_OTHER_PROJECT`), including on `dry_run: true`. Generate
  a new `workflow_id` and new entity ids when copying.
- File keys use workflow-scoped paths: `connections/{id}.json`,
  `transformations/{id}.json`, etc.
- **`patch_workflow_graph`** is for **Studio UI incremental edits only**.
- **`apply_template`** remains valid for catalog starter templates (also writes
  a bundle internally).

An approval sits on an existing flow, after another node. The file needs `name`,
`approval_channel` (a label such as `inbox`), `timeout_hours` (1–168),
`workflow_id`, and `upstream_entity_id` pointing at the previous node. The next
node sets `upstream_entity_id` to the approval id, `upstream_entity_type` to
`approvals`, and `upstream_label` to `"approved"`. One approved edge is enough.
A rejected edge stays unset until someone adds it. An approval cannot be the
head of the flow. `remove_files` may list `approvals/{id}.json` or
`quality-rules/{quality_rule_id}.json`. New flows put that file in
`save_workflow_bundle`. `patch_workflow_graph` is only for a small edit on a
flow already open in Studio (`add_node` with `entity_type: "approvals"` and
`connect_nodes_labeled` with label `approved`).

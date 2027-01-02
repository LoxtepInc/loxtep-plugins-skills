<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Methodology, MCP call shape and flow detail

Load this for the CLI vs MCP methodology table, how a facade call is shaped,
Flow A/C detail and the original Flow J table. The repo-first checklist in
SKILL.md always applies first.

## Methodology (CRITICAL — two surfaces, one model)

| Surface              | Happy path                                                                                                  |
| -------------------- | ----------------------------------------------------------------------------------------------------------- |
| **CLI / code-first** | `loxtep ingest create` → `transform create` → `delivery create` → `lint` → `push` → `deploy`                |
| **MCP (primitives)** | `get_entity_schemas` → compose `files` → `save_workflow_bundle` (`dry_run: true` first) → `deploy_workflow` |

Outbound delivery happy path: `save_workflow_bundle` with
`workflow_type: "delivery"` and a **Target** connection
(`connections/{id}.json` + `connector_id`), then `deploy_workflow`. List
delivery workflows with `list_workflows`.

### Trigger vs Target

| Role        | Where                              | Bundle entity                               |
| ----------- | ---------------------------------- | ------------------------------------------- |
| **Trigger** | Connector at the **ingest head**   | `connections/{id}.json` with `connector_id` |
| **Target**  | Connector at the **delivery tail** | `connections/{id}.json` with `connector_id` |

`workflow_type` for outbound flows is **`delivery`** — never `consumption`.

## Project and local bundle files (CRITICAL — before building in Products)

**Every flow starts with a Loxtep project.** Workflows, connections, and data
products are **project-scoped** — you need `project_id` on all workflow MCP
calls.

| Step                  | Action                                                                                                                                                                   |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 0a                    | `list_projects` / `get_project` — reuse an existing project when appropriate                                                                                             |
| 0b                    | `create_project` when none exists — `{ "operation": "create_project", "name": "..." }`. Add `instance_id` when the organization has two or more live dedicated instances |
| 0c (optional)         | **Attach GitHub** — `update_project` with `github_*` fields (or `github_action` on `create_project`) so the Loxtep project links to the repo                             |
| 0d (code-first repos) | CLI bootstrap: `loxtep init` → `loxtep attach` — see **`loxtep-sdk`**                                                                                                    |

## Prerequisites

- MCP login (`loxtep-auth` if JWT errors). For **permissions / 403** questions,
  use the **`loxtep-mcp-session`** Agent-Scope Skill (`get_current_user` →
  `permissions`).
- **Project-scoped** calls require `project_id` in the same payload as
  `operation`.
- **Org-scoped** data products: use `data_product_id` as required by each
  operation.

## How MCP calls work

1. **Tool name** — one of `loxtep_session`, `loxtep_connect`,
   `loxtep_workspace`, `loxtep_build` (primary for this skill), or
   `loxtep_observe` for deployment status.
2. **`operation`** — flat tool id (e.g. `list_workflows`).
3. **Other fields** — API args at top level next to `operation`.

## Happy-path flows

### Flow A — Session before work (S0)

1. `loxtep_session` → `{ "operation": "get_current_user" }`
2. `loxtep_session` → `{ "operation": "get_current_organization" }`

### Flow C — Omnichannel data product (S2)

1. Ensure **project** exists (**Flow B**); ensure **connectors** exist per
   channel (see **`connect-external-system`**).
2. **Write** workflow bundle files locally under `workflows/{workflow_id}/`.
3. **`get_entity_schemas`** with `pattern: "ingestion"` (or enrichment/export as
   needed).
4. Compose / validate the **`files`** map from on-disk JSON. Deploy adds a
   quality evaluation node for each product that has effective rules and no
   declared `quality-rules` node. Include `quality-rules/{id}.json` only to
   choose that node, or when deploy warns it could not add one.
5. **`save_workflow_bundle`** (`dry_run: true` first, then persist).
6. `get_data_product` / `get_lexicon` to verify; `update_data_product` as
   needed.

### Flow J — Ingestion data product (workflow-first — mandatory)

When the user asks to **create**, **provision**, or **stand up** a source (or
consumer) data product — including demand-driven / output-first design — follow
this sequence. Do **not** call `create_data_product`.

| Step          | Action                                         | Skill / tool                                                                                                                                                                                   |
| ------------- | ---------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0             | Create or select project                       | **Flow B** — `create_project` / `list_projects`                                                                                                                                                |
| 0b (optional) | Attach GitHub + local layout                   | SKILL.md Repo-led projects — commit → push → sync; never a persisting save                                                                                                                     |
| 1             | Connect external system (if needed)            | `connect-external-system` → `connector_id` + samples                                                                                                                                           |
| 2             | Design desired output schema + provenance      | `data-product-modeling` (design only — no MCP create)                                                                                                                                          |
| 3             | Read entity types                              | `get_entity_schemas` (`pattern`: `ingestion` \| `enrichment` \| `delivery`)                                                                                                                    |
| 4             | Compose full `files` map **from on-disk JSON** | `workflow.json`, Trigger `connections/`, `transformations/`, `data-products/{id}.json`. Declare `quality-rules/{id}.json` only to choose the node, or when deploy warns                        |
| 5             | Validate + persist bundle                      | `save_workflow_bundle` (`dry_run: true` → fix → `dry_run: false`)                                                                                                                              |
| 6             | Deploy to instance                             | `deploy_workflow` or `deploy_project` (Flow H)                                                                                                                                                 |
| 7             | Verify runtime DP and quality                  | `get_data_product` — expect `workflow_id`, `deployment_bindings`, `managed_by: "design-time"`; after the first batch, `get_quality_score` must show a measured metric when rules are effective |

For **outbound** consumer/delivery products, use Flow D
(`workflow_type: "delivery"` + Target connection) instead of a separate
delivery-interface API.

Put the designed schema on the **`data-products/{id}.json`** node (governance,
metadata, or schema fields per `get_entity_schemas`). Use `update_data_product`
**after deploy** for medallion, lineage, or schema revisions — not for initial
provisioning.

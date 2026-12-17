---
name: mcp-integration
description:
  Configure and validate Loxtep hosted MCP access for agents — OAuth to
  mcp.loxtep.io, map the ten job facades to user goals, and verify tool
  reachability. Part of the Use step when enabling agent consumption of trusted
  data.
metadata:
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/mcp-integration/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Loxtep hosted MCP integration

## When to use

- User wants agents to **consume Loxtep data** via MCP
- Setting up or troubleshooting **hosted MCP** in Cursor, Claude, Codex, or
  other clients
- Mapping a user goal to the right **`loxtep_*` tool** and **`operation`**
- Verifying OAuth and RBAC after connect

## What it does

Connects the agent client to Loxtep's hosted MCP server, orients via session
tools, maps Connect → Products ↔ Meaning → Use goals to ten job facades plus the
MCP Apps review tool, and smoke-tests reachability.

## Hosted MCP only

Loxtep customer MCP is **hosted only** — connect with a URL and OAuth 2.1
(PKCE):

- **Prod:** `https://mcp.loxtep.io/ai/mcp/stream`
- **Dev:** `https://mcpdev.loxtep.io/ai/mcp/stream`

Do **not** suggest local stdio MCP servers or `npx @loxtep/customer-mcp-server`.

```json
{
  "mcpServers": {
    "loxtep": {
      "url": "https://mcp.loxtep.io/ai/mcp/stream"
    }
  }
}
```

## Connect → Products ↔ Meaning → Use

| Customer area               | Tool                    | Purpose                                                                                |
| --------------------------- | ----------------------- | -------------------------------------------------------------------------------------- |
| **Orientation**             | `loxtep_session`        | Who am I, which org, logout                                                            |
| **Connect**                 | `loxtep_connect`        | Connectors, OAuth, samples, starter templates                                          |
| **Products / Organization** | `loxtep_workspace`      | Projects, instances, snapshots, version history                                        |
| **Products**                | `loxtep_build`          | Workflows, triggers, data products, deploy writes                                      |
| **Products / Meaning**      | `loxtep_define`         | Shapes, schemas, quality rules, PII tagging                                            |
| **Meaning**                 | `loxtep_meaning`        | Vocabulary, ontology, semantic layer                                                   |
| **Inbox**                   | `loxtep_review`         | Lifecycle transitions, approvals, context mining                                       |
| **Meaning / Inbox**         | `loxtep_package_review` | MCP Apps review card for semantic packages                                             |
| **Use**                     | `loxtep_query`          | Catalog search, analytics SQL, COA graph serve (`translate_sparql`, `graph_traversal`) |
| **Observe**                 | `loxtep_observe`        | Quality scores, lineage, queues, deployment status                                     |
| **Meaning / Use**           | `loxtep_context`        | Process intel, procedures, agent workspace                                             |

Each call sets **`operation`** to the flat action name plus that action's
arguments. Example:

```json
{
  "operation": "create_connector",
  "connector_type": "shopify",
  "metadata": { "api_key": "…" }
}
```

**Scope:** `project`-scoped operations take `project_id`. `organization`-scoped
operations may accept optional `domain_id`. Orient first with `loxtep_session` →
`get_current_user`, then `get_platform_model`. Pin the session with
`bind_workspace` (both `project_id` and `instance_id`) or headers
`X-Loxtep-Project-Id` and `X-Loxtep-Instance-Id`. Omitted pins inherit that
bind. An explicit argument overrides it. A project header without an instance
header fails the call
(`Workspace bind requires both X-Loxtep-Project-Id and X-Loxtep-Instance-Id. Refusing to guess the missing pin.`).
A lone `X-Loxtep-Instance-Id` is the platform request instance: it must be a
UUID, it is checked against the organization, and it does not set `project_id`.
A blank header fails. A non-UUID lone instance header fails
(`X-Loxtep-Instance-Id must be a UUID.`). A header that disagrees with the
stored session, or another organization's project or instance, fails the call.
Any instance in the organization that is not deleted may be bound. Each instance
holds its own copy of the project workspace. A project in another organization
is HTTP 403 `project_forbidden`
(`Project is not in the authenticated organization`). An instance in another
organization is HTTP 403 `instance_forbidden`
(`Instance is not in the authenticated organization`). A missing project is HTTP
404 `project_not_found`. A missing instance is HTTP 404 `instance_not_found`.
Read MCP resource `loxtep://workspace_context?project_id=…&instance_id=…` for a
design-time inventory. Reading it does not set the bind. Hosted MCP does not
read `.loxtep/project.json` to choose a project or instance.

**Scope vocabulary:** MCP `scope: global` means catalog tools (e.g.
`list_connector_types`). ADR “global” means the org control plane. Runtime
boundary = **Instance**; `environment_key` is a stage/prod label — not an
Environment entity.

## Happy path

| Step | Action                              | Notes                                                                        |
| ---- | ----------------------------------- | ---------------------------------------------------------------------------- |
| 1    | Verify MCP connectivity             | Re-authenticate via client OAuth; see **`loxtep-auth`**                      |
| 2    | Map user goal to tool + `operation` | Use the table above; full operation lists in [AGENTS.md](../../../AGENTS.md) |
| 3    | Validate agent run                  | Smoke test: `loxtep_session` → `get_current_user`, then one domain call      |

Product and Meaning review gates auto-run inference and park on
`awaiting_approval`; resolve via `loxtep_review` (`list_pending`, `resolve`) —
same record as the Inbox, Slack, and email.

Orient first with **`loxtep-mcp-session`** — `get_current_user` returns RBAC
grants.

## Troubleshooting

1. **401 Unauthorized** — reconnect MCP server; complete OAuth in browser.
2. **403 permission denied** — not auth; check `get_current_user` →
   `permissions`.
3. **429 session limit** — close another org session in the Loxtep UI.
4. **Product bug, improvement, or other feedback** — submit it with
   **`report-product-issue`**.

## Skill attribution (required)

MCP tool calls need a resolvable skill name. Prefer `_metadata.skill_name`;
otherwise the server infers from the operation map or `X-Skill-Name`.
Unresolvable calls are denied (`MISSING_SKILL_ATTRIBUTION`). The skill name also
drives scope checks.

```json
{
  "operation": "get_current_user",
  "_metadata": { "skill_name": "mcp-integration" }
}
```

## Implementation notes

**PKO P5:** `procedure#enable-agent-mcp-access` — grant agents hosted MCP access
after delivery interfaces are registered.

**Ten MCP job facades (greenfield — no deprecated aliases):** `loxtep_session`,
`loxtep_connect`, `loxtep_workspace`, `loxtep_build`, `loxtep_define`,
`loxtep_meaning`, `loxtep_review`, `loxtep_query`, `loxtep_observe`,
`loxtep_context`. Old names such as `loxtep_connectors`, `loxtep_workflows`, or
`loxtep_data_products` are **not** registered on the hosted server.

Hosted MCP exposes **11 tools total**: those ten job facades plus
`loxtep_package_review`, an MCP Apps review card. The card is not an eleventh
SDK namespace.

### COA serve ops on `loxtep_query` (DynamoDB — never Neptune)

| `operation`        | Args (highlights)                                                        | Backend                                                            |
| ------------------ | ------------------------------------------------------------------------ | ------------------------------------------------------------------ |
| `translate_sparql` | `natural_language`, optional `execute`                                   | `POST /ai/graph-query-translate` (+ optional `POST /graph/sparql`) |
| `graph_traversal`  | `mode=lineage\|related\|sparql_neighbors`, `node_id` / `data_product_id` | lineage / related / SPARQL neighbors                               |

COA `list_metrics` / `describe_schema` are **not** separate tools — use
`search_semantic_layer`, `get_compounding_metric`, `get_table_schema`,
`get_schema`, `list_ontology_concepts`. Details:
`platform-backend/ai/lib/tools/docs/coa-mcp-serve-parity.md`.

**PKO phase → facade (P0–P7):**

| Phase | Primary facades                                                    |
| ----- | ------------------------------------------------------------------ |
| P0    | `loxtep_session`                                                   |
| P1    | `loxtep_connect`                                                   |
| P2    | `loxtep_build`, `loxtep_workspace` (instances)                     |
| P3    | `loxtep_build`, `loxtep_define`, `loxtep_meaning`, `loxtep_review` |
| P4    | `loxtep_build` (`promote_data_product`), `loxtep_review`           |
| P5    | `loxtep_build` (delivery interfaces)                               |
| P6–P7 | `loxtep_query`, `governance` APIs via MCP where exposed            |

## References

- Session bootstrap: **`loxtep-mcp-session`**, **`loxtep-auth`**
- Full tool surface: [AGENTS.md](../../../AGENTS.md)
- Journey: **`loxtep-journey-orchestrator`**

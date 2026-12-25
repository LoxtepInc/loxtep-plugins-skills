<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Canonical knowledge: types, create, retrieve, update

Load this when the user stores or reads organizational knowledge (strategy,
positioning, brand voice, org structure, process docs) with
`create_canonical_knowledge`, `get_canonical_knowledge`,
`list_canonical_knowledge` or `update_canonical_knowledge`.

## Canonical knowledge types

The semantic layer supports structured organizational knowledge artifacts that
agents can query for context:

| Type            | Description                                       | Example Use Case                          |
| --------------- | ------------------------------------------------- | ----------------------------------------- |
| `strategy`      | Business strategy, mission, vision, goals         | "What is our Q4 revenue target?"          |
| `positioning`   | Market positioning, competitive differentiation   | "How do we position against competitors?" |
| `brand_voice`   | Brand voice guidelines, tone, communication style | "Write in our brand voice"                |
| `org_structure` | Organizational hierarchy, team structure, roles   | "Who owns the sales domain?"              |
| `process_doc`   | Business processes, procedures, workflows         | "How do we handle customer onboarding?"   |

### Creating Canonical Knowledge

Required on every create: `type`, `title`, `body`, `owner`, `classification`,
and skill attribution `_metadata: { "skill_name": "loxtep-semantic-layer" }`. A
call missing `owner` is rejected and nothing is stored. `organization_id` comes
from the session when it is omitted.

`type` is `strategy`, `positioning`, `brand_voice`, `org_structure`, `policy`,
or `process_doc`. A `process_doc` create is stored and returned as `process_doc`
from `create_canonical_knowledge` and `get_canonical_knowledge`.

When `lifecycle_state` is omitted, the artifact is stored as `draft`. Set
`lifecycle_state` only when that state is the one you mean to record.
`change_propagation_policy` defaults to `queue_review` when omitted.

```json
{
  "operation": "create_canonical_knowledge",
  "type": "process_doc",
  "title": "Customer onboarding",
  "body": "How we onboard a customer, from first request through handoff.",
  "classification": "internal",
  "owner": "ops@example.com",
  "_metadata": { "skill_name": "loxtep-semantic-layer" }
}
```

### Retrieving Knowledge

Get by UUID (unchanged):

```json
{
  "operation": "get_canonical_knowledge",
  "id": "<knowledge-uuid>"
}
```

Get by wiki `content_ref` (Steward / dogfood):

```json
{
  "operation": "get_canonical_knowledge",
  "content_ref": "wiki:{data_product_id}:{source_page_id}"
}
```

List draft wiki pages for a data product (Steward / dogfood):

```json
{
  "operation": "list_canonical_knowledge",
  "lifecycle_state": "draft",
  "content_ref_prefix": "wiki:{data_product_id}:"
}
```

Do not pass both `id` and `content_ref` on get.

### Updating Knowledge

`update_canonical_knowledge` changes the artifact with that `id`. It does not
create a second artifact. Send `type` and `lifecycle_state` to correct those
fields on the same record. Read it back with `get_canonical_knowledge` and the
same `id`.

```json
{
  "operation": "update_canonical_knowledge",
  "id": "<knowledge-uuid>",
  "type": "process_doc",
  "lifecycle_state": "draft",
  "_metadata": { "skill_name": "loxtep-semantic-layer" }
}
```

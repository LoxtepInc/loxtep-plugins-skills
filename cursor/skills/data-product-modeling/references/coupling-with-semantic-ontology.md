<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Coupling: Data Product Modeling + Semantic Ontology Mapping

## How These Two Skills Work Together

The `data-product-modeling` skill handles the **physical manifestation** of data
(schemas, pipelines, storage, access). The `semantic-ontology-mapping` skill
handles the **meaning** of data (definitions, relationships, processes,
context).

Together, they form a complete data mesh practice:

```
SEMANTIC LAYER (meaning)              DATA PRODUCT LAYER (manifestation)
────────────────────────              ──────────────────────────────────

Business Ontology                     Data Product Catalog
├── Concepts                    ←→    ├── Schemas (fields = concept attributes)
├── Relationships               ←→    ├── Lineage (edges = relationships)
├── Constraints                 ←→    ├── Quality Rules (constraints = validations)
└── Definitions                 ←→    └── Business Glossary (definitions = metadata)

Process Context Maps                  Workflows
├── Process inputs              ←→    ├── Source data products (consumed by process)
├── Process outputs             ←→    ├── Consumer data products (produced by process)
├── Process decisions           ←→    ├── Validation rules (decision logic)
└── Process exceptions          ←→    └── Error handling (exception paths)

Semantic Crosswalk                    Data Product Lineage
├── System A concept            ←→    ├── Source DP from System A
├── System B concept            ←→    ├── Source DP from System B
├── Mapping rules               ←→    ├── Transformation logic
└── Conflict resolution         ←→    └── Entity resolution (consumer DP)

Taxonomy / Controlled Vocabulary      Governance & Classification
├── Term hierarchy              ←→    ├── Domain hierarchy
├── Preferred labels            ←→    ├── Canonical field names
├── Scope notes                 ←→    ├── Field descriptions
└── Governance rules            ←→    └── Access controls & compliance
```

---

## Workflow: From Business Concept to Data Product

### Phase 1: Semantic Discovery (semantic-ontology-mapping skill)

1. **Identify the business domain** — What area of the business are we modeling?
2. **Extract concepts** — What entities, events, and relationships exist?
3. **Define vocabulary** — What do terms mean? Where do conflicts exist?
4. **Map processes** — What business processes produce/consume these concepts?
5. **Build crosswalk** — How do concepts map across systems?

**Output:** Domain ontology, process-concept bindings, semantic crosswalk

### Phase 2: Data Product Design (data-product-modeling skill)

6. **Map concepts → source data products** — Each atomic concept from a system =
   1 source DP
7. **Map processes → workflows** — Each process that transforms data = 1
   workflow
8. **Map composed views → consumer data products** — Each cross-concept view = 1
   consumer DP
9. **Bind glossary → schemas** — Ontology definitions become field descriptions
10. **Bind crosswalk → lineage** — Semantic mappings become transformation logic

**Output:** Data product catalog, workflow definitions, lineage graph

### Phase 3: Governance Alignment (both skills)

11. **Ontology constraints → quality rules** — Business rules become validation
    logic
12. **Semantic authority → domain ownership** — System-of-record = domain owner
13. **Process context → SLA definitions** — Process timing requirements =
    freshness SLAs
14. **Taxonomy → classification** — Sensitivity levels from ontology =
    governance profiles

---

## Mapping Table: Semantic Concepts → Data Products

| Semantic Artifact               | Data Product Artifact               | Relationship                    |
| ------------------------------- | ----------------------------------- | ------------------------------- |
| Business Concept                | Schema field(s)                     | Concept attributes = DP fields  |
| Concept Definition              | `metadata.business_glossary` entry  | 1:1 mapping                     |
| Concept Relationship (is-a)     | Schema inheritance / shared fields  | Parent fields appear in child   |
| Concept Relationship (has-a)    | Nested object or array field        | Composition in schema           |
| Concept Relationship (produces) | Lineage edge (source → consumer)    | Workflow transformation         |
| Semantic Conflict               | Entity resolution consumer DP       | Merge + disambiguate            |
| Process Input                   | Source DP consumed by workflow      | Workflow reads from source      |
| Process Output                  | Consumer DP produced by workflow    | Workflow writes to consumer     |
| Process Decision                | Validation rule in workflow         | Business rule as code           |
| Crosswalk Mapping               | Field-level lineage transformation  | Source field → target field     |
| Taxonomy Term                   | `metadata.tags` + domain assignment | Classification hierarchy        |
| Controlled Vocabulary           | Schema enum values                  | Allowed values list             |
| Semantic Version                | Schema version                      | Definition change = schema bump |

---

## Example: End-to-End from Ontology to Data Product

### Business Context: "Order Management" Domain

**Step 1: Semantic Model (from semantic-ontology-mapping)**

```
Domain: Order Management
Concepts:
├── Order (lifecycle: placed → confirmed → fulfilled → completed → cancelled)
├── Line Item (part-of Order, references Product)
├── Customer (participates-in Order as "buyer")
├── Payment (produces-from Order confirmation)
├── Shipment (produces-from Order fulfillment)
└── Return (transforms Order.status back to "returned")

Semantic Conflicts:
├── "Customer" in Shopify ≠ "Customer" in CRM (different lifecycle definitions)
└── "Revenue" in Sales ≠ "Revenue" in Finance (recognition timing differs)

Process: Order-to-Cash
├── Capture Order (input: Cart → output: Order)
├── Validate Payment (input: Order, Payment Method → output: Payment)
├── Fulfill Order (input: Order, Inventory → output: Shipment)
├── Invoice (input: Order, Payment → output: Invoice)
└── Recognize Revenue (input: Invoice → output: Revenue Record)
```

**Step 2: Data Product Design (from data-product-modeling)**

```
Source Data Products (1 per external system × entity):
├── "Shopify Orders" (source, bronze) — Order + Line Items from Shopify
├── "Shopify Customers" (source, bronze) — Customer records from Shopify
├── "Stripe Payments" (source, bronze) — Payment events from Stripe
├── "Warehouse Shipments" (source, bronze) — Shipment events from WMS
└── "NetSuite Invoices" (source, bronze) — Invoice records from ERP

Consumer Data Products (1 per composed view):
├── "Unified Customer" (consumer, gold) — Entity resolution across systems
├── "Order Lifecycle" (consumer, silver) — Order + Payment + Shipment joined
├── "Revenue Dashboard" (consumer, gold) — Aggregated revenue metrics
└── "Fulfillment SLA Report" (consumer, silver) — Time-to-ship analytics

Lineage:
├── Shopify Orders + Stripe Payments → Order Lifecycle (join on order_id)
├── Shopify Customers + HubSpot Contacts → Unified Customer (entity resolution)
├── Order Lifecycle + NetSuite Invoices → Revenue Dashboard (aggregate)
└── Shopify Orders + Warehouse Shipments → Fulfillment SLA Report (time delta)
```

**Step 3: Glossary Binding**

Term names go in `field_glossary_terms`. `field_glossary_map` maps a Shape
field's full path to one concept URI, the same form concept bindings write
(`https://schema.org/identifier`, `https://schema.org/email`). The key is not
the last segment. A nested leaf is `patch_context.account_key`. An array item is
`items[].sku`. A declared nested object (a JSON Schema property with child
properties) is its own key: `context`, `context.source_position`,
`items[].details`, alongside `context.source_position.path` and
`items[].details.code`. Parent and child can both be bound. A leading `$.` is
removed, so `$.customer.email` is stored as `customer.email`. Lists in
`field_glossary_map` are refused.

Bind that full path. Resolution checks the exact path first, including a
declared container. A container is addressable only by that exact path. A bare
name (no `.`) is accepted only when exactly one leaf has that name, and the
stored key is still the full path. `source_position` alone is not found.
`account_key` with both `patch_context.account_key` and `billing.account_key`
throws:

`applyFieldConceptBinding: field "account_key" is ambiguous in the data product schema; it could be: patch_context.account_key, billing.account_key. Bind the full path.`

A dotted path is accepted only when it is that exact path. `items.details` is
not found when the schema path is `items[].details`. `context.literal` is not
found when the property name is `literal.key`. `patch_context.account_key`
against a field named only `account_key` fails as not found. `Available fields`
lists declared container paths and leaf paths. Concept match suggestions still
list leaves only. A bind rewrites only the key being bound. Other keys,
including a stale key for a field that left the Shape, stay until
`POST /semantic-layer/migrations/field-concept-bindings-backfill` with
`"mode": "rekey_glossary_maps"`. That call dry-runs unless `"dry_run": false`. A
non-dry-run writes nothing when any scanned key is unresolved
(`no_matching_field`, `ambiguous`, or `conflict`) and returns HTTP 500 with
`rekeyGlossaryFieldMaps: refusing to write flattened field_glossary_map keys`.
Permission is `catalog:write`. The default mode, `replay_proposals`, re-applies
accepted proposals and does not re-key the map.

```json
{
  "Shopify Orders": {
    "metadata": {
      "business_glossary": {
        "order": "A confirmed purchase transaction (semantic: Order concept)",
        "line_item": "A single product entry within an order (semantic: part-of Order)"
      },
      "field_glossary_terms": {
        "order_id": ["order"],
        "line_items": ["line_item", "product"],
        "customer_email": ["customer"],
        "total_price": ["order", "revenue"]
      },
      "field_glossary_map": {
        "order_id": "https://schema.org/identifier",
        "customer_email": "https://schema.org/email",
        "patch_context.account_key": "https://schema.org/identifier",
        "items[].sku": "https://schema.org/sku"
      }
    }
  }
}
```

`patch_context.account_key` and `items[].sku` are the paths the binding tests
store. The summarized-shape test also stores `context`,
`context.source_position`, `context.source_position.path`, `items[].details`,
and `items[].details.code` together. `https://schema.org/sku` is the concept-URI
value shape; that exact URI is not the fixture in the array-path test.

---

## When to Use Which Skill

| Situation                                            | Primary Skill             | Supporting Skill           |
| ---------------------------------------------------- | ------------------------- | -------------------------- |
| "What does this term mean across our systems?"       | semantic-ontology-mapping | —                          |
| "Create a new data product for Shopify orders"       | data-product-modeling     | semantic (for naming)      |
| "Map our business processes to data flows"           | semantic-ontology-mapping | data-product (for binding) |
| "Design a Customer 360 consumer data product"        | data-product-modeling     | semantic (for resolution)  |
| "Resolve naming conflicts between CRM and ERP"       | semantic-ontology-mapping | data-product (for lineage) |
| "What's the impact of changing this schema field?"   | data-product-modeling     | semantic (for context)     |
| "Build a knowledge graph for our domain"             | semantic-ontology-mapping | data-product (for nodes)   |
| "Promote this data product from Bronze to Silver"    | data-product-modeling     | semantic (for glossary)    |
| "Document the semantic dependencies of our pipeline" | Both equally              | Both equally               |

---

## Integration Points in Loxtep Platform

### Knowledge Graph Sync

When `storage.graph.enabled = true` on a data product, events are synced to the
knowledge graph. The semantic-ontology-mapping skill defines the **schema** of
the graph (node types, edge types, properties). The data-product-modeling skill
defines the **population** (which data products feed which graph nodes).

```
Semantic Skill defines:          Data Product Skill populates:
─────────────────────────        ────────────────────────────
Node: Customer                   Source: "Shopify Customers" → Customer nodes
  - name (string)                  field: customer_name → name
  - email (string)                 field: email → email
  - segment (enum)                 field: computed_segment → segment

Edge: PURCHASED                  Source: "Shopify Orders" → PURCHASED edges
  - order_id (string)              field: order_id → order_id
  - amount (decimal)               field: total_price → amount
  - from: Customer                 field: customer_id → from
  - to: Product                    field: product_id → to
```

### Entity Projections

Entity projections bridge the semantic layer and the data product layer:

- **Semantic skill** defines the entity (e.g., "Customer" with canonical fields)
- **Data product skill** defines which DPs contribute fields to that entity
- **Projection specs** map DP fields → entity fields with transformation rules
- Multiple data products can contribute to the same entity (federated entity)

### Process Maps → Workflow Design

Process maps from the semantic skill directly inform workflow architecture:

- Each **L2 process** (discrete business process) maps to a **workflow**
- Each **L3 activity** (step within process) maps to a **workflow node**
  (transform/validation)
- Process **inputs** map to **source data products** consumed by the workflow
- Process **outputs** map to **data products** produced by the workflow
- Process **decisions** map to **validation rules** in the workflow

---

## Quality Assurance: Cross-Skill Validation

Before declaring a data product "complete," validate alignment between skills:

```
□ Every schema field has a corresponding glossary term (semantic → DP)
□ Every glossary term used in a DP exists in the domain ontology (DP → semantic)
□ Lineage edges match semantic relationship types (DP lineage ↔ ontology relationships)
□ Domain assignment matches semantic domain boundary (DP domain = ontology scope)
□ Naming follows controlled vocabulary from taxonomy (DP names ∈ semantic vocabulary)
□ Quality rules implement semantic constraints (DP validations = ontology axioms)
□ Process-concept bindings match workflow-DP bindings (semantic process = DP workflow)
□ Entity projections cover all semantic entity attributes (no gaps in graph population)
□ Crosswalk mappings are implemented as lineage transformations (semantic map = DP transform)
□ Governance classification aligns with semantic sensitivity analysis (DP governance = ontology constraints)
```

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Process decomposition levels and data-product coupling

Load this when you map business processes to Loxtep domains, workflows and nodes, or map semantic artifacts onto data-product artifacts.

## Process Decomposition Levels

| Level | Scope            | Maps To                   |
| ----- | ---------------- | ------------------------- |
| L0    | Value chain      | Organization strategy     |
| L1    | Process area     | Domain in Loxtep          |
| L2    | Discrete process | Workflow in Loxtep        |
| L3    | Activity         | Workflow node (transform) |
| L4    | Task             | Individual operation      |

## Coupling with data-product-modeling

| Semantic Artifact       | Data Product Artifact              |
| ----------------------- | ---------------------------------- |
| Concept                 | Schema fields                      |
| Concept definition      | `metadata.business_glossary` entry |
| Relationship (produces) | Lineage edge (source → consumer)   |
| Process input           | Source DP consumed by workflow     |
| Process output          | Consumer DP produced by workflow   |
| Crosswalk mapping       | Field-level lineage transformation |
| Taxonomy term           | `metadata.tags` + domain           |
| Controlled vocabulary   | Schema enum values                 |

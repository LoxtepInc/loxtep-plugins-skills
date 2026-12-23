<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Organization-wide ontology inference and review

Load this when the user explicitly asks for an organization inference run (`start_ontology_inference`, `get_ontology_inference_run`, `list_inferred_ontology`, `review_inferred_ontology`, `cancel_ontology_inference_run`).

## Organization inference and review

Organization-wide ontology inference and product semantic inference are
distinct. Use `loxtep_meaning` with `_metadata.skill_name: loxtep-ontology`:

1. `start_ontology_inference` with optional `data_product_ids` (1–50); omit for
   eligible connected products across the organization. Record `run_id`. This is
   optional evidence gathering; authored shared meaning needs no product.
2. `get_ontology_inference_run` with that exact `run_id`. Inspect status,
   completed counts, and each failed/skipped source. Submission is not
   completion. Policy may auto-accept eligible mappings.
3. `list_inferred_ontology` with `needs_review: true`, optionally scoped to one
   product. Inspect `invalid` rows as well as `items`.
4. Show the person what needs review and the review link. Accepting or editing
   an inferred mapping (`review_inferred_ontology`) is a person gesture; an
   agent call to accept returns `needs_person_review`. Read the review state
   after the person acts.
5. `cancel_ontology_inference_run` stops a run when requested. Finished items
   remain; inspect the returned state rather than promising rollback.

Do not substitute product `request_semantic_inference` for an organization run.
Graph-inferred mappings use `review_inferred_ontology`; SQL induction proposals
use `accept_semantic_proposal`, which a person runs in Loxtep. Discover
available schemas when working against an older deployed version. No mapping
acceptance proves product readiness.

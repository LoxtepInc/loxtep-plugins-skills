<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Definition workflow: every response, refusal and recovery

Load this when a definition call is refused or returns a field you do not
recognize: `malformed_schema`, `schema_document_disagreement`,
`unrecognized_constraint`, `insufficient_constraint`, `primary_key_changed`,
`corrected_shape_required`, `shape_requirement_mismatch`, `stale_proposal`,
`stale_base`, `apply_failed`, `storage_key_conflict`, `glossary_bindings_not_effective`,
`ambiguous_workspace_bind`, `unknown_fields`, or `field_control_change` /
`field_bindings` / `shape_document_repair` detail.

## Workflow

1. `list_data_products` — read `processing_role` or `kind`. Medallion `bronze` /
   Raw is not the processing role.
2. `start_definition_procedure_run` for the product you will define.
3. `get_definition_evidence` — note `evidence_id`, `revision`, sample `state`,
   provenance, sampling window, coverage limitations, and `concept_matches`
   (shape-match `fields` plus `fold_in`). Those are suggestions, not bindings.
4. `submit_shape_proposal` with `base_definition_revision` from the evidence
   revision. Include evidence refs, rationale, uncertainty, conflicts, and
   unresolved decisions. Declare Shape waist fields on `proposed_definition`:
   `grain` (what one row represents), `temporal_mode` (`current_state` | `event`
   | `scd2` | `as_of_snapshot`; SCD2 also needs `valid_from_field` /
   `valid_to_field`), and `reference_cardinality` on every `references_shape`
   field (`one` | `zero_or_one` | `one_or_more` | `zero_or_more`). These are
   suggestions at In Progress and required for Ready when the org policy blocks
   those gates. Submit one schema document on `proposed_definition` as
   `definition` or `targetSchema`. Submitted `is_pii` is stored as `pii_tagged`.
5. An authorized principal calls `approve_definition_proposal` for that exact
   revision. For a shape proposal, that response (and
   `POST /semantic-layer/product-definition` with `"action": "approve"`)
   includes `field_control_change` (`{ before, after }`, each with `pii_fields`,
   `masked_fields`, and `redacted_fields`) comparing the lists stored on the
   product to the lists the next Shape would write, without writing the product.
   A missing product schema gives empty `before` lists. If a stored control list
   (`schema.pii_fields`, `schema.field_controls`,
   `schema.field_controls.masked_fields`, or
   `schema.field_controls.redacted_fields`) is present and malformed (not an
   object / not an array of non-empty field names), approval fails with
   `malformed_schema` (HTTP 409 on REST) and stays pending. Semantic-binding
   proposals do not return `field_control_change`. When both `definition` and
   `targetSchema` are present and disagree, approve and apply refuse before the
   approval row changes with `schema_document_disagreement`
   (`definition and targetSchema disagree. Submit one schema document.`, HTTP
   409 on REST). When both `is_pii` and `pii_tagged` are present on a field and
   disagree, refuse before approval with HTTP 400
   `is_pii and pii_tagged disagree on field <name>`. Misspelled JSON Schema
   keyword checks walk whichever document will be stored (`definition` or
   `targetSchema`), so a misspelled keyword on `targetSchema` is refused before
   approval with `unrecognized_constraint`. PII vs product sensitivity
   (`classification` / `sensitivity_tier`): see
   [Field handling across Shape versions](../../../../docs/concepts/shape-application-catalog-snapshot.md#field-handling-across-shape-versions).
   Checked against source and unit tests, not a live API. Revising cancels the
   approval. `revise_shape_proposal` stores the new revision against the Shape
   version applied now. Pass `base_definition_revision` and evidence refs from
   the latest `get_definition_evidence` revision. When the submitted base, the
   evidence revision, and the applied version disagree, revise is refused before
   a review task is opened and the message names each revision. Start a fresh
   proposal with `submit_shape_proposal` and `base_definition_revision` set to
   the applied revision. Leave the earlier proposal as it is. Revise does not
   apply the proposal.
6. `apply_definition_proposal`. The response includes `catalog_snapshot`.
   `schema.key` there is the storage key. The version this product pins is
   published with `status` `active` on `domain_schema_versions`. Other versions
   and other products keep their status and pins. A version label that cannot be
   published throws, and the pin is not written. Retrying an applied revision
   restores the accepted schema document and PII flags in place on the same
   `schema_version_id` when the primary key is unchanged (`schema.key` and
   retained events stay), then syncs the catalog snapshot. It does not create
   another shape. If restoring would change the primary key, replay is refused
   with `primary_key_changed`
   (`Restore is refused because it would change the primary key. schema.key stays unchanged.`,
   HTTP 409 on REST) and `schema.key` stays unchanged. That write does not read
   definition status and does not return `corrected_shape_required`. Status
   offers the restore only when the checks in step 9 pass. A shape apply does
   not include `field_bindings`. It does not return `field_control_change`.
   Apply writes the `after` lists onto `schema.pii_fields`,
   `schema.sensitive_fields`, `schema.field_controls`, and
   `governance.pii_fields`.
7. `submit_semantic_bindings_proposal` separately. Shape approval does not
   accept ontology mappings. Semantic bindings do not write `schema.key`. The
   call stores `base_definition_revision` as the applied revision (pinned schema
   version, or `none`). An omitted base counts as that revision. If the supplied
   base, or an `evidence:<data_product_id>:<revision>` citation, differs, it
   throws `stale_base` before any proposal row or Inbox approval request is
   written. The message is
   `Semantic bindings refused: <submitted base X; evidence revision Y> does not match applied version Z. Start a fresh proposal with submit_semantic_bindings_proposal and base_definition_revision Z.`
   Only the parts that differ are named. `revise_semantic_bindings_proposal`
   uses the same check as shape revise. The label is `submitted base` when a
   base is sent, and `proposal base` for the stored base when it is omitted. It
   refuses with `stale_base` before writing, and the new revision stores the
   applied revision. An expired semantic proposal (approval request `expired`,
   disposition still `pending`) whose stored base is older stores the applied
   revision when the submitted base and the evidence match it. Shape revise is
   unchanged (`Shape revision refused:` and `submit_shape_proposal`). MCP
   returns `success: false`, `error` set to the sentence, and `message`
   `stale_base`. Submit and revise call the service in process.
   `POST /ai/mcp/tools/call` classifies the sentence as `execution` and returns
   HTTP 500 `tool_failed`. Map each field with its full Shape path. Leaves are
   `patch_context.account_key` and `items[].sku`. A declared nested object (a
   JSON Schema property with child properties) is its own path: `context`,
   `context.source_position`, `items[].details`, stored separately from
   `context.source_position.path` and `items[].details.code`. Several leaf
   matches throw and name each full path. Once a shape is applied,
   `submit_semantic_bindings_proposal`, `revise_semantic_bindings_proposal`, and
   `approve_definition_proposal` (REST `POST /semantic-layer/product-definition`
   with `"action": "approve"`) validate mapped fields against the current
   applied shape with the same path lookup as apply. An exact path wins,
   including a declared container. A container is addressable only by that exact
   path. A bare name (no `.`) matches only when one leaf has that name.
   `source_position` alone is not found. A dotted path is accepted only when it
   is that exact path. `items.details` is not found when the schema path is
   `items[].details`. `context.literal` is not found when the property name is
   `literal.key`. Missing fields or ambiguous bare names are refused with
   `unknown_fields` (HTTP 409 on the approve POST). The message names every
   missing field
   (`These fields are not in the applied shape: …. Remove them, or add them with submit_shape_proposal and have that applied first.`),
   every ambiguous bare name
   (`"<name>" matches <candidates>. Use the full path.`), and lists the
   available fields (`Available fields: …`), including declared container paths
   and leaves. Concept match suggestions still list leaves only. Approve runs
   that same check and refuses without recording approval, leaving the approval
   request `pending` so it can still be sent back or revised. A refused revision
   leaves the current revision open for review (disposition and the approval
   request stay `pending`). With no applied shape, the field check still accepts
   the submission.
8. Approve that revision, then apply it. The apply result includes
   `field_bindings` next to `catalog_snapshot`. Each row has `accepted_path`
   (the path you sent, with a `$.` root removed) and `materialized_path` (the
   full path stored on `metadata.field_glossary_map`). They are equal when you
   sent the full path. A unique bare name keeps that name as `accepted_path` and
   stores the full path as `materialized_path`. An apply with no extractable
   field mapping still returns `field_bindings: []`. Re-applying an
   already-applied, accepted `product_semantic_bindings` revision does not
   return the stored receipt as the glossary. When `base_definition_revision` is
   `any` or the current shape revision, it rewrites
   `metadata.field_glossary_map` from that proposal's `field_mappings` and
   returns fresh `field_bindings` with `idempotent_replay: true`.
   Classifications, field controls, identity, and `binding_inheritance` stay.
   The stored apply receipt is left as history. A base that is neither throws
   `stale_proposal` and writes nothing. Rematerialize with no usable
   `field_bindings` throws `apply_failed`. Shape replay restores the accepted
   schema document and PII flags in place on the same `schema_version_id` when
   the primary key is unchanged, then syncs the catalog snapshot. It does not
   add `field_bindings`. That write does not read definition status and does not
   return `corrected_shape_required`. If restoring would change the primary key,
   replay is refused with `primary_key_changed` (HTTP 409 on REST) and
   `schema.key` stays unchanged. POST `/semantic-layer/product-definition` with
   `"action": "apply"` returns the same apply object in `data`. Approve and get
   do not add `field_bindings`.
9. `get_definition_status`. Read `stores`, `blockers`, `readiness_checks`, and
   `effective_glossary`. On `effective_shape.fields`, `required` and `nullable`
   are set only for names in `definition.properties`. `required` is true when
   that name is also in `definition.required` (the key must be present).
   `nullable` is whether the property value may be null. They are independent. A
   field already in `fields` but missing from `properties` keeps the stored
   flags. An empty property schema or a description-only schema omits `nullable`
   and is listed in `insufficient_constraints` with blocker
   `insufficient_constraint`. `identifier_present` means the applied shape
   marked `is_primary_key`. `storage_key_present` means Iceberg can use the
   catalog snapshot. Status also returns `shape_document_repair`: `null` or
   `{ code: 'applied_shape_document_restore' | 'primary_key_changed', schema_version_id, semantic_proposal_id, tool: 'apply_definition_proposal' | null, effect }`.
   The same object is on
   `GET /semantic-layer/product-definition?data_product_id=`. Status walks
   accepted `product_shape` proposals newest `created_at` first, then
   `semantic_proposal_id` ascending, among the proposals already loaded (default
   100). A candidate whose document and privacy flags already match the stored
   version is skipped. `applied_shape_document_restore` is offered only when the
   candidate is applied on the same schema version, keeps the primary key,
   supplies the missing required fields, and still privacy-tags every protected
   name. Protected names are applied-shape fields with `is_pii`, `pii_tagged`,
   or a non-empty `pii_classification`; names in the catalog
   `field_controls.redacted_fields`; and fields tagged the same way on a later
   accepted shape for that version (a greater `created_at`). A candidate with no
   `created_at` gets none of those later names. The candidate must privacy-tag
   the protected names. The check does not compare the candidate's own
   `redacted_fields` list. When the applied shape has requirement mismatches, a
   missing or empty `properties` object does not supply the required fields, and
   a document that still mismatches, or throws while that check runs, does not
   either. Only
   `ShapeRequirementMismatchError` means the document does not repair the
   fields. Any other error propagates; `documentRepairsRequiredFields` rethrows
   it. Status does not collect those mismatches for format `avro` or
   `protobuf`, so an empty `properties` object does not by itself block a
   restore there. A document that drops a protected name is not a restore. The
   first candidate that would change the primary key stops the walk: `code` is
a document that still mismatches does not either.
   `primary_key_changed`, `tool` is `null`, blocker `corrected_shape_required`
   is not set, and `effect` is
   `Restore is refused because it would change the primary key. schema.key stays unchanged.`
   If the walk ends with no offer after at least one candidate failed the
   required-field or privacy check, `shape_document_repair` is `null`, that
   proposal id is not named, and `blockers` includes `corrected_shape_required`
   with message
   `A new corrected Shape is required. An accepted document can be restored only when it supplies the missing required fields and keeps the approved privacy tags and redactions.`
   That refusal does not add `apply_definition_proposal` to
   `permitted_next_actions`. Pending proposals, or a storage blocker, can still
   add that action on their own. Blocker `shape_requirement_mismatch` is added
   only when the applied shape has requirement mismatches, so a privacy-only
   failure can be `corrected_shape_required` without
   `shape_requirement_mismatch`. When `code` is
   `applied_shape_document_restore`, `tool` is `apply_definition_proposal`,
   `blockers` includes
   `{ code: 'applied_shape_document_restore', message: shape_document_repair.effect }`,
   and `permitted_next_actions` includes `apply_definition_proposal`. Calling
   apply on a proposal status did not offer still follows step 6 and does not
   return `corrected_shape_required`. Status also returns
   `unrecognized_constraints` (`path`, `keyword`, `spec_keyword`) when the
   applied shape uses a snake_case JSON Schema keyword such as
   `additional_properties`. That is blocker `unrecognized_constraint`. Fix the
   spelling on that version with
   `PUT /semantic-layer/schemas/{schema_id}/versions/{schema_version_id}`: send
   only `definition`, correct every misspelling at once, and change nothing
   else. The version id stays. Status also returns `insufficient_constraints`
   (`field`, `path`) when an applied property has no type, `anyOf`, `oneOf`,
   `const`, or `enum`. That is blocker `insufficient_constraint`. When
   `blockers` include `storage_key_conflict`, a shape is applied:
   `apply_definition_proposal` or `apply_schema` with matching keys. When no
   shape is applied, `PUT /dataproducts/{id}` with a matching `schema.key` is
   the only fix; MCP `update_data_product` does not. `catalog_refresh` rewrites
   a stale snapshot from an already-applied shape; it does not repair
   `DeclaredKeyConflictError`. Do not submit another shape for a missing
   `schema.key`. `effective_glossary` (`EffectiveGlossaryDisclosure`) has
   `schema_version_id`, `semantic_proposal_id` (null when there is no current
   decision), `effective_paths`, `accepted_paths`, `superseded_paths`,
   `path_exceptions`, and `count_discrepancy`. Status fails with code
   `glossary_bindings_not_effective` when a materialized or accepted path from
   the current same-revision decision is missing from
   `metadata.field_glossary_map`. The message names the schema version, missing
   paths, paths still in the map, and the proposal to re-apply. MCP returns
   `success: false`, `error` set to that message, and `message` set to the code.
   `GET /dataproducts/dataproducts/{data_product_id}` and
   `GET /semantic-layer/product-definition?data_product_id=` return HTTP 409
   with `error.details.code` `glossary_bindings_not_effective`. When those paths
   remain in the map and stored `glossary_term_count` disagrees with the
   distinct path count, status and catalog GET succeed.
   `effective_glossary.count_discrepancy` names both numbers with
   `verified: false`. Status adds blocker `glossary_term_count_mismatch`. The
   stored count is not rewritten. POST has no status action. Recovery for a
   missing path: re-apply that named semantic proposal (step 8). Resume with
   `list_runs` and the stored procedure context instead of repeating completed
   steps.

`list_definition_proposals` and `submit_semantic_bindings_proposal` take
optional `project_id` and `instance_id`. Omitting both keeps organization scope.
Sending one without the other fails with `ambiguous_workspace_bind`
(`Workspace bind requires both project_id and instance_id. Refusing to guess the missing pin.`).
When both are set, the instance is any live instance in the organization (a
stage copy is allowed) and a named data product must belong to that project. A
session bind supplies both when the arguments are omitted. A lone
`X-Loxtep-Instance-Id` does not fill `project_id`.

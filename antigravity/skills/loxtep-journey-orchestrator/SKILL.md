---
name: loxtep-journey-orchestrator
description:
  Orchestrate the full Connect → Products ↔ Meaning → Use journey. Use when an
  agent needs to take a data source from first connection through to live
  delivery, handling approvals and transitions at each step, or maintain shared
  organization meaning independently of data product promotion. Routes product
  journeys to onboard-customer (get_journey_state).
license: MIT
metadata:
  platform: loxtep
  category: orchestration
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/loxtep-journey-orchestrator/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Loxtep journey orchestrator

A router. It sends a journey to the skill that owns it and keeps no step-by-step
procedure of its own.

> **Scope:** human-supervised execution. Every approval gate requires a human
> decision. Do not auto-resolve approvals or skip gates.

## Product journeys → `onboard-customer`

"Take me through the whole setup", "what's next?", "connect Shopify and make it
ready for my agent": load **`onboard-customer`**. It calls `loxtep_session` →
`get_journey_state`, does the one step `next_operation` names, and reads state
again. Do not plan the stages from this skill.

Before any workflow work, the repo-first checklist applies (full detail in
**`data-workflows`**):

- Is the project GitHub-linked (`get_project` `workspace_mode: "repo"`)? Then
  the repo path is the only path.
- Are the files committed and pushed to the linked branch?
- Has the sync run (`github_last_sync_at`)?
- Only then deploy.

A persisting `save_workflow_bundle` on a linked project is refused
(`REPO_LED_PROJECT`). Follow the refusal's `next_operation`.

## Shared meaning (no product)

Maintaining vocabulary, concepts, relationships or reusable shapes without a
product: **`semantic-ontology-mapping`** (method), **`loxtep-semantic-layer`**
(search, packages, review routing), **`loxtep-ontology`** (concepts, terms,
namespaces). Evidence → reuse → draft → typed review → verify artifact
availability. No connector, delivery or promotion is required.

When shared meaning must land on a product, finish the shared change once, then
define the product's shape and field bindings with
**`define-data-product-shape`**. Track artifact availability and consumer
adoption separately.

## Engineering tasks

Name the outcome, source and destination, environment, authorized changes and
the evidence that would satisfy the task. Reuse existing contracts, decisions
and access; a resumed task does not need a new approval.

| Task                                        | Skill                                                   |
| ------------------------------------------- | ------------------------------------------------------- |
| Verify delivery or reconcile records        | `loxtep-integration-verification`                       |
| Replay, repull or repair history            | `loxtep-replay-and-recovery`                            |
| Stale destination, lag, processing incident | `loxtep-data-operations`                                |
| Change a published shape, key or grain      | `define-data-product-shape` + `discover-govern-lineage` |
| Release definitions to an instance          | `data-workflows` + `loxtep-deployments`                 |
| Product bug or feedback                     | `report-product-issue`                                  |

Saved, deployed, materialized and published are separate states. Runtime stream
consumers never wait on another node's status; each consumer owns its
checkpoint.

## Reviews

Workflow approvals use `list_pending` + `resolve`. Semantic proposals, product
definition revisions and semantic packages have their own typed review
operations. After a decision, read the artifact's actual state; a stale Inbox
item is not evidence that an applied definition needs reapproval.

## Published meaning contract

Agents propose; people publish. Full contract:
`docs/mcp/published-meaning-contract.md`.

- **Reads** of concepts and terms carry `meaning_status` (`published`,
  `retired`, or `unknown` when only a draft exists), `version`, `published_at`,
  `cite_as` and `pending_drafts`. Cite meaning with `cite_as`. If
  `pending_drafts > 0`, say "A change to this is in review." and keep using the
  published meaning.
- **Writes** of meaning are saved as drafts. Give the person the `review_url`
  and stop.
- **Publishing** (accept, approve, deploy, apply of meaning) is a person
  gesture. Calling it returns `needs_person_review` with a `review_url`. Do not
  retry it or look for another way around it.
- **`tell_the_user`:** relay it in substance. Never present a draft as
  published.

## Implementation notes

The platform procedure behind each stage, promotion gates, approval parking and
the CDLC cross-track: load [references/pko-chain.md](references/pko-chain.md)
when you need procedure ids or gate detail. See `loxtep/docs/vocabulary.md` for
the internal → user language mapping.

## Auth

Reconnect the Loxtep MCP server to re-trigger OAuth — see **`loxtep-auth`**.

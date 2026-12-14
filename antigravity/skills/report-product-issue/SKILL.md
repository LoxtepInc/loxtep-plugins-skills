---
name: report-product-issue
description:
  Report a Loxtep bug, suggest an improvement, or send other product feedback
  from the installation where it happened. Use when something in this install
  did the wrong thing, a command or operation should change, or the person asks
  to file what went wrong. Submit with loxtep_session submit_agent_report,
  loxtep report --file, or client.session.submit_agent_report.
license: MIT
metadata:
  platform: loxtep
  category: operations
  documentation: https://github.com/LoxtepInc/loxtep-plugins-skills/blob/main/antigravity/skills/report-product-issue/SKILL.md
---

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Report a product issue

Send one report about what happened in this installation. Include enough detail
for a person to reproduce or judge it. Submit only through the hosted MCP call,
the CLI, or the SDK method below. The report is accepted for review. A product
issue is opened only when the report is about Loxtep and includes enough detail
to act on. The acceptance response does not include an issue number.

## What to send

Required:

- `title` — short, specific (8–140 characters)
- `summary` — what is wrong or what should change
- `what_happened` — what the caller did and what came back
- `surface` — `mcp`, `cli`, `sdk`, `studio`, `api`, `runtime`, `docs`, or
  `other`
- `command_or_operation` — the command, MCP operation, API path, or screen

Include these when you have them:

- `expected` — what should have happened
- `steps` — ordered actions already taken
- `error_text` — the message the caller saw
- `installation` — `environment` (`dev`, `prod`, `self_hosted`, or `unknown`),
  `sdk_version`, `cli_version`, `node_version`, `mcp_server_url`, `instance_id`,
  `project_id`
- `evidence` — `request_ids`, `happened_at`, and a short `log_excerpt`
- `agent_name` and `skill_name` — who is reporting

Leave out secrets, tokens, and customer records. A pasted token is not useful
and should not be in the report.

## Hosted MCP

Call `loxtep_session` → `submit_agent_report` with the fields above.

Attribute the call:

```json
{ "_metadata": { "skill_name": "report-product-issue" } }
```

The call returns `submission_id`, `status` `submitted`, and a message that the
report was accepted for review.

## CLI and SDK

`loxtep report --file <path>` submits the JSON file. Use `--file -` to read
stdin. The CLI sets `client_surface` to `cli` and prints `submission_id`,
`status`, and `message`. It does not print an issue URL.

`client.session.submit_agent_report` sends the same body. It sets
`client_surface` to `sdk` when that field is omitted.

A CLI install that does not yet include `report` can post the same JSON to
`POST /ai/agent-reports` with `client_surface` set to `cli`, `sdk`, or `api`.
Hosted MCP sets `client_surface` to `mcp`.

## After acceptance

Tell the person the report was accepted and give them the `submission_id`. Stop
there. The acceptance response is the result of this submission. If the
response is an error, correct the fields it names and submit again. Do not send
a second report for the same incident while the first one is still accepted.

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Generic example: discovery to a passing test

Load this when you want the full worked example with create payloads for a
public API-key source and a private source.

## Generic example (discovery → successful test)

Placeholders only. Stop after test unless the user authorizes samples or ingest.

1. Session: `loxtep_session` → `get_current_user` (need `connectors:read`;
   `connectors:write` to create).
2. Discover: `loxtep_connect` → `list_connector_types`. Pick the slug the user
   named. If schema fields are unclear,
   `GET /dataproducts/connector-packages/{slug}` (`catalog:read`) or
   `list_templates` / `get_template`.
3. Ask: public or private? credentials? TLS CA? If multiple instances,
   `instance_id`?
4. Inspect instance: `list_instances`. For private: `list_observe_bots` with
   `instance_id` and confirm `connectors-private-512`. If missing, collect
   subnet/SG IDs and use **`loxtep-instances`** / operator runtimes deploy
   ([private-connectivity.md](private-connectivity.md)) — do not create the
   connector until the runtime exists.
5. Create (mutate; ask first). Public API-key example:

```json
{
  "operation": "create_connector",
  "connector_type": "rest-api",
  "metadata": {
    "name": "Example API",
    "custom_settings": {
      "auth_type": "api_key",
      "base_url": "https://api.example.com"
    }
  }
}
```

Private example (type-specific settings from that package; secret in the write
only):

```json
{
  "operation": "create_connector",
  "connector_type": "<private-capable-slug>",
  "metadata": {
    "name": "Private source",
    "network_binding": "customer_vpc",
    "custom_settings": {
      "tls": { "tls": true }
    }
  }
}
```

6. Confirm the response shows `connector_id` and redacted secrets.
7. Test:

```json
{
  "operation": "test_connector",
  "connector_id": "<uuid>",
  "instance_id": "<uuid-if-required>"
}
```

8. Report layers: available, runtime present, network ready, `passed: true`,
   ingestion not started. Hand off to **`data-workflows`** only when the user
   wants ingest.

<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# Create connectors, store secrets, match auth and TLS

Load this for the exact create/update shapes (MCP, SDK, REST), secret externalization, the auth-type → create-path table, TLS and CA rules, Postgres `auth_mode=iam`, and type-specific probe contracts.

## 5. Create and update connectors (secrets)

Permission: `connectors:write`.

OAuth catalog types: `get_oauth_url` (not `create_connector`). Non-OAuth:
`create_connector` with `connector_type` + `metadata`. Secrets may be omitted at
create and completed later with `update_connector`.

```json
{
  "operation": "create_connector",
  "connector_type": "<slug-from-list_connector_types>",
  "metadata": {
    "name": "<display name>",
    "network_binding": "customer_vpc"
  }
}
```

Put type-specific non-secret fields in `metadata` / `metadata.custom_settings`
as required by that type's template or package. Put credentials in the same
write; the API **externalizes** sensitive keys to SSM Parameter Store
(`/loxtep/{organization_id}/connectors/{connector_id}/metadata/…`) as
`SecureString`. The write response may include `externalized_parameter_refs`
(paths only). Later `list_connectors` / GET returns `[REDACTED]` and does
**not** return the secret or, on GET, the SSM path.

SDK (Node and Python):

```ts
await client.connect.connectors.create({
  connector_type: '<slug>',
  metadata: { name: '<display name>' },
});
await client.connect.connectors.update('<connector_id>', {
  metadata: {
    /* … */
  },
});
```

REST: `POST /connectors/connectors`,
`PUT /connectors/connectors/{connector_id}`. Metadata is shallow-merged on PUT.

There is **no** `loxtep connectors create` or `loxtep connectors get` CLI
command. CLI list: `loxtep connectors list [--type sdk]`.

For SDK connectors (`connector_type: "sdk"`): `metadata.name` is required;
`metadata.instance_id` is required when the org has multiple instances.

## 6. Match authentication and TLS

Use `auth_type` / `primary_auth_schemes` from `list_connector_types`.

| Catalog `auth_type`                                        | Create path                                                                                                                               |
| ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `oauth2`                                                   | `get_oauth_url` with `connector_type` or `connector_id`; user completes browser OAuth                                                     |
| `api_key` / `basic` / `bearer` / `jwt` / `custom` / `none` | `create_connector` / `update_connector`                                                                                                   |
| rest-api family                                            | one primary in `metadata.custom_settings.auth_type`; when `oauth2` set `oauth_grant_type` to `authorization_code` or `client_credentials` |

Do not stack Basic+Bearer+OAuth2. Add only that scheme's credential fields.

TLS: follow the type package. Private database sources typically need
`tls: true` plus a customer CA (`tls.ca` or `tls.tlsCAFile`). Invalid cert or
hostname fails closed (`TLS_POLICY_VIOLATION` / `TLS_FAILURE`) unless a
documented insecure gate exists for that type. Ask the customer for the CA and
hostname policy; do not disable verification.

MongoDB connection TLS/CA stay on the **org connector**. Workflow deploy can
inherit that trust onto the connection without copying CA PEMs into workspace
files. Connector forms may serialize unset optional transport fields as JSON
null (`tls.ca`, `tlsCAFile`, `read_preference`, `socketTimeoutMS`). Deploy-time
`inheritMongoConnectionTransport` treats those nulls as absent so the runtime
schema sees omitted optional values, not JSON null. False TLS flags and actual
trust values are kept. Per-instance source policy (CDC filters,
`exclude_collections`, and similar) belongs on connection
`configuration.source_settings`, not on connector credentials. Do not put
`tls.ca`, URIs, or `custom_settings` in a source-settings overlay. See
[`docs/workflows/instance-source-settings.md`](../../../../docs/workflows/instance-source-settings.md).
A platform server release that includes that resolver is required before
deploying a consuming definition.

Postgres (`postgres` / `postgresql` / `postgres-source`) also has
`custom_settings.auth_mode`:

| `auth_mode`          | Create path                                                                                                                                                                                                                                           |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `password` (default) | stored `password` or `connection_string`                                                                                                                                                                                                              |
| `iam`                | RDS IAM. Discrete `host` / `port` / `database` / `username` only. `ssl_mode=verify-full` and `ssl_ca` (CA PEM) required. Do not set `password` or `connection_string`. Do not enable CDC. `aws_region` optional when it matches runtime `AWS_REGION`. |

IAM username is the database user granted `rds_iam`, not an access key. The
runtime principal needs `rds-db:connect` on
`arn:aws:rds-db:<region>:<account>:dbuser:<proxy-resource-id>/<db-username>`.
The RDS Proxy must have IAM authentication enabled. Studio clears a stored
password and forces `verify-full` when the user picks `iam`.

Type-specific contracts (do not copy their field names into other types):

- Postgres IAM / private probe:
  `platform-backend/connectors/providers/postgres/PRIVATE_TEST.md` (minimum
  version `postgres-private-probe/1`)
- MongoDB source private probe:
  `platform-backend/connectors/providers/mongodb-source/PATCH_PRIVATE_TEST.md`
  (minimum version `mongodb-source-private-probe/2`)
- MongoDB operator notes:
  `platform-backend/connectors/providers/mongodb-source/README.md`

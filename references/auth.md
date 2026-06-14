# Ghost Admin API Authentication

## Environment

Set these values before running the scripts:

```bash
export GHOST_API_URL=https://blog.example.com
export GHOST_API_KEY='id:secret'
```

The Admin API key comes from Ghost Admin under Integrations. It is shown as one string with a key id, a colon, and a hex secret.

## JWT

The scripts generate a fresh JWT on every request:

- Header: `alg: HS256`, `typ: JWT`, `kid: <key id>`
- Payload: `iat`, `exp`, `aud: /admin/`
- Signature: HMAC-SHA256 using the hex-decoded secret
- Authorization header: `Authorization: Ghost <token>`

The token lifetime is capped at 300 seconds by `scripts/ghost_jwt.py`.

## Common Errors

- `401 Unauthorized`: missing env, invalid key id, invalid secret, expired token, or wrong `aud`
- `403 Forbidden`: key exists but lacks access to the requested Admin API operation
- `404 Not Found`: wrong `GHOST_API_URL`, wrong resource id, wrong slug, or missing `/ghost/api/admin` path
- `422 ValidationError`: payload shape or field value is invalid

Use dry run mode to inspect the built request without network access:

```bash
GHOST_DRY_RUN=1 scripts/ghost_post.sh list --status draft --limit 3
```

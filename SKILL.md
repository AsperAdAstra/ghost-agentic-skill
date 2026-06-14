---
name: publishing-to-ghost
description: Publishes and manages posts, tags, and feature image uploads on a self-hosted Ghost blog through the Ghost Admin API. Use when creating, updating, publishing, scheduling, listing, or deleting posts on a self-hosted Ghost blog, uploading an image for a Ghost post, or when the user mentions Ghost, Ghost Admin API, or ghost-publisher.
---

# Publishing to Ghost

The skill operates a publish-focused Ghost Admin API client. It handles posts and tags only; it is not a full Ghost CRUD wrapper and not a one-shot publishing workflow.

## Scope

Use for:

- Creating draft posts with title, HTML, excerpt, status, tags, feature image, visibility, custom excerpt, meta title, or meta description
- Image Upload for post feature images
- Publishing posts immediately or scheduling posts with `published_at`
- Updating posts, including status flips, body edits, and tag attachment
- Getting, listing, and deleting posts
- Listing, creating, getting, updating, and deleting tags

Skip explicitly:

- Author CRUD
- Member, newsletter, or email sends
- Theme or setting changes
- Page resources

## Required Environment

- `GHOST_API_URL`: base blog URL, such as `https://blog.example.com`
- `GHOST_API_KEY`: Admin API key from Ghost Integrations, formatted as `id:secret`
- `jq`, `curl`, `python3`, and Python dependency `PyJWT`

Install the Python dependency from the skill directory when needed:

```bash
python3 -m pip install -r requirements.txt
```

Read `references/auth.md` when authentication setup, JWT format, or error diagnosis is needed. Read `references/api-surface.md` when endpoint shapes or supported fields need confirmation.

## Core Procedure

Task Progress:
- [ ] Confirm `GHOST_API_URL` and `GHOST_API_KEY` are present.
- [ ] Choose exactly one operation for the current turn.
- [ ] Use the narrow post or tag helper when it fits.
- [ ] Use `scripts/ghost_api.sh` for raw endpoint calls that helpers do not cover.
- [ ] When `--feature-image-file` is used, confirm the upload returned a URL before continuing.
- [ ] Inspect structured JSON on stdout and stderr status before deciding the next operation.

## Commands

Generate a fresh Ghost Admin JWT:

```bash
scripts/ghost_jwt.py
```

Call an arbitrary Admin API endpoint:

```bash
scripts/ghost_api.sh GET "/ghost/api/admin/posts/?limit=5&include=tags,authors"
scripts/ghost_api.sh PUT "/ghost/api/admin/posts/<id>/" payload.json
```

Create a draft post:

```bash
scripts/ghost_post.sh create-draft \
  --title "Launch notes" \
  --html-file body.html \
  --excerpt "Short summary" \
  --tag "Announcements"
```

Create a draft post with image:

```bash
scripts/ghost_post.sh create-draft \
  --title "Launch notes" \
  --html-file body.html \
  --feature-image-file /tmp/post-image.jpg \
  --tag "Announcements"
```

Publish now:

```bash
scripts/ghost_post.sh publish --id "<post-id>"
```

Schedule publication:

```bash
scripts/ghost_post.sh publish --id "<post-id>" --published-at "2030-01-15T16:00:00.000Z"
```

Update with a JSON payload:

```bash
scripts/ghost_post.sh update --id "<post-id>" --data payload.json
```

Get, list, or delete posts:

```bash
scripts/ghost_post.sh get --slug "launch-notes"
scripts/ghost_post.sh list --status draft --tag announcements --limit 10
scripts/ghost_post.sh delete --id "<post-id>"
```

Work with tags:

```bash
scripts/ghost_tag.sh list --limit 50
scripts/ghost_tag.sh create --name "Announcements" --slug announcements
scripts/ghost_tag.sh get --slug announcements
scripts/ghost_tag.sh update --id "<tag-id>" --data tag.json
scripts/ghost_tag.sh delete --id "<tag-id>"
```

## Payload Rules

- Post create/update payloads use Ghost's `{"posts":[...]}` envelope.
- Tag create/update payloads use Ghost's `{"tags":[...]}` envelope.
- Helpers print only JSON to stdout. Human-readable status goes to stderr.
- Scripts generate a fresh JWT for every call.
- `GHOST_DRY_RUN=1` builds the request and prints structured JSON without contacting Ghost.

## Validation

Before destructive operations:

Task Progress:
- [ ] Fetch the post or tag by id or slug.
- [ ] Confirm the returned object is the intended target.
- [ ] Run the delete command only after the target is confirmed.

Before scheduling:

Task Progress:
- [ ] Confirm `published_at` is an ISO 8601 timestamp with timezone.
- [ ] Confirm the desired scheduled state is represented as `status: scheduled`.
- [ ] Fetch the post after update to verify status and timestamp.

## Common Pitfalls

- Do not reuse old JWTs; each script call generates a new token.
- Do not send Markdown as `html`; Ghost post bodies in this skill use the Admin API `html` field.
- Do not use the pages endpoint; this skill is posts-only.
- When a local image file is available, prefer `--feature-image-file` over `--feature-image`; this skill uploads the file and uses the returned URL.
- Do not send newsletter or member operations.

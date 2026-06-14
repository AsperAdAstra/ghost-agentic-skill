# Ghost Admin API Surface

This skill uses only posts and tags through `/ghost/api/admin`.

## Posts

Endpoints:

- `POST /ghost/api/admin/posts/?source=html`
- `PUT /ghost/api/admin/posts/{id}/?source=html`
- `GET /ghost/api/admin/posts/{id}/?include=tags,authors`
- `GET /ghost/api/admin/posts/slug/{slug}/?include=tags,authors`
- `GET /ghost/api/admin/posts/?limit=N&include=tags,authors&filter=...`
- `DELETE /ghost/api/admin/posts/{id}/`

Post payload envelope:

```json
{
  "posts": [
    {
      "title": "Post title",
      "html": "<p>Body</p>",
      "status": "draft"
    }
  ]
}
```

Supported helper fields:

- `title`
- `html`
- `excerpt`
- `status`
- `tags`
- `feature_image`
- `visibility`
- `custom_excerpt`
- `meta_title`
- `meta_description`
- `published_at`

Scheduling uses `status: scheduled` with a future `published_at` value.

## Tags

Endpoints:

- `GET /ghost/api/admin/tags/?limit=N`
- `POST /ghost/api/admin/tags/`
- `GET /ghost/api/admin/tags/{id}/`
- `GET /ghost/api/admin/tags/slug/{slug}/`
- `PUT /ghost/api/admin/tags/{id}/`
- `DELETE /ghost/api/admin/tags/{id}/`

Tag payload envelope:

```json
{
  "tags": [
    {
      "name": "Announcements",
      "slug": "announcements"
    }
  ]
}
```

## Filters

The post list helper builds common filters:

- `status:<status>`
- `tag:<tag-slug>`
- `author:<author-slug>`

Combined filters are joined with `+` and URL-encoded by the script.

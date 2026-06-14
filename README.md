# publishing-to-ghost

Agent Skills package for Bob, Eli's content and PR manager agent, to publish posts and manage tags on a self-hosted Ghost blog through the Ghost Admin API.

## Setup

```bash
python3 -m pip install -r requirements.txt
export GHOST_API_URL=https://blog.example.com
export GHOST_API_KEY='id:secret'
```

## Smoke Test

```bash
GHOST_DRY_RUN=1 scripts/ghost_post.sh create-draft \
  --title "Dry run" \
  --html "<p>Hello Ghost.</p>" \
  --tag "Announcements"
```

With an image: `scripts/ghost_post.sh create-draft --title "Launch notes" --html "<p>Body</p>" --feature-image-file /tmp/post-image.jpg`

The scripts print JSON to stdout and status messages to stderr.

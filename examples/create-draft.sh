#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

"$script_dir/scripts/ghost_post.sh" create-draft \
  --title "Example draft post" \
  --html "<p>This draft was created through the Ghost Admin API.</p>" \
  --excerpt "A short draft created by the publishing-to-ghost skill." \
  --tag "Announcements"

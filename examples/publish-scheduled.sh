#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: publish-scheduled.sh POST_ID ISO_PUBLISHED_AT" >&2
  exit 2
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

"$script_dir/scripts/ghost_post.sh" publish \
  --id "$1" \
  --published-at "$2"

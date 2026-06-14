#!/usr/bin/env bash

ghost_tag_dir() {
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd
}

ghost_tag_usage() {
  cat >&2 <<'EOF'
Usage:
  ghost_tag.sh list [--limit N]
  ghost_tag.sh create --name NAME [--slug SLUG] [--description TEXT] [--color HEX]
  ghost_tag.sh get (--id ID|--slug SLUG)
  ghost_tag.sh update --id ID --data JSON_FILE|-
  ghost_tag.sh delete --id ID
EOF
}

urlencode() {
  jq -nr --arg v "$1" '$v|@uri'
}

api() {
  "$(ghost_tag_dir)/ghost_api.sh" "$@"
}

list_tags() {
  limit=50
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --limit) limit=$2; shift 2 ;;
      *) echo "ghost_tag: unknown list option $1" >&2; return 2 ;;
    esac
  done
  api GET "/ghost/api/admin/tags/?limit=$(urlencode "$limit")"
}

create_tag() {
  name=
  slug=
  description=
  color=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --name) name=$2; shift 2 ;;
      --slug) slug=$2; shift 2 ;;
      --description) description=$2; shift 2 ;;
      --color) color=$2; shift 2 ;;
      *) echo "ghost_tag: unknown create option $1" >&2; return 2 ;;
    esac
  done
  if [ -z "$name" ]; then
    echo "ghost_tag: --name is required" >&2
    return 2
  fi
  payload=$(mktemp)
  jq -n \
    --arg name "$name" \
    --arg slug "$slug" \
    --arg description "$description" \
    --arg color "$color" \
    '{tags:[{name:$name}]}
    | if $slug != "" then .tags[0].slug = $slug else . end
    | if $description != "" then .tags[0].description = $description else . end
    | if $color != "" then .tags[0].accent_color = $color else . end' >"$payload"
  api POST "/ghost/api/admin/tags/" "$payload"
  rm -f "$payload"
}

get_tag() {
  id=
  slug=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      --slug) slug=$2; shift 2 ;;
      *) echo "ghost_tag: unknown get option $1" >&2; return 2 ;;
    esac
  done
  if [ -n "$id" ] && [ -n "$slug" ]; then
    echo "ghost_tag: choose --id or --slug, not both" >&2
    return 2
  fi
  if [ -n "$id" ]; then
    api GET "/ghost/api/admin/tags/${id}/"
  elif [ -n "$slug" ]; then
    api GET "/ghost/api/admin/tags/slug/$(urlencode "$slug")/"
  else
    echo "ghost_tag: --id or --slug is required" >&2
    return 2
  fi
}

update_tag() {
  id=
  data=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      --data) data=$2; shift 2 ;;
      *) echo "ghost_tag: unknown update option $1" >&2; return 2 ;;
    esac
  done
  if [ -z "$id" ] || [ -z "$data" ]; then
    echo "ghost_tag: --id and --data are required" >&2
    return 2
  fi
  api PUT "/ghost/api/admin/tags/${id}/" "$data"
}

delete_tag() {
  id=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      *) echo "ghost_tag: unknown delete option $1" >&2; return 2 ;;
    esac
  done
  if [ -z "$id" ]; then
    echo "ghost_tag: --id is required" >&2
    return 2
  fi
  api DELETE "/ghost/api/admin/tags/${id}/"
}

ghost_tag_main() {
  if [ "$#" -lt 1 ]; then
    ghost_tag_usage
    return 2
  fi
  cmd=$1
  shift
  case "$cmd" in
    list) list_tags "$@" ;;
    create) create_tag "$@" ;;
    get) get_tag "$@" ;;
    update) update_tag "$@" ;;
    delete) delete_tag "$@" ;;
    -h|--help|help) ghost_tag_usage ;;
    *) echo "ghost_tag: unknown command $cmd" >&2; ghost_tag_usage; return 2 ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  ghost_tag_main "$@"
fi

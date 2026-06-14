#!/usr/bin/env bash

ghost_post_dir() {
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd
}

ghost_post_usage() {
  cat >&2 <<'EOF'
Usage:
  ghost_post.sh create-draft --title TITLE (--html HTML|--html-file FILE) [options]
  ghost_post.sh publish --id ID [--published-at ISO_TIME]
  ghost_post.sh update --id ID --data JSON_FILE|-
  ghost_post.sh get (--id ID|--slug SLUG)
  ghost_post.sh list [--status STATUS] [--tag SLUG] [--author SLUG] [--limit N]
  ghost_post.sh delete --id ID

Create options:
  --excerpt TEXT
  --status draft|published|scheduled
  --tag NAME_OR_SLUG       Repeatable
  --feature-image URL
  --feature-image-file PATH
  --visibility public|members|paid|tiers
  --custom-excerpt TEXT
  --meta-title TEXT
  --meta-description TEXT
EOF
}

urlencode() {
  jq -nr --arg v "$1" '$v|@uri'
}

api() {
  "$(ghost_post_dir)/ghost_api.sh" "$@"
}

image_api() {
  "$(ghost_post_dir)/ghost_image.sh" "$@"
}

json_string_array() {
  if [ "$#" -eq 0 ]; then
    printf '[]'
    return 0
  fi
  printf '%s\n' "$@" | jq -R . | jq -s .
}

create_draft() {
  title=
  html=
  html_file=
  excerpt=
  status=draft
  feature_image=
  feature_image_file=
  visibility=
  custom_excerpt=
  meta_title=
  meta_description=
  tags_file=$(mktemp)

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --title) title=$2; shift 2 ;;
      --html) html=$2; shift 2 ;;
      --html-file) html_file=$2; shift 2 ;;
      --excerpt) excerpt=$2; shift 2 ;;
      --status) status=$2; shift 2 ;;
      --tag) printf '%s\n' "$2" >>"$tags_file"; shift 2 ;;
      --feature-image) feature_image=$2; shift 2 ;;
      --feature-image-file) feature_image_file=$2; shift 2 ;;
      --visibility) visibility=$2; shift 2 ;;
      --custom-excerpt) custom_excerpt=$2; shift 2 ;;
      --meta-title) meta_title=$2; shift 2 ;;
      --meta-description) meta_description=$2; shift 2 ;;
      *) echo "ghost_post: unknown create-draft option $1" >&2; rm -f "$tags_file"; return 2 ;;
    esac
  done

  if [ -z "$title" ]; then
    echo "ghost_post: --title is required" >&2
    rm -f "$tags_file"
    return 2
  fi
  if [ -n "$html_file" ]; then
    html=$(cat "$html_file")
  fi
  if [ -z "$html" ]; then
    echo "ghost_post: --html or --html-file is required" >&2
    rm -f "$tags_file"
    return 2
  fi
  if [ -n "$feature_image" ] && [ -n "$feature_image_file" ]; then
    echo "ghost_post: choose --feature-image or --feature-image-file, not both" >&2
    rm -f "$tags_file"
    return 2
  fi
  if [ -n "$feature_image_file" ]; then
    image_response=$(image_api upload --file "$feature_image_file") || {
      rm -f "$tags_file"
      return 1
    }
    feature_image=$(printf '%s' "$image_response" | jq -r '.images[0].url // .url // empty')
    if [ -z "$feature_image" ] || [ "$feature_image" = "null" ]; then
      echo "ghost_post: image upload response did not include a URL" >&2
      rm -f "$tags_file"
      return 1
    fi
    echo "ghost_post: image upload returned feature_image URL" >&2
  fi

  payload=$(mktemp)
  tags_json=$(mktemp)
  jq -R 'select(length > 0) | {name:.}' "$tags_file" | jq -s . >"$tags_json"
  jq -n \
    --arg title "$title" \
    --arg html "$html" \
    --arg excerpt "$excerpt" \
    --arg status "$status" \
    --arg feature_image "$feature_image" \
    --arg visibility "$visibility" \
    --arg custom_excerpt "$custom_excerpt" \
    --arg meta_title "$meta_title" \
    --arg meta_description "$meta_description" \
    --slurpfile tags "$tags_json" \
    '{posts:[{
      title:$title,
      html:$html,
      status:$status
    }]}
    | if $excerpt != "" then .posts[0].excerpt = $excerpt else . end
    | if $feature_image != "" then .posts[0].feature_image = $feature_image else . end
    | if $visibility != "" then .posts[0].visibility = $visibility else . end
    | if $custom_excerpt != "" then .posts[0].custom_excerpt = $custom_excerpt else . end
    | if $meta_title != "" then .posts[0].meta_title = $meta_title else . end
    | if $meta_description != "" then .posts[0].meta_description = $meta_description else . end
    | if ($tags[0] | length) > 0 then .posts[0].tags = $tags[0] else . end' >"$payload"

  rm -f "$tags_file" "$tags_json"
  api POST "/ghost/api/admin/posts/?source=html" "$payload"
  rm -f "$payload"
}

publish_post() {
  id=
  published_at=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      --published-at) published_at=$2; shift 2 ;;
      *) echo "ghost_post: unknown publish option $1" >&2; return 2 ;;
    esac
  done
  if [ -z "$id" ]; then
    echo "ghost_post: --id is required" >&2
    return 2
  fi
  payload=$(mktemp)
  if [ -n "$published_at" ]; then
    jq -n --arg published_at "$published_at" '{posts:[{status:"scheduled",published_at:$published_at}]}' >"$payload"
  else
    jq -n '{posts:[{status:"published"}]}' >"$payload"
  fi
  api PUT "/ghost/api/admin/posts/${id}/" "$payload"
  rm -f "$payload"
}

update_post() {
  id=
  data=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      --data) data=$2; shift 2 ;;
      *) echo "ghost_post: unknown update option $1" >&2; return 2 ;;
    esac
  done
  if [ -z "$id" ] || [ -z "$data" ]; then
    echo "ghost_post: --id and --data are required" >&2
    return 2
  fi
  api PUT "/ghost/api/admin/posts/${id}/?source=html" "$data"
}

get_post() {
  id=
  slug=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      --slug) slug=$2; shift 2 ;;
      *) echo "ghost_post: unknown get option $1" >&2; return 2 ;;
    esac
  done
  if [ -n "$id" ] && [ -n "$slug" ]; then
    echo "ghost_post: choose --id or --slug, not both" >&2
    return 2
  fi
  if [ -n "$id" ]; then
    api GET "/ghost/api/admin/posts/${id}/?include=tags,authors"
  elif [ -n "$slug" ]; then
    api GET "/ghost/api/admin/posts/slug/$(urlencode "$slug")/?include=tags,authors"
  else
    echo "ghost_post: --id or --slug is required" >&2
    return 2
  fi
}

list_posts() {
  status=
  tag=
  author=
  limit=15
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --status) status=$2; shift 2 ;;
      --tag) tag=$2; shift 2 ;;
      --author) author=$2; shift 2 ;;
      --limit) limit=$2; shift 2 ;;
      *) echo "ghost_post: unknown list option $1" >&2; return 2 ;;
    esac
  done

  filter=
  [ -n "$status" ] && filter="status:$status"
  if [ -n "$tag" ]; then
    [ -n "$filter" ] && filter="${filter}+"
    filter="${filter}tag:$tag"
  fi
  if [ -n "$author" ]; then
    [ -n "$filter" ] && filter="${filter}+"
    filter="${filter}author:$author"
  fi

  path="/ghost/api/admin/posts/?limit=$(urlencode "$limit")&include=tags,authors"
  [ -n "$filter" ] && path="${path}&filter=$(urlencode "$filter")"
  api GET "$path"
}

delete_post() {
  id=
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      *) echo "ghost_post: unknown delete option $1" >&2; return 2 ;;
    esac
  done
  if [ -z "$id" ]; then
    echo "ghost_post: --id is required" >&2
    return 2
  fi
  api DELETE "/ghost/api/admin/posts/${id}/"
}

ghost_post_main() {
  if [ "$#" -lt 1 ]; then
    ghost_post_usage
    return 2
  fi
  cmd=$1
  shift
  case "$cmd" in
    create-draft) create_draft "$@" ;;
    publish) publish_post "$@" ;;
    update) update_post "$@" ;;
    get) get_post "$@" ;;
    list) list_posts "$@" ;;
    delete) delete_post "$@" ;;
    -h|--help|help) ghost_post_usage ;;
    *) echo "ghost_post: unknown command $cmd" >&2; ghost_post_usage; return 2 ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  ghost_post_main "$@"
fi

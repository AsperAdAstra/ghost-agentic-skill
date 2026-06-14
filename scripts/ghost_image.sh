#!/usr/bin/env bash

ghost_image_dir() {
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd
}

ghost_image_usage() {
  cat >&2 <<'EOF'
Usage:
  ghost_image.sh upload --file PATH [--purpose image|profile_image]

Environment:
  GHOST_API_URL   Base Ghost URL, e.g. https://blog.example.com
  GHOST_API_KEY   Ghost Admin API key in id:secret format
  GHOST_DRY_RUN   Set to 1 to print the built request without network I/O
EOF
}

ghost_image_require_env() {
  if [ -z "${GHOST_API_URL:-}" ]; then
    echo "ghost_image: GHOST_API_URL is required" >&2
    return 2
  fi
  if [ -z "${GHOST_API_KEY:-}" ]; then
    echo "ghost_image: GHOST_API_KEY is required" >&2
    return 2
  fi
}

ghost_image_file_size() {
  stat -c '%s' "$1" 2>/dev/null || wc -c <"$1"
}

ghost_image_upload() {
  file=
  purpose=image

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --file) file=$2; shift 2 ;;
      --purpose) purpose=$2; shift 2 ;;
      *) echo "ghost_image: unknown upload option $1" >&2; return 2 ;;
    esac
  done

  if [ -z "$file" ]; then
    echo "ghost_image: --file is required" >&2
    return 2
  fi
  if [ "$purpose" != "image" ] && [ "$purpose" != "profile_image" ]; then
    echo "ghost_image: --purpose must be image or profile_image" >&2
    return 2
  fi
  if [ ! -f "$file" ]; then
    echo "ghost_image: file not found: $file" >&2
    return 2
  fi

  size=$(ghost_image_file_size "$file")
  max_size=$((50 * 1024 * 1024))
  if [ "$size" -eq 0 ]; then
    echo "ghost_image: file is empty: $file" >&2
    return 2
  fi
  if [ "$size" -gt "$max_size" ]; then
    echo "ghost_image: file exceeds 50 MB Ghost upload limit: $file" >&2
    return 2
  fi

  ghost_image_require_env

  command -v curl >/dev/null 2>&1 || { echo "ghost_image: curl is required" >&2; return 2; }
  command -v jq >/dev/null 2>&1 || { echo "ghost_image: jq is required" >&2; return 2; }
  command -v python3 >/dev/null 2>&1 || { echo "ghost_image: python3 is required" >&2; return 2; }

  base=${GHOST_API_URL%/}
  path="/ghost/api/admin/images/upload/"
  url="${base}${path}"
  script_dir=$(ghost_image_dir)
  token=$(GHOST_API_KEY=$GHOST_API_KEY python3 "$script_dir/ghost_jwt.py")

  if [ "${GHOST_DRY_RUN:-0}" = "1" ]; then
    echo "ghost_image: dry-run POST ${url}" >&2
    filename=$(basename -- "$file")
    dry_run_url="${base}/content/images/dry-run/${filename}"
    jq -n \
      --arg method "POST" \
      --arg url "$url" \
      --arg auth "Ghost $token" \
      --arg file "$file" \
      --arg purpose "$purpose" \
      --arg image_url "$dry_run_url" \
      --arg ref "$file" \
      '{method:$method,url:$url,headers:{"Authorization":$auth},form:{file:("@"+$file),purpose:$purpose},images:[{url:$image_url,ref:$ref}]}'
    return 0
  fi

  tmp=$(mktemp)
  http_code=$(curl -sS -o "$tmp" -w '%{http_code}' \
    -X POST "$url" \
    -H "Authorization: Ghost $token" \
    -F "file=@${file}" \
    -F "purpose=${purpose}")

  if [ "$http_code" -ge 200 ] && [ "$http_code" -lt 300 ]; then
    echo "ghost_image: POST ${path} succeeded (${http_code})" >&2
    cat "$tmp"
    rm -f "$tmp"
    return 0
  fi

  echo "ghost_image: POST ${path} failed (${http_code})" >&2
  cat "$tmp" >&2
  rm -f "$tmp"
  return 1
}

ghost_image_main() {
  if [ "$#" -lt 1 ]; then
    ghost_image_usage
    return 2
  fi
  cmd=$1
  shift
  case "$cmd" in
    upload) ghost_image_upload "$@" ;;
    -h|--help|help) ghost_image_usage ;;
    *) echo "ghost_image: unknown command $cmd" >&2; ghost_image_usage; return 2 ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  ghost_image_main "$@"
fi

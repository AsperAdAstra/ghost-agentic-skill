#!/usr/bin/env bash

ghost_api_dir() {
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd
}

ghost_api_usage() {
  cat >&2 <<'EOF'
Usage:
  ghost_api.sh METHOD PATH [JSON_FILE|-]

Environment:
  GHOST_API_URL   Base Ghost URL, e.g. https://blog.example.com
  GHOST_API_KEY   Ghost Admin API key in id:secret format
  GHOST_DRY_RUN   Set to 1 to print the built request without network I/O
EOF
}

ghost_api_require_env() {
  if [ -z "${GHOST_API_URL:-}" ]; then
    echo "ghost_api: GHOST_API_URL is required" >&2
    return 2
  fi
  if [ -z "${GHOST_API_KEY:-}" ]; then
    echo "ghost_api: GHOST_API_KEY is required" >&2
    return 2
  fi
}

ghost_api_main() {
  if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    ghost_api_usage
    return 2
  fi

  ghost_api_require_env

  command -v curl >/dev/null 2>&1 || { echo "ghost_api: curl is required" >&2; return 2; }
  command -v jq >/dev/null 2>&1 || { echo "ghost_api: jq is required" >&2; return 2; }
  command -v python3 >/dev/null 2>&1 || { echo "ghost_api: python3 is required" >&2; return 2; }

  method=$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')
  path=$2
  data_arg=${3:-}
  base=${GHOST_API_URL%/}
  url="${base}${path}"
  script_dir=$(ghost_api_dir)
  token=$(GHOST_API_KEY=$GHOST_API_KEY python3 "$script_dir/ghost_jwt.py")

  body_file=
  cleanup_file=
  if [ -n "$data_arg" ]; then
    if [ "$data_arg" = "-" ]; then
      body_file=$(mktemp)
      cleanup_file=$body_file
      cat >"$body_file"
    else
      body_file=$data_arg
    fi
    jq empty "$body_file" >/dev/null
  fi

  if [ "${GHOST_DRY_RUN:-0}" = "1" ]; then
    echo "ghost_api: dry-run ${method} ${url}" >&2
    if [ -n "$body_file" ]; then
      jq -n \
        --arg method "$method" \
        --arg url "$url" \
        --arg auth "Ghost $token" \
        --argjson body "$(cat "$body_file")" \
        '{method:$method,url:$url,headers:{"Authorization":$auth,"Content-Type":"application/json"},body:$body}'
    else
      jq -n \
        --arg method "$method" \
        --arg url "$url" \
        --arg auth "Ghost $token" \
        '{method:$method,url:$url,headers:{"Authorization":$auth,"Content-Type":"application/json"}}'
    fi
    [ -n "$cleanup_file" ] && rm -f "$cleanup_file"
    return 0
  fi

  tmp=$(mktemp)
  http_code=000
  if [ -n "$body_file" ]; then
    http_code=$(curl -sS -o "$tmp" -w '%{http_code}' \
      -X "$method" "$url" \
      -H "Authorization: Ghost $token" \
      -H "Content-Type: application/json" \
      --data-binary "@$body_file")
  else
    http_code=$(curl -sS -o "$tmp" -w '%{http_code}' \
      -X "$method" "$url" \
      -H "Authorization: Ghost $token" \
      -H "Content-Type: application/json")
  fi

  [ -n "$cleanup_file" ] && rm -f "$cleanup_file"

  if [ "$http_code" -ge 200 ] && [ "$http_code" -lt 300 ]; then
    echo "ghost_api: ${method} ${path} succeeded (${http_code})" >&2
    cat "$tmp"
    rm -f "$tmp"
    return 0
  fi

  echo "ghost_api: ${method} ${path} failed (${http_code})" >&2
  cat "$tmp" >&2
  rm -f "$tmp"
  return 1
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  ghost_api_main "$@"
fi

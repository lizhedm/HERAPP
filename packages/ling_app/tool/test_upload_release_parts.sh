#!/usr/bin/env bash
set -euo pipefail

repo_root=$(git rev-parse --show-toplevel)
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
printf 'signed apk fixture' > "$fixture/app.apk"
export MOCK_STATE="$fixture/api_calls"
printf '0' > "$MOCK_STATE"

gh() {
  if [[ "$1 $2" == 'auth token' ]]; then
    printf 'test-token\n'
  elif [[ "$1 $2" == 'api repos/lizhedm/HERAPP/releases?per_page=100' ]]; then
    printf '42\n'
  elif [[ "$1 $2" == 'api repos/lizhedm/HERAPP/releases/42/assets?per_page=100' ]]; then
    local calls
    calls=$(<"$MOCK_STATE")
    calls=$((calls + 1))
    printf '%s' "$calls" > "$MOCK_STATE"
    if [[ "$calls" == 1 ]]; then
      printf 'transient EOF\n' >&2
      return 1
    fi
    if [[ "$calls" -gt 2 ]]; then
      printf 'app-release.part-000\n'
    fi
  else
    printf 'unexpected gh call: %s\n' "$*" >&2
    return 1
  fi
}

curl() {
  local previous='' output=''
  for argument in "$@"; do
    if [[ "$previous" == '--output' ]]; then output=$argument; fi
    previous=$argument
  done
  printf '{"name":"app-release.part-000","state":"uploaded","size":18}\n' > "$output"
  printf '201'
}

export -f gh curl
cd "$repo_root"
bash packages/ling_app/tool/upload_release_parts.sh v0.1.12 "$fixture/app.apk" > "$fixture/output"
[[ $(<"$MOCK_STATE") == 3 ]]
rg -q '全部 1 个分片已上传' "$fixture/output"

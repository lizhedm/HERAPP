#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "用法：$0 <v版本标签> <已签名APK路径>" >&2
  exit 2
fi

tag=$1
apk=$2
repo=lizhedm/HERAPP
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ -f "$apk" ]]
[[ "$(git remote get-url origin)" == "https://github.com/$repo.git" ]]

work=$(mktemp -d)
trap 'find "$work" -type f -delete; rmdir "$work"' EXIT
gh_api() {
  local response="$work/gh-response" attempt
  for attempt in 1 2 3 4 5; do
    if gh api "$@" > "$response"; then
      cat "$response"
      return 0
    fi
    if [[ "$attempt" != 5 ]]; then sleep 2; fi
  done
  return 1
}

release_id=$(gh_api "repos/$repo/releases?per_page=100" --paginate \
  --jq ".[] | select(.tag_name == \"$tag\") | .id" | head -1)
[[ -n "$release_id" ]]

split -b 524288 -d -a 3 "$apk" "$work/app-release.part-"
gh_api "repos/$repo/releases/$release_id/assets?per_page=100" --paginate \
  --jq '.[] | [.name, .state, .id, .size] | @tsv' > "$work/assets.tsv"
token=$(gh auth token)

for part in "$work"/app-release.part-*; do
  name=${part##*/}
  size=$(stat -f '%z' "$part")
  existing=$(awk -F '\t' -v name="$name" '$1 == name {print $2 " " $3 " " $4; exit}' "$work/assets.tsv")
  if [[ "$existing" == "uploaded "*" $size" ]]; then
    echo "已存在：$name"
    continue
  fi
  if [[ -n "$existing" ]]; then
    asset_id=$(awk '{print $2}' <<< "$existing")
    gh_api -X DELETE "repos/$repo/releases/assets/$asset_id" >/dev/null
  fi

  for attempt in 1 2 3 4 5; do
    url="https://uploads.github.com/repos/$repo/releases/$release_id/assets?name=$name"
    status=$(printf 'header = "Authorization: Bearer %s"\n' "$token" |
      curl --config - --silent --show-error --http1.1 --connect-timeout 15 --max-time 90 \
        --header 'Content-Type: application/octet-stream' --data-binary "@$part" \
        --output "$work/response.json" --write-out '%{http_code}' "$url") || status=000
    if [[ "$status" == 201 ]] && jq -e --arg name "$name" --argjson size "$size" \
      '.name == $name and .state == "uploaded" and .size == $size' \
      "$work/response.json" >/dev/null; then
      echo "已上传：$name"
      break
    fi
    asset_id=$(gh_api "repos/$repo/releases/$release_id/assets?per_page=100" --paginate \
      --jq ".[] | select(.name == \"$name\") | .id" | head -1)
    if [[ -n "$asset_id" ]]; then
      gh_api -X DELETE "repos/$repo/releases/assets/$asset_id" >/dev/null
    fi
    if [[ "$attempt" == 5 ]]; then
      echo "分片上传失败：$name (HTTP $status)" >&2
      exit 1
    fi
    sleep 2
  done
done

expected=$(find "$work" -type f -name 'app-release.part-*' | wc -l | tr -d ' ')
uploaded=$(gh_api "repos/$repo/releases/$release_id/assets?per_page=100" --paginate \
  --jq '.[] | select(.name | startswith("app-release.part-")) | select(.state == "uploaded") | .name' |
  wc -l | tr -d ' ')
[[ "$uploaded" == "$expected" ]]
echo "全部 $uploaded 个分片已上传。"
echo "expected_size=$(stat -f '%z' "$apk")"
echo "expected_sha256=$(shasum -a 256 "$apk" | awk '{print $1}')"

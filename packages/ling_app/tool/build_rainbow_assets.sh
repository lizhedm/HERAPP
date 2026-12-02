#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../../.." && pwd)"
source_dir="$repo_root/backend/images/card"
asset_dir="$repo_root/packages/ling_app/assets/weather"
work="$(mktemp -d)"
trap 'find "$work" -type f -delete; rmdir "$work"' EXIT

ffmpeg -v error -f lavfi -i color=c=black:s=1080x1080:r=31 \
  -i "$source_dir/1.png" \
  -filter_complex '[1:v]scale=1080:1080:flags=lanczos[fg];[0:v][fg]overlay=0:0:shortest=1,format=rgb24[out]' \
  -map '[out]' -frames:v 1 -y "$work/poster.png"

ffmpeg -v error -loop 1 -framerate 31 -i "$work/poster.png" \
  -i "$source_dir/1.mp4" \
  -filter_complex '[0:v]trim=duration=0.48,setpts=PTS-STARTPTS,fps=31,format=yuv420p[still];[1:v]fps=31,setpts=PTS-STARTPTS,format=yuv420p[original];[still][original]xfade=transition=fade:duration=0.32:offset=0.16,format=yuv420p[out]' \
  -map '[out]' -c:v libx264 -preset medium -crf 17 -pix_fmt yuv420p \
  -movflags +faststart -an -y "$asset_dir/rainbow.mp4"

ffmpeg -v error -i "$asset_dir/rainbow.mp4" \
  -vf reverse,setpts=PTS-STARTPTS -c:v libx264 -preset medium -crf 17 \
  -pix_fmt yuv420p -movflags +faststart -an -y "$asset_dir/rainbow-reverse.mp4"

ffmpeg -v error -i "$asset_dir/rainbow.mp4" -frames:v 1 -y "$asset_dir/rainbow.png"
ffmpeg -v error -i "$asset_dir/rainbow-reverse.mp4" -frames:v 1 -y "$asset_dir/rainbow-last.png"

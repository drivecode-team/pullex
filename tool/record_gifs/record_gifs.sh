#!/usr/bin/env bash
# Records the README GIFs in assets/gif from the scenes in
# record_gifs_test.dart. Pass scene names to record only those.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
flutter="${FLUTTER:-flutter}"
ffmpeg="${FFMPEG:-ffmpeg}"
frames="$root/build/record_gifs"
gifs="$root/assets/gif"
# Keep in sync with kFramesPerSecond in studio.dart.
fps=30

cd "$root"

test_args=(test --tags gif tool/record_gifs/record_gifs_test.dart)
if [ "$#" -eq 0 ]; then
  rm -rf "$frames"
  scenes=()
else
  scenes=("$@")
  pattern="$(IFS='|'; echo "${scenes[*]}")"
  test_args+=(--name "^(${pattern})\\b")
fi

"$flutter" "${test_args[@]}" < /dev/null

if [ "${#scenes[@]}" -eq 0 ]; then
  for dir in "$frames"/*/; do
    scenes+=("$(basename "$dir")")
  done
fi

mkdir -p "$gifs"
for scene in "${scenes[@]}"; do
  "$ffmpeg" -v error -y -framerate "$fps" -i "$frames/$scene/%04d.png" \
    -filter_complex "split[frames][source];[source]palettegen=max_colors=128:stats_mode=full[palette];[frames][palette]paletteuse=dither=none:diff_mode=rectangle" \
    -loop 0 "$gifs/$scene.gif"
  printf '%-28s %5d KB\n' "$scene.gif" "$(( $(wc -c < "$gifs/$scene.gif") / 1024 ))"
done

#!/bin/bash
# Maintainer recovery or optional FP32 comparison only. Builds and tests never invoke this.
set -euo pipefail
cd "$(dirname "$0")/.."
base=https://huggingface.co/peargentlabs/otter-chess/resolve/eb8dc98b551d2b0744ba45e98fac23cf1af8c629
case "${1:-fp16}" in
    fp16)
        name=model_fp16.onnx
        sha=d9067fafb23f13f12eb92683ca412eda6e6b8ea3b09f3fb9b504404871014536
        dir=Resources/Models ;;
    reference)
        name=model.safetensors
        sha=53dc65068c88e298de5abe3dfd93141ea1e3bf795961a686f239b5574804757d
        dir=.build/reference ;;
    *) echo "Usage: $0 [fp16|reference]" >&2; exit 2 ;;
esac
mkdir -p "$dir"
file="$dir/$name"
verify() { printf '%s  %s\n' "$sha" "$1" | shasum -a 256 -c -; }
if [[ -e "$file" ]]; then
    verify "$file" || { echo "Move the unexpected file aside before retrying." >&2; exit 1; }
    exit 0
fi
part=$(mktemp "$dir/.otter.XXXXXXXX")
trap 'rm -f "$part"' EXIT
curl -fLsS --proto '=https' --proto-redir '=https' --retry 2 --max-time 300 "$base/$name" -o "$part"
verify "$part"
# Link in the same directory; never replace a competing download.
ln "$part" "$file" || verify "$file"
echo "Verified $file"

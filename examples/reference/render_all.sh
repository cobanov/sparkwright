#!/usr/bin/env bash
# Renders contact sheets of the five reference effects with the render project.
# Usage: examples/reference/render_all.sh OUT_DIR [extra godot args]
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=${1:?usage: render_all.sh OUT_DIR}; shift || true
for e in $(python3 -c "import json;print(' '.join(json.load(open('examples/reference/reference.json'))))"); do
  args=$(python3 - "$e" <<'PY'
import json,sys
x=json.load(open('examples/reference/reference.json'))[sys.argv[1]]
out=[f"--{k} {v}" for k,v in x.items() if k != "vfx"]
print(' '.join(out))
PY
)
  godot --path render --fixed-fps 60 --resolution 320x180 "$@" -- \
    --effect "res://reference/$e.tscn" --out "$OUT/$e" --size 384x384 --label "$e (reference)" $args
done

#!/usr/bin/env bash
# Renders each reference effect twice, hand-built (.tscn) and from .vfx, and
# writes side-by-side sheets: OUT_DIR/<name>/compare.png.
# Usage: examples/fx/render_compare.sh OUT_DIR
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=${1:?usage: render_compare.sh OUT_DIR}
ROOT=$PWD
for e in hit_spark muzzle_flash explosion melee_slash projectile_trail; do
  args=$(python3 -c "import json,sys;x=json.load(open('examples/reference/reference.json'))[sys.argv[1]];print(' '.join(f'--{k} {v}' for k,v in x.items() if k != 'vfx'))" "$e")
  vargs=$(python3 -c "import json,sys;print(json.load(open('examples/reference/reference.json'))[sys.argv[1]].get('vfx',''))" "$e")
  godot --path render --fixed-fps 60 --resolution 320x180 -- --effect "res://reference/$e.tscn" \
    --out "$OUT/$e/ref" --size 384x384 --no-frames --label "$e (hand-built)" $args >/dev/null
  godot --path render --fixed-fps 60 --resolution 320x180 -- --effect "$ROOT/examples/fx/$e.vfx" \
    --out "$OUT/$e/vfx" --size 384x384 --no-frames --label "$e (.vfx)" $args $vargs >/dev/null
  ffmpeg -loglevel error -y -i "$OUT/$e/ref/sheet.png" -i "$OUT/$e/vfx/sheet.png" -filter_complex vstack "$OUT/$e/compare.png"
done

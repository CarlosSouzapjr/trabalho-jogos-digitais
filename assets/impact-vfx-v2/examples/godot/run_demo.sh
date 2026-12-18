#!/bin/sh
# Copies the pack into pack/, imports it, renders every frame through Godot and
# plays every animation, then checks both against the pack's own files.
# --headless uses a dummy renderer that cannot read pixels back, so the render
# runs with OpenGL in a window placed off-screen. Timing runs headless with
# --fixed-fps 1000, so one engine tick is exactly 1 ms.
# Pass --perturb to run the negative control instead (both checks must fail).
set -e
cd "$(dirname "$0")"
GODOT=${GODOT:-/opt/homebrew/bin/godot}
PY=${PY:-python3}
if [ -f ../../atlas.json ]; then SRC=../..; else SRC=../../release/impact-vfx-v2; fi
rm -rf pack && mkdir pack
cp -R "$SRC/atlas.json" "$SRC/sheets" "$SRC/frames" pack/
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
$PY compare.py layout
P=""; SUF=""
if [ "$1" = "--perturb" ]; then P="--perturb"; SUF="-perturbed"; fi
"$GODOT" --path . --position -4000,-4000 --rendering-driver opengl3 -- $P 2>&1 | grep -E '^(saved|ERROR|SCRIPT)' || true
"$GODOT" --headless --path . --fixed-fps 1000 -- --timing $P 2>&1 | grep -E '^(saved|ERROR|SCRIPT)' || true
st=0
$PY compare.py pixels "render$SUF-1x.png" || st=1
$PY compare.py timing "timing$SUF.json" || st=1
exit $st

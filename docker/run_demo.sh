#!/bin/bash
# Headless Map2DFusion demo: fuse the phantom3-village-kfs keyframes with the
# multi-band CPU mosaicer (Map2D.Type=3, the paper's method) and save the mosaic.
#   Win3D.Enable=0  -> no Qt window
#   ShouldStop=1    -> skip the "wait for GUI" loop in main.cpp's headless branch
# Extra Svar arguments (Key=Value) given to this script are appended.
set -u
DATA=${DATA:-/data/phantom3-village-kfs}
OUT=${OUT:-/out}
mkdir -p "$OUT"
rm -f "$OUT/result.png"
NFRAMES=$(wc -l < "$DATA/trajectory.txt")
cd /opt/Map2DFusion
echo "[demo] Map2DFusion on $DATA ($NFRAMES keyframes), CPU multi-band fusion"
START=$(date +%s%N)
./Map2DFusion DataPath="$DATA" Win3D.Enable=0 ShouldStop=1 Map2D.Type=3 \
    Map.File2Save="$OUT/result.png" "$@" 2>&1 | tee "$OUT/map2dfusion.log"
RC=${PIPESTATUS[0]}
END=$(date +%s%N)
ELAPSED=$(( (END - START) / 1000000 ))
echo "[demo] exit code $RC, wall time ${ELAPSED} ms"
RES=$(grep -o 'Resolution:\[[0-9]* [0-9]*\]' "$OUT/map2dfusion.log" | tail -1)
if [ -s "$OUT/result.png" ] && [ -n "$RES" ]; then
    echo "[demo] mosaic $OUT/result.png $RES, $(stat -c %s "$OUT/result.png") bytes"
    echo "[demo] RESULT: PASS"
    exit 0
fi
echo "[demo] RESULT: FAIL"
exit 1

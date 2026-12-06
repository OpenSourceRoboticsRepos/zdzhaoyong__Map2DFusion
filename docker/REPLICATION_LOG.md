---
venue: IROS
year: 2016
repo: zdzhaoyong__Map2DFusion
url: https://github.com/zdzhaoyong/Map2DFusion
commit: cd7d2d2
paper: "Map2DFusion: Real-time incremental UAV image mosaicing based on monocular SLAM"
languages: C++ (Qt4, OpenGL, OpenCV 2.4; optional CUDA)
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh
base_image: ubuntu:14.04
gpu_required: optional
data: downloaded phantom3-village-kfs sample (git clone at build time, ~250 MB download / 505 MB checkout, 406 keyframes 1920x1080 + SLAM poses)
demo: headless multi-band CPU fusion (Map2D.Type=3, the paper's method) of all 406 phantom3-village keyframes into an orthomosaic PNG
run_command: docker build --progress=plain -t osrr/zdzhaoyong__map2dfusion:demo . && docker run --rm --name osrr_map2dfusion -v /tmp/m2d_out:/out osrr/zdzhaoyong__map2dfusion:demo
result: success
result_detail: "phantom3-village-kfs: 406/406 frames fused (renderFrame mean 23.2 ms), mosaic 3584x3328 px at 0.318 m/px, area 1.03 km2, trajectory 7.67 km, visually seamless; 14.2 s wall (load ~6.3)"
fixes: Ubuntu 14.04 instead of 16.04 (xenial libqglviewer is Qt5 -> Qt4/Qt5 clash abort at startup); make -j3 override of hard-coded -j8; -march=native replaced by -msse4.2 inside the image; headless run needs Win3D.Enable=0 ShouldStop=1 (else main.cpp waits forever)
image_size: 1.23 GB
build_minutes: 8.5
work_minutes: 30
date: "2026-12-06"
---

## Summary

Map2DFusion builds unchanged from its GNU Makefiles on Ubuntu 14.04 (the README's tested
platform) and the paper's multi-band CPU mosaicing runs headless on the authors' sample sequence,
fusing all 406 keyframes into a 3584x3328 orthomosaic in ~14 s on CPU. The output image was
inspected: a seamless village mosaic with no visible misalignment or seams. The GPU path
(Map2D.Type=2, CUDA) was not built (GPU down on the host; also optional upstream).

## Repository

- Plain Makefile project; `make` builds the bundled PIL library (pi_base, pi_lua, pi_hardware,
  pi_gui), lua 5.1.5 and opmapcontrol, then `./Map2DFusion` in `src/`.
- Dependencies: Qt4 (+QtDeclarative/OpenGL), libQGLViewer (Qt4), OpenCV 2.4, GLEW, GLUT, Boost.
- Input: keyframes + poses from an external monocular SLAM (the SLAM is not in the repo); sample
  sequence in a separate repo `zdzhaoyong/phantom3-village-kfs` (config.cfg with camera, plane,
  GPS origin; trajectory.txt; rgb/*.jpg).
- Map types: 1 CPU simple, 2 GPU (CUDA), 3 multi-band CPU (default in Default.cfg), 4 render.

## Steps

1. Read README, Makefiles, `src/main.cpp`. Found the headless branch (`Win3D.Enable=0`) blocks in
   `while(!needStop) sleep(20);` on Svar `ShouldStop`; passing `ShouldStop=1` on the command line
   skips it, then frames are auto-fed, and the `TestSystem` destructor saves `Map.File2Save`.
   So the upstream binary can be used unchanged headless.
2. First Dockerfile on `ubuntu:16.04` (Qt4 + OpenCV 2.4.9 available). Build OK (~9.5 min, load
   ~7-11), but the demo aborted immediately:
   `*** Error in './Map2DFusion': realloc(): invalid pointer ... libQt5Core.so.5(_Z21qRegisterResourceDataiPKhS0_S0_...)`
   -> xenial's `libqglviewer-dev` is built against Qt5, so Qt4 and Qt5 load into one process.
3. Switched to `ubuntu:14.04` (trusty archive still online), where libQGLViewer 2.5 is Qt4-based.
   Build succeeded first time (apt 125 s, data clone 313 s, compile 44 s with -j3).
   Removed the failed 16.04 image (by ID).
4. Demo run: PASS (see below). Inspected a downscaled result.png: coherent mosaic of the whole
   flight area (fields, roads, houses, river), no visible seams.

Build-time adaptations (all inside the Dockerfile, upstream files untouched): `make MAKE="make -j3"`
(top Makefile exports `make -j8`), `sed -march=native -> -msse4.2` on the in-image copy of
`scripts/LIBS_CONFIG.linux` / `PIL/scripts/LIBS_CONFIG.linux` for portability.

## Result

```
[demo] Map2DFusion on /data/phantom3-village-kfs (406 keyframes), CPU multi-band fusion
libdc1394 error: Failed to initialize libdc1394
Parsing file: ./Default.cfg ....
Act=TestMap2D
Loaded 20 frames.
Box:Min:0.543482 173.865 192.018,Max:9.90754 293.153 193.911
Auto resolution from max height 193.911m.
Map2D.Resolution=0.317888
Resolution:[3584 3328],_lengthPixel:0.317888,Area:1.03312e+06
TrajectoryLength:7669.34
------------------------------------  Timer report ------------------------------------
           FUNCTION                       #CALLS  MIN.T  MEAN.T  MAX.T  TOTAL
MultiBandMap2DCPU::Apply                   406  217.0us   2.2ms   4.6ms 902.0ms
MultiBandMap2DCPU::renderFrame             406   10.0ms  23.2ms  46.9ms   9.4 s
MultiBandMap2DCPU::spreadMap                 9    6.0us  10.3us  15.0us  92.3us
obtainFrame                                406    8.6ms  11.0ms  62.9ms   4.5 s
[demo] exit code 0, wall time 14166 ms
[demo] mosaic /out/result.png Resolution:[3584 3328], 14388723 bytes
[demo] RESULT: PASS
```
Host load during the run (uptime): 6.12 -> 6.33 (other replications running in parallel).
Per-frame fusion time 23 ms mean (~43 fps) on CPU is consistent with the paper's real-time claim.
Frame feeding is throttled by `Video.fps=30` in Default.cfg, so wall time ~ 406/30 s.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/zdzhaoyong__Map2DFusion.git
cd zdzhaoyong__Map2DFusion
docker build --progress=plain -t osrr/zdzhaoyong__map2dfusion:demo .
docker run --rm --name osrr_map2dfusion -v /tmp/m2d_out:/out osrr/zdzhaoyong__map2dfusion:demo
# -> /tmp/m2d_out/result.png, /tmp/m2d_out/map2dfusion.log
# extra Svar args are passed through, e.g. Map2D.Type=1 (simple CPU blending)
docker run --rm --name osrr_map2dfusion -v /tmp/m2d_out:/out osrr/zdzhaoyong__map2dfusion:demo /opt/run_demo.sh Map2D.Type=1
```

## Limitations / notes

- The monocular SLAM that produces the poses is not part of the repository; the demo uses the
  authors' precomputed keyframe poses (as the README does).
- GUI (Qt4/QGLViewer 3D view, OPMap online-map overlay "Fuse2Google") is built but not exercised
  (headless run); it would need an X server and internet tiles.
- CUDA path (Map2DGPU) not built/tested; GPU is optional upstream and was down on the host.
- `libdc1394 error: Failed to initialize libdc1394` is harmless (no FireWire in container).
- Build uses -msse4.2 instead of -march=native; numerical results could differ marginally from a
  native build.
- Logs: /data/ecervera/replication_scratch/zdzhaoyong__Map2DFusion/{build.log (16.04 attempt), build2.log, run.log, out/}.

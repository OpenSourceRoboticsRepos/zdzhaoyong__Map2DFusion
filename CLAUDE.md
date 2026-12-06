# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Map2DFusion (IROS 2016, Bu/Zhao/Wan/Liu): real-time incremental UAV image mosaicing. Given
keyframe images and their camera poses from a monocular SLAM system (the SLAM itself is NOT in
this repo; poses are supplied in `trajectory.txt`), it projects each frame onto a ground plane,
splits the map into 256x256-pixel tiles (`ELE_PIXELS`) and fuses frames per tile with a weighted
multi-band (Laplacian pyramid) blend, producing an orthomosaic incrementally. Optional overlay on
an online map (opmapcontrol "Fuse2Google") when `GPS.Origin` is given.

Stack: plain GNU Makefiles, C++03-era code, Qt4 (+QtDeclarative, QtOpenGL), libQGLViewer (Qt4),
OpenCV 2.4 (`cv::detail` stitching blenders), GLEW/GLUT, optional CUDA. Tested upstream on
Ubuntu 14.04; the Docker image uses Ubuntu 14.04 (16.04 only ships a Qt5 libQGLViewer, which clashes with Qt4).

## Build

```bash
make            # top Makefile: lua, opmapcontrol, PIL libs (pi_base, pi_lua, pi_hardware, pi_gui), then src/
```
- Libraries go to `libs/`, objects to `build/`, binary `./Map2DFusion` in the repo root
  (rpath `.:../libs:./libs`, so run it from the repo root).
- Flags/modules live in `scripts/LIBS_CONFIG.linux` (MODULES += ... in each `config.mk` selects
  `<MODULE>_CFLAGS/_LDFLAGS`); generic rules in `scripts/Makefile.linux`.
- CUDA (`Map2DGPU`, `UtilGPU.cu`) is compiled only if `CUDA_PATH` is defined.
- Top Makefile exports `MAKE = make -j8`; override with `make MAKE="make -j3"`.

## Run

```bash
./Map2DFusion DataPath=<seq>                     # GUI (Qt window, 3D view + map widget)
./Map2DFusion DataPath=<seq> Win3D.Enable=0 ShouldStop=1   # headless; saves mosaic on exit
```
All parameters are Svar `Key=Value` arguments; defaults in `Default.cfg` (Map2D.Type=3,
Map.File2Save=$(DataPath)/result.png, Video.fps=30, PrepareFrameNum=20 ...), plus
`<seq>/config.cfg` (Camera.Paraments w h fx fy cx cy, Plane, GPS.Origin).
Dataset layout: `<seq>/rgb/<name>.jpg`, `<seq>/trajectory.txt` (`name tx ty tz qx qy qz qw` per line),
`<seq>/config.cfg`. Sample: https://github.com/zdzhaoyong/phantom3-village-kfs (406 keyframes).

`ShouldStop=1` is needed headless because `main.cpp` waits on `ShouldStop` when no window exists.

## Architecture

- `src/main.cpp` - `TestSystem`: reads frames + poses, `Map2D::create(type)`, `prepare(plane,
  camera, first N frames)`, then feeds frames (throttled to `Video.fps`, queue < 2); destructor
  calls `map->save(Map.File2Save)`.
- `src/Map2D.{h,cpp}` - abstract interface + factory: 1 `Map2DCPU` (simple weighted), 2
  `Map2DGPU` (CUDA, falls back to CPU), 3 `MultiBandMap2DCPU` (paper method), 4 `Map2DRender`.
- `src/MultiBandMap2DCPU.*` - tile grid, per-tile Laplacian pyramids + weights, worker thread
  `run()` -> `renderFrame()`, `spreadMap()` grows the grid, `save()` restores the full pyramid.
- `src/MainWindow.*`, `src/Map2DItem.*` - Qt GUI, OPMap overlay.
- `PIL/` - authors' "PI Library": Svar config system, SE3/SO3 types, threads, timers, Qt/GL GUI
  (`Win3D` on QGLViewer); `PIL/Thirdparty` vendors lua, opmapcontrol, eigen3, TooN, g2o etc.
  (only lua and opmapcontrol are built).

## Docker (replication)

- `Dockerfile` (root): Ubuntu 14.04, apt deps, clones the phantom3-village-kfs sample to
  `/data/phantom3-village-kfs`, builds with `-j3`, replaces `-march=native` with `-msse4.2`
  inside the image only.
- `docker/run_demo.sh` (default CMD): headless multi-band CPU fusion of the sample, writes
  `/out/result.png` + `/out/map2dfusion.log`, prints `[demo] RESULT: PASS|FAIL`.

```bash
docker build --progress=plain -t osrr/zdzhaoyong__map2dfusion:demo .
docker run --rm --name osrr_map2dfusion -v /tmp/m2d_out:/out osrr/zdzhaoyong__map2dfusion:demo
```

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/zdzhaoyong__map2dfusion:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/zdzhaoyong__map2dfusion:demo osrr/zdzhaoyong__map2dfusion:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).

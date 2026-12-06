# Map2DFusion (IROS 2016) - real-time incremental UAV image mosaicing, CPU build.
#
# Build (from the repository root):
#   docker build --progress=plain -t osrr/zdzhaoyong__map2dfusion:demo .
# Run the headless demo (multi-band CPU fusion of the phantom3-village-kfs sample,
# 406 keyframes from a DJI Phantom 3 + poses from the authors' monocular SLAM):
#   docker run --rm --name osrr_map2dfusion -v /tmp/m2d_out:/out osrr/zdzhaoyong__map2dfusion:demo
# The mosaic is written to /out/result.png and the script prints "[demo] RESULT: PASS|FAIL".
# GUI (Qt4/QGLViewer) is also built; with an X server:
#   docker run --rm -it -e DISPLAY=$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix \
#     osrr/zdzhaoyong__map2dfusion:demo ./Map2DFusion DataPath=/data/phantom3-village-kfs
#
# Ubuntu 14.04 (the README's tested platform) is used because the code needs Qt4
# (+QtDeclarative), libQGLViewer built against Qt4 and OpenCV 2.4. Ubuntu 16.04 was tried first:
# it builds, but its libqglviewer-dev is Qt5-based, so Qt4 and Qt5 get loaded together and the
# binary aborts at startup (realloc(): invalid pointer in qRegisterResourceData).
# CUDA (Map2D.Type=2) is not built: CUDA_PATH is left undefined, so the CPU paths are used.
FROM ubuntu:14.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential pkg-config git ca-certificates \
        libopencv-dev libqt4-dev libqt4-opengl-dev libqglviewer-dev libqt4-declarative \
        libboost-all-dev libglew-dev freeglut3-dev libgl1-mesa-dev libglu1-mesa-dev \
    && rm -rf /var/lib/apt/lists/*

# Sample sequence referenced in the README (~250 MB download, 406 keyframes, jpg + trajectory.txt)
RUN git clone --depth 1 https://github.com/zdzhaoyong/phantom3-village-kfs /data/phantom3-village-kfs \
    && rm -rf /data/phantom3-village-kfs/.git

COPY . /opt/Map2DFusion
WORKDIR /opt/Map2DFusion
ARG JOBS=3
# Top Makefile hard-codes "make -j8"; override it. -march=native (scripts/LIBS_CONFIG.linux)
# is replaced by a portable x86-64 baseline so the image runs on other hosts.
RUN rm -rf build libs Map2DFusion && mkdir -p libs \
    && sed -i 's/-march=native/-msse4.2/' scripts/LIBS_CONFIG.linux PIL/scripts/LIBS_CONFIG.linux 2>/dev/null; \
    make MAKE="make -j${JOBS}" 2>&1 | tail -n 40 && test -x Map2DFusion

COPY docker/run_demo.sh /opt/run_demo.sh
CMD ["/bin/bash", "/opt/run_demo.sh"]

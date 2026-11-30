#!/bin/bash
# gex's guest GL driver for Debian's arm64 programs (which gex translates):
# guest/gl/build.sh's glibc aarch64 build, one object under each soname, as
# gex-gl for arm64. It is the twin of gex-gl for musl-linux-wasm32
# (gl-provider.sh): the same name and version, Multi-Arch: same, so the two
# install side by side. Debian's arm64 libGL and friends (libglvnd, with
# Mesa's GLX behind it) would find no GLX on gex's X server and hand back
# NULL from glXGetProcAddress; this forwards GL, GLX and EGL to the page's
# Mesa over /dev/gex-gl, as the wasm32 one does. It Provides and Conflicts
# with Debian's names, so apt keeps it and never installs those beside it.
#
#   debian/cross/gl-provider-arm64.sh GEX_SRC WORK     (AARCH64_CC: a glibc aarch64 C compiler;
#                                                       DEB_CACHE: .deb cache, for gbm.h)
#
# Writes WORK/debs/gex-gl_VERSION_arm64.deb.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(realpath "${1:?GEX_SRC}"); W=$(realpath -m "${2:?WORK}")
VER=1.0~gex2  # gl-provider.sh's: a Multi-Arch: same pair has one version
MA=aarch64-linux-gnu
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
CC=${AARCH64_CC:-}
if [ -z "$CC" ]; then
    # zig's clang targets glibc 2.36 and older (trixie has 2.41)
    zig=$(command -v zig || echo "$HOME/toolchains/zig/zig")
    [ -x "$zig" ] || { echo "gl-provider-arm64: no AARCH64_CC and no zig" >&2; exit 1; }
    printf '#!/bin/sh\nexec %s cc -target aarch64-linux-gnu.2.36 "$@"\n' "$zig" > "$T/cc"
    chmod +x "$T/cc"; CC=$T/cc
fi
GEX_CC=$CC sh "$SRC/guest/gl/build.sh" "$T/out" >/dev/null
L=$T/lib/usr/lib/$MA
mkdir -p "$L" "$T/lib/DEBIAN" "$W/debs"
# one object, the other sonames links to it (a copy each would be 2 MB
# more apiece on the guest's disk)
cp "$T/out/libGL.so.1" "$L/libGL.so.1"
for so in libGLX.so.0 libEGL.so.1 libGLESv2.so.2 libOpenGL.so.0 libGLESv1_CM.so.1; do
    ln -s libGL.so.1 "$L/$so"
done
# GBM, as gl-provider.sh's: every function of gbm.h (Debian's libgbm-dev,
# amd64: the header is the same everywhere), none with a device behind it
# (gbm_create_device answers NULL). An arm64 program that links libgbm1
# (SDL 2, Chromium) gets this, not Debian's Mesa with LLVM behind it.
CACHE=${DEB_CACHE:-$W/deb}
python3 -I - "$HERE/.." "$CACHE" "$T/hdr" <<'PY'
import subprocess, sys
sys.path.insert(0, sys.argv[1])
import debfetch
pkgs, _ = debfetch.packages(sys.argv[2], 'trixie', 'amd64')
subprocess.run(['dpkg-deb', '-x', debfetch.fetch(sys.argv[2], pkgs['libgbm-dev']), sys.argv[3]], check=True)
PY
python3 -I "$HERE/gbm-stub.py" "$T/hdr/usr/include/gbm.h" "$T/gbm.c"
"$CC" -shared -fPIC -O2 -std=c23 -I"$T/hdr/usr/include" -o "$L/libgbm.so.1" -Wl,-soname,libgbm.so.1 "$T/gbm.c"
names="libgl1, libglx0, libegl1, libgles2, libgles1, libopengl0, libglvnd0, libglx-mesa0, libegl-mesa0, libgbm1"
cat > "$T/lib/DEBIAN/control" <<EOF
Package: gex-gl
Version: $VER
Architecture: arm64
Multi-Arch: same
Maintainer: debdemo
Provides: $(echo "$names" | sed 's/, */ (= 99), /g; s/$/ (= 99)/')
Conflicts: $names
Replaces: $names
Section: libs
Priority: optional
Description: OpenGL, GLX, EGL and GBM for gex (the guest GL driver, arm64)
 gex's guest GL driver for translated arm64 programs, forwarding GL, GLX
 and EGL to the page's Mesa. GBM has no device behind it.
EOF
(cd "$T/lib" && find . -path ./DEBIAN -prune -o -type f -print | sed 's#^\./##' | LC_ALL=C sort | xargs -r md5sum > DEBIAN/md5sums)
dpkg-deb --root-owner-group -b "$T/lib" "$W/debs/gex-gl_${VER}_arm64.deb" >/dev/null
echo "$W/debs/gex-gl_${VER}_arm64.deb"

#!/bin/bash
# The target's Vulkan driver: gex's guest Vulkan ICD (gex's guest/vk, which
# forwards Vulkan to the page's vick over /dev/gex-gl), as gex-vulkan for
# musl-linux-wasm32 (built with gexcc) and for arm64 (built with zig's clang
# for glibc, for Debian's translated arm64 programs). The two are twins:
# the same name and version, Multi-Arch: same, and one ICD manifest,
# /usr/share/vulkan/icd.d/gex_icd.json, byte for byte the same in both, that
# names the library without a path, so each architecture's loader
# (Debian's libvulkan1) opens its own. They Provide and Conflict with
# mesa-vulkan-drivers, so apt never installs lavapipe beside them.
#
#   debian/cross/vk-provider.sh GEX_SRC GEXCC_PREFIX WORK     (AARCH64_CC: a glibc aarch64 C compiler)
#
# Writes WORK/debs/gex-vulkan_VERSION_musl-linux-wasm32.deb and
# WORK/debs/gex-vulkan_VERSION_arm64.deb.
set -eu
SRC=$(realpath "${1:?GEX_SRC}"); P=$(realpath "${2:?GEXCC_PREFIX}"); W=$(realpath -m "${3:?WORK}")
VER=1.0~gex1
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$W/debs"
CC=${AARCH64_CC:-}
if [ -z "$CC" ]; then
    zig=$(command -v zig || echo "$HOME/toolchains/zig/zig")
    [ -x "$zig" ] || { echo "vk-provider: no AARCH64_CC and no zig" >&2; exit 1; }
    printf '#!/bin/sh\nexec %s cc -target aarch64-linux-gnu.2.36 "$@"\n' "$zig" > "$T/cc"
    chmod +x "$T/cc"; CC=$T/cc
fi
GEXCC_SHARED=1 GEX_CC="$P/bin/gexcc" sh "$SRC/guest/vk/build.sh" "$T/out-wasm32" >/dev/null
GEX_CC=$CC sh "$SRC/guest/vk/build.sh" "$T/out-arm64" >/dev/null
cmp -s "$T/out-wasm32/gex_icd.json" "$T/out-arm64/gex_icd.json" || { echo "vk-provider: the twins' manifests differ" >&2; exit 1; }
names="mesa-vulkan-drivers"
for arch in musl-linux-wasm32 arm64; do
    case $arch in musl-linux-wasm32) MA=wasm32-linux-musl O=$T/out-wasm32 ;; arm64) MA=aarch64-linux-gnu O=$T/out-arm64 ;; esac
    R=$T/$arch
    mkdir -p "$R/DEBIAN" "$R/usr/lib/$MA" "$R/usr/share/vulkan/icd.d"
    cp "$O/libvulkan_gex.so" "$R/usr/lib/$MA/"
    cp "$O/gex_icd.json" "$R/usr/share/vulkan/icd.d/gex_icd.json"
    cat > "$R/DEBIAN/control" <<CTL
Package: gex-vulkan
Version: $VER
Architecture: $arch
Multi-Arch: same
Maintainer: debdemo
Provides: vulkan-icd, $names (= 99)
Conflicts: $names
Replaces: $names
Section: libs
Priority: optional
Description: Vulkan driver for gex (the guest Vulkan ICD)
 gex's guest Vulkan driver, forwarding Vulkan to the page's vick (Mesa's
 wink Vulkan driver, on WebGPU). Vulkan 1.2 with WSI for Wayland, xcb and
 Xlib windows.
CTL
    (cd "$R" && find . -path ./DEBIAN -prune -o -type f -print | sed 's#^\./##' | LC_ALL=C sort | xargs -r md5sum > DEBIAN/md5sums)
    dpkg-deb --root-owner-group -b "$R" "$W/debs/gex-vulkan_${VER}_$arch.deb" >/dev/null
    echo "$W/debs/gex-vulkan_${VER}_$arch.deb"
done

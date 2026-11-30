#!/bin/sh
# The slim image's apt, set to install anything asked of it whatever it
# costs the packages already there (ours, wasm32, among them): what the
# overlay cannot say as files (build-wasm32.sh runs this on the tree, after
# the overlay).
#
#   slim/apt-anyway.sh TREE
#
# - Ours are not held: an install that needs Debian's arm64 build of one
#   in its place gets it.
# - Ours are preferred (our repository at 900, Debian's at 500) but not
#   imposed (1001 would downgrade to them), and no arm64 build of one of
#   our tools is refused (the KDE image's -1).
# The rest is the overlay's: etc/gex/apt-anyway and etc/gex/arm64-
# interpreters (usr/lib/gex/all-foreign reads them), a no-op ldconfig, and
# apt.conf.d/90gex-anyway. The fail-safe maintainer scripts, apt-heal and
# no py3compile are every image's (debian/apt-hooks.sh).
set -eu
T=${1:?TREE}
sed -i 's/^Status: hold ok installed$/Status: install ok installed/' "$T/var/lib/dpkg/status"
cat > "$T/etc/apt/preferences.d/gex-native" <<'PIN'
# Our packages (o=gex) before Debian's, but not at any cost: an install
# that needs Debian's arm64 build of one of ours in its place gets it
# (slim/apt-anyway.sh)
Package: *
Pin: release o=gex
Pin-Priority: 900
PIN
# the twins' pins are all-foreign's to write, at Debian's newest version
# where that is the later (it rewrites them after each apt update)
# The one exception: gex's GL driver for arm64 (gex-gl, arm64) is never
# replaced. Debian's arm64 libgl1, libegl1 and the rest it provides would
# find no GLX on gex's X server; with them refused an arm64 program's
# dependency on them is met by gex-gl.
gl=$(awk -v RS= '/^Package: gex-gl\n/ && /\nArchitecture: arm64\n/' "$T/var/lib/dpkg/status" |
    sed -n 's/^Provides: //p' | tr ',' '\n' | awk 'NF {printf "%s%s:arm64", s, $1; s=" "}')
if [ -n "$gl" ]; then
    printf '%s\n' "# gex-gl for arm64 stands in for these: Debian's are never installed" \
        "# (slim/apt-anyway.sh)" "Package: $gl" 'Pin: release *' 'Pin-Priority: -1' \
        > "$T/etc/apt/preferences.d/gex-gl"
fi

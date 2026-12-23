#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
OUT="$PWD/dist"; mkdir -p "$OUT"
B="$(mktemp -d)"; cp packaging/PKGBUILD "$B/"
( cd "$B" && SNAPDOCK_TAG="${SNAPDOCK_TAG:-}" SNAPDOCK_SRC="$OLDPWD" PKGDEST="$OUT" BUILDDIR="$B/b" makepkg -f --nodeps --skipinteg )
rm -rf "$B"; sha256sum "$OUT"/snapdock-*.pkg.tar.* | tee "$OUT/SHA256SUMS"

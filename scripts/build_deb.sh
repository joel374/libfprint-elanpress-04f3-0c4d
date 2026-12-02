#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/work"
DIST_DIR="$ROOT_DIR/dist"
PATCH_FILE="$ROOT_DIR/patches/ubuntu-24.04-1.94.7+tod1/elanpress-04f3-0c4d.patch"
PARENT_BUILD_DIR="$(dirname "$ROOT_DIR")"

DO_INSTALL=0
if [[ "${1:-}" == "--install" ]]; then
  DO_INSTALL=1
fi

mkdir -p "$WORK_DIR" "$DIST_DIR"
rm -rf "$WORK_DIR/src"
mkdir -p "$WORK_DIR/src"

echo "[1/5] Preparing Ubuntu 24.04 libfprint source..."
ORIG_TAR=$(ls "$PARENT_BUILD_DIR"/libfprint_1.94.7+tod1.orig.tar.* 2>/dev/null | head -n1 || true)
DEBIAN_TAR=$(ls "$PARENT_BUILD_DIR"/libfprint_1.94.7+tod1-*.debian.tar.* 2>/dev/null | head -n1 || true)

if [[ -n "$ORIG_TAR" && -n "$DEBIAN_TAR" ]]; then
  echo "  Using cached tarballs in $PARENT_BUILD_DIR"
  tar -xf "$ORIG_TAR" -C "$WORK_DIR/src" --strip-components=1
  tar -xf "$DEBIAN_TAR" -C "$WORK_DIR/src"
else
  echo "  Fetching source package via apt-get source..."
  (
    cd "$WORK_DIR"
    apt-get source --download-only libfprint
    ORIG_TAR=$(ls libfprint_*.orig.tar.* | head -n1)
    DEBIAN_TAR=$(ls libfprint_*.debian.tar.* | head -n1)
    tar -xf "$ORIG_TAR" -C "$WORK_DIR/src" --strip-components=1
    tar -xf "$DEBIAN_TAR" -C "$WORK_DIR/src"
  )
fi

SRC="$WORK_DIR/src"

echo "[2/5] Applying Ubuntu patches + elanpress (04f3:0c4d) patch..."
pushd "$SRC" >/dev/null
while IFS= read -r p || [[ -n "$p" ]]; do
  p="${p%%#*}"
  p="$(echo "$p" | xargs)"
  [[ -z "$p" ]] && continue
  patch -p1 --batch --quiet -i "debian/patches/$p"
done < debian/patches/series

cp "$PATCH_FILE" debian/patches/elanpress-04f3-0c4d.patch
echo "elanpress-04f3-0c4d.patch" >> debian/patches/series
patch -p1 --batch --quiet -i debian/patches/elanpress-04f3-0c4d.patch

BASE_VER=$(dpkg-parsechangelog -S Version)
NEW_VER="${BASE_VER}+elanpress1"
DATE_RFC2822=$(date -R)
TMP_CL=$(mktemp)
cat > "$TMP_CL" <<EOF
libfprint (${NEW_VER}) noble; urgency=medium

  * Backport elanpress SIFT driver from filip-rs/libfprint (MR !654) and add
    ELAN 04f3:0c4d support (Lenovo IdeaPad 5 14ITL05, 150x52 press sensor).
  * Remove overlapping press PIDs (0c4d, 0c4f, 0c63, 0c6e) from elan driver.
  * Add g_cancellable_is_cancelled guard in elanpress capture_run_state.

 -- Local Maintainer <noreply@localhost>  ${DATE_RFC2822}

EOF
cat debian/changelog >> "$TMP_CL"
mv "$TMP_CL" debian/changelog

echo "[3/5] Checking Debian build dependencies..."
# Note: -B skips Build-Depends-Indep (gtk-doc-tools, libglib2.0-doc, libgusb-doc)
if ! dpkg-checkbuilddeps -B 2>/dev/null; then
  echo "  Installing missing Debian build dependencies..."
  sudo apt-get update
  sudo apt-get install -y \
    debhelper dpkg-dev fakeroot \
    gobject-introspection gir1.2-gobject-2.0-dev gir1.2-gio-2.0-dev gtk-doc-tools \
    libcairo2-dev libgirepository1.0-dev libglib2.0-dev libgudev-1.0-dev \
    libgusb-dev libnss3-dev libpixman-1-dev meson python3-cairo python3-gi \
    systemd-dev umockdev
fi

echo "[4/5] Building .deb packages (${NEW_VER})..."
# Avoid host TOD module collision in fp-context/fp-device unit tests
export FP_TOD_DRIVERS_DIR=/nonexistent
dpkg-buildpackage -B -uc -us
popd >/dev/null

echo "[5/5] Collecting .deb packages into $DIST_DIR..."
rm -f "$DIST_DIR"/*.deb "$DIST_DIR"/*.ddeb "$DIST_DIR"/*.changes "$DIST_DIR"/*.buildinfo
mv "$WORK_DIR"/*.deb "$DIST_DIR"/ 2>/dev/null || true
mv "$WORK_DIR"/*.ddeb "$DIST_DIR"/ 2>/dev/null || true
mv "$WORK_DIR"/*.changes "$DIST_DIR"/ 2>/dev/null || true
mv "$WORK_DIR"/*.buildinfo "$DIST_DIR"/ 2>/dev/null || true

ls -lh "$DIST_DIR"/*.deb

if [[ "$DO_INSTALL" -eq 1 ]]; then
  echo ""
  echo "Installing built .deb packages and placing apt hold..."
  exec "$ROOT_DIR/scripts/install_hold.sh"
else
  echo ""
  echo "Build complete! To install and hold against apt upgrades, run:"
  echo "  $ROOT_DIR/scripts/install_hold.sh"
fi

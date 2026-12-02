#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"

LIB_DEB=$(ls "$DIST_DIR"/libfprint-2-2_*_amd64.deb 2>/dev/null | head -n1 || true)
TOD_DEB=$(ls "$DIST_DIR"/libfprint-2-tod1_*_amd64.deb 2>/dev/null | head -n1 || true)

if [[ -z "$LIB_DEB" || -z "$TOD_DEB" ]]; then
  echo "ERROR: Could not find libfprint-2-2 / libfprint-2-tod1 .deb files in $DIST_DIR"
  echo "Run ./scripts/build_deb.sh first or place the release .deb files in dist/."
  exit 1
fi

DEBS=("$LIB_DEB" "$TOD_DEB")

# Upgrade dev/gir packages too if already installed on the system
if dpkg-query -W -f="${Status}" libfprint-2-dev 2>/dev/null | grep -q "install ok installed"; then
  DEV_DEB=$(ls "$DIST_DIR"/libfprint-2-dev_*_amd64.deb 2>/dev/null | head -n1 || true)
  [[ -n "$DEV_DEB" ]] && DEBS+=("$DEV_DEB")
fi
if dpkg-query -W -f="${Status}" gir1.2-fprint-2.0 2>/dev/null | grep -q "install ok installed"; then
  GIR_DEB=$(ls "$DIST_DIR"/gir1.2-fprint-2.0_*_amd64.deb 2>/dev/null | head -n1 || true)
  [[ -n "$GIR_DEB" ]] && DEBS+=("$GIR_DEB")
fi

echo "Installing:"
printf "  %s\n" "${DEBS[@]}"
sudo apt-get install -y --allow-downgrades "${DEBS[@]}"

echo "Holding libfprint-2-2 and libfprint-2-tod1 to prevent accidental apt overwrites..."
sudo apt-mark hold libfprint-2-2 libfprint-2-tod1

if [[ -f /etc/systemd/system/fprintd.service.d/override.conf ]]; then
  echo "Removing legacy fprintd override.conf..."
  sudo rm -f /etc/systemd/system/fprintd.service.d/override.conf
  sudo rmdir --ignore-fail-on-non-empty /etc/systemd/system/fprintd.service.d || true
  sudo systemctl daemon-reload
fi

sudo udevadm control --reload-rules || true
sudo systemd-hwdb update || true
sudo systemctl restart fprintd

echo ""
fprintd-list "$USER" || true
echo ""
echo "Installed & held! If upgrading from stock elan driver, re-enroll your finger:"
echo "  fprintd-delete \"\$USER\" && fprintd-enroll"

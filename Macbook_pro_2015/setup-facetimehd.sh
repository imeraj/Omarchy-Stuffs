#!/bin/bash
# Set up the built-in FaceTime HD camera (Broadcom BCM1570) on Omarchy/Arch.
#
# Installs the out-of-tree facetimehd DKMS driver + firmware from the AUR,
# loads it, and makes it load automatically at boot. Idempotent: safe to rerun.
#
# Usage:  ./setup-facetimehd.sh
# Run as your normal user - sudo and yay are invoked internally as needed.

set -u

PCI_ID="14e4:1570"
MODULES_CONF="/etc/modules-load.d/facetimehd.conf"

die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

if [ "$(id -u)" -eq 0 ]; then
  die "Run this as your normal user, not root (it calls sudo/yay itself)."
fi

# Returns the /dev node of a FaceTime/Apple camera, or fails.
camera_node() {
  local f name
  for f in /sys/class/video4linux/video*/name; do
    [ -e "$f" ] || continue
    name=$(<"$f")
    case "$name" in
      *[Ff]ace[Tt]ime*|*[Aa]pple*)
        echo "/dev/$(basename "$(dirname "$f")")"
        return 0
        ;;
    esac
  done
  return 1
}

# --- 1. Hardware present? --------------------------------------------------
if ! lspci -nn 2>/dev/null | grep -q "$PCI_ID"; then
  die "No Broadcom BCM1570 camera ($PCI_ID) found on this machine."
fi
info "Found built-in FaceTime HD camera ($PCI_ID)"

# --- 2. Headers for the running kernel? ------------------------------------
KVER=$(uname -r)
if [ ! -e "/lib/modules/$KVER/build" ]; then
  die "Headers for kernel $KVER are missing (/lib/modules/$KVER/build).
Install them first, e.g.:  sudo pacman -S linux-omarchy-headers
Then rerun this script."
fi

if node=$(camera_node); then
  info "Camera already available at $node - nothing to do"
else
  # --- 3. Install packages (only what's missing) ---------------------------
  missing=()
  pacman -Q facetimehd-firmware >/dev/null 2>&1 || missing+=(facetimehd-firmware)
  pacman -Q facetimehd-dkms     >/dev/null 2>&1 || missing+=(facetimehd-dkms)

  if [ ${#missing[@]} -gt 0 ]; then
    info "Installing from the AUR: ${missing[*]}"
    echo "    (this builds the driver with DKMS against $KVER and may take a minute)"
    if command -v omarchy >/dev/null 2>&1; then
      omarchy pkg aur add "${missing[@]}" || die "Package installation failed."
    elif command -v yay >/dev/null 2>&1; then
      yay -S --noconfirm --needed -- "${missing[@]}" || die "Package installation failed."
    else
      die "No AUR helper found (need yay or the omarchy CLI)."
    fi
  else
    info "Packages already installed"
  fi

  # --- 4. Sanity checks: firmware and built module -------------------------
  FW=/lib/firmware/facetimehd/firmware.bin
  [ -e "$FW" ] || die "Firmware missing at $FW (facetimehd-firmware did not install correctly)."

  if ! modinfo facetimehd >/dev/null 2>&1; then
    echo "--- dkms status ---" >&2
    dkms status 2>&1 | sed 's/^/    /' >&2 || true
    die "facetimehd was not built. The DKMS build probably failed for kernel $KVER (check /var/lib/dkms/facetimehd)."
  fi

  # --- 5. Load it now ------------------------------------------------------
  info "Loading facetimehd"
  sudo modprobe facetimehd || true
  sleep 2
fi

# --- 6. Persist across reboots --------------------------------------------
if ! grep -qx facetimehd "$MODULES_CONF" 2>/dev/null; then
  info "Adding facetimehd to $MODULES_CONF"
  echo facetimehd | sudo tee "$MODULES_CONF" >/dev/null \
    || die "Could not write $MODULES_CONF"
fi

# Keeps the module rebuilt automatically after kernel updates.
if systemctl list-unit-files dkms.service >/dev/null 2>&1; then
  sudo systemctl enable --now dkms.service >/dev/null 2>&1 || true
fi

# Let PipeWire/WirePlumber notice the new device.
systemctl --user restart wireplumber >/dev/null 2>&1 || true

# --- 7. Report ------------------------------------------------------------
echo
if node=$(camera_node); then
  echo "SUCCESS: built-in camera is at $node"
  echo
  v4l2-ctl --list-devices 2>/dev/null | grep -iE -A2 "facetime|apple" || true
  echo
  echo "Test it with:   mpv av://v4l2:$node"
else
  echo "FAILED: the driver is loaded but no camera node appeared." >&2
  echo
  echo "--- recent kernel messages ---" >&2
  sudo dmesg 2>/dev/null | grep -iE "facetimehd|bcwc|1570" | tail -15 >&2 || true
  echo
  echo "--- dkms status ---" >&2
  dkms status 2>&1 | sed 's/^/    /' >&2 || true
  echo >&2
  echo "Send the output above back for a closer look." >&2
  exit 1
fi

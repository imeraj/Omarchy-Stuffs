#!/bin/bash
# Step 2 of 2: opt in to Touch ID on J514s while its board allowlist is still
# unmerged upstream. Mirrors /usr/lib/omarchy-mac/touchid-enable minus the
# eligibility gate, then requires a reboot before enrollment.
set -euo pipefail

echo "Kernel: $(uname -r)"
sensor=$(/usr/lib/omarchy-mac/touchid-eligibility sensor)
if [[ -z $sensor ]]; then
  echo "ERROR: no apple,mesa-fingerprint sensor node in the device tree." >&2
  echo "This needs linux-aurora >= 7.3.0.aurora21 (check uname -r and omarchy update)." >&2
  exit 1
fi
echo "Sensor node: $sensor"

mapfile -t names < <(tr '\0' '\n' <"$sensor/firmware-name")
calibration=${names[0]:-}
if [[ ! $calibration =~ ^apple/[A-Za-z0-9._-]+\.bin$ ]]; then
  echo "ERROR: unexpected firmware-name '$calibration'; stopping for review." >&2
  exit 1
fi
echo "Calibration: $calibration"
echo "Eligibility: $(/usr/lib/omarchy-mac/touchid-eligibility)"

dest="/usr/lib/firmware/updates/$calibration"
sudo mkdir -p "${dest%/*}"
sudo /usr/lib/linux-aurora/extract-mesa-calibration -o "$dest.new"
sudo chmod 0644 "$dest.new"
sudo mv -f "$dest.new" "$dest"

sudo mkdir -p -m 0755 /etc/omarchy-mac
printf '%s\n' "# The owner turned on Touch ID; omarchy-mac's disable-fingerprint removes this." |
  sudo tee /etc/omarchy-mac/touchid-on >/dev/null

echo
echo "=== Calibration installed and agreement recorded. Reboot now: sudo reboot ==="
echo "=== After reboot check: cat /run/omarchy-mac/touchid (expect: ready) ==="
echo "=== Then enroll: omarchy setup security fingerprint --terminal ==="

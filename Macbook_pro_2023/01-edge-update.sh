#!/bin/bash
# Step 1 of 2: move this Apple Silicon Mac to Omarchy's default edge channel
# (needed for linux-aurora >= aurora21 with the J514s Touch ID sensor node).
set -euo pipefail

echo "Current channel: $(omarchy channel current)"
omarchy channel set edge

echo
echo "=== Step 1 complete. Reboot now: sudo reboot ==="
echo "=== After reboot, run: bash $(dirname "$0")/02-touchid-optin.sh ==="

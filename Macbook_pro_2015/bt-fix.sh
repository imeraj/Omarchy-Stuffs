#!/bin/bash
# Reset a stuck Apple BCM20703A1 Bluetooth controller (MacBookPro12,1)
set -u

show() { bluetoothctl show 2>/dev/null | grep -E "Powered:|PowerState:"; }

power_on() {
  bluetoothctl power on >/dev/null 2>&1
  bluetoothctl show 2>/dev/null | grep -q "Powered: yes"
}

BTUSB=$(readlink -f /sys/class/bluetooth/hci0 2>/dev/null | awk -F/ '{print $(NF-3)}')

echo "== Before =="
show || echo "no controller"

echo
echo "== Reloading btusb =="
modprobe -r btusb 2>/dev/null
modprobe btusb
sleep 3

if power_on; then
  echo "OK: adapter powered on after driver reload"
  show
  exit 0
fi

if [ -z "${BTUSB:-}" ]; then
  echo "Could not find USB device node for hci0, skipping USB reset."
else
  echo
  echo "== Still stuck, forcing USB re-enumeration of $BTUSB =="
  echo 0 > "/sys/bus/usb/devices/$BTUSB/authorized"
  sleep 3
  echo 1 > "/sys/bus/usb/devices/$BTUSB/authorized"
  sleep 4

  if power_on; then
    echo "OK: adapter powered on after USB reset"
    show
    exit 0
  fi
fi

echo
echo "FAILED: controller still is not answering HCI commands."
echo "-- last kernel messages --"
dmesg 2>/dev/null | grep -i "hci0" | tail -8
echo
echo "Next step: full power off (shutdown, unplug charger, hold power button 10s, boot)."
exit 1

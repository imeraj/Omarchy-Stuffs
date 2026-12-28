# Omarchy-Stuffs

Small collection of machine-specific scripts and notes for running [Omarchy](https://omarchy.org/) on Apple MacBooks.

## Repository layout

- `Macbook_pro_2023/` — Touch ID setup scripts for Apple Silicon MacBook Pro (J514s sensor).
- `Macbook_pro_2015/` — Fix/setup scripts for MacBook Pro 12,1 (Early 2015).

## MacBook Pro 2023 (Apple Silicon) — Touch ID

These scripts opt a Mac into Touch ID support on Omarchy when the J514s board allowlist is not yet merged upstream. They follow the same flow as Omarchy's built-in Touch ID setup, but skip the eligibility gate.

### Files

- `Macbook_pro_2023/01-edge-update.sh`
  - Moves the machine to Omarchy's default `edge` channel.
  - Needed to get `linux-aurora >= aurora21` with the J514s Touch ID sensor node.
  - Prints the current channel, switches to `edge`, then asks for a reboot.

- `Macbook_pro_2023/02-touchid-optin.sh`
  - Step 2 after rebooting onto the edge kernel.
  - Checks for the `apple,mesa-fingerprint` sensor node in the device tree.
  - Extracts/installs Mesa calibration firmware to `/usr/lib/firmware/updates/...`.
  - Records Touch ID opt-in at `/etc/omarchy-mac/touchid-on`.
  - Prompts for another reboot and then enrollment.

### Usage

Run the scripts in order:

```bash
bash Macbook_pro_2023/01-edge-update.sh
sudo reboot

# after reboot
bash Macbook_pro_2023/02-touchid-optin.sh
sudo reboot

# after reboot, verify and enroll
cat /run/omarchy-mac/touchid   # expected: ready
omarchy security fingerprint --terminal
```

After Touch ID is ready, enroll your fingerprint with:

```bash
omarchy security fingerprint --terminal
```

### Notes

- Requires Omarchy tooling (`omarchy`, `/usr/lib/omarchy-mac/*`, `/usr/lib/linux-aurora/*`).
- `02-touchid-optin.sh` uses `sudo` to install firmware and write system files.
- If the sensor node is missing, make sure you rebooted into the expected edge kernel and that `linux-aurora` is new enough.

## MacBook Pro 2015 (12,1) — hardware fixes

### Files

- `Macbook_pro_2015/setup-facetimehd.sh`
  - Sets up the built-in FaceTime HD camera (Broadcom BCM1570, PCI ID `14e4:1570`) on Omarchy/Arch.
  - Installs missing AUR packages (`facetimehd-firmware`, `facetimehd-dkms`) via `omarchy pkg aur add` (or `yay` fallback).
  - Loads the `facetimehd` kernel module, configures it to load on boot (`/etc/modules-load.d/facetimehd.conf`), enables DKMS, and restarts `wireplumber`.
  - Idempotent; run as a normal user (it invokes `sudo`/AUR helper internally).

  ```bash
  ./Macbook_pro_2015/setup-facetimehd.sh
  ```

- `Macbook_pro_2015/bt-fix.sh`
  - Resets a stuck Apple BCM20703A1 Bluetooth controller (`hci0`) on MacBookPro12,1.
  - Tries, in order: reload `btusb`, then force USB re-enumeration of the controller.
  - Prints adapter power state and recent `dmesg` HCI messages on failure.
  - May require root for module reload/USB sysfs writes depending on system policy.

  ```bash
  sudo ./Macbook_pro_2015/bt-fix.sh
  ```

## Safety

These scripts make system-level changes (kernel modules, firmware, boot/channel settings, USB device reset). Read a script before running it and use the one that matches your exact Mac model.

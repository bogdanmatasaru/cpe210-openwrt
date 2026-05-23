# Rollback to stock Pharos firmware

If you want to return the CPE210 v3.20 from OpenWrt to the original TP-Link Pharos firmware, follow this guide.

## Method 1 — Sysupgrade from OpenWrt (preferred)

This works while OpenWrt is still booting and reachable.

1. Copy the stock firmware to the device:
   ```
   scp -O firmware/CPE210-Pharos-2.2.6-EU.bin root@192.168.68.131:/tmp/
   ```

2. Force-flash without keeping config:
   ```
   ssh root@192.168.68.131 "sysupgrade -F -n /tmp/CPE210-Pharos-2.2.6-EU.bin"
   ```

   `-F` forces flashing even if metadata doesn't match (the Pharos image won't pass OpenWrt's compatibility check).
   `-n` skips saving OpenWrt config across the upgrade.

3. Wait 5-7 minutes. The device will reboot into Pharos.

4. After reboot, the device returns to its factory Pharos defaults: IP `192.168.0.254`, login `admin/admin`. Set your computer to `192.168.0.10/24` to reach it.

If `sysupgrade -F` complains about the image format, use Method 2.

## Method 2 — TFTP recovery

This works regardless of what's on the flash and is the recommended path if the device is bricked or unreachable.

### Prerequisites

- Access to the device's reset button and PoE injector (need to power-cycle while holding reset).
- A computer with a TFTP server.

### Step 1 — Prepare the firmware file

Copy the stock firmware and rename it to **exactly** `recovery.bin`. The bootloader looks for this filename literally.

```
mkdir -p /tmp/tftp
cp firmware/CPE210-Pharos-2.2.6-EU.bin /tmp/tftp/recovery.bin
```

### Step 2 — Set up the TFTP server

The bootloader on CPE210 v3 uses `192.168.0.254` for its own IP and tries to download `recovery.bin` from `192.168.0.66:69`.

Set your computer's Ethernet interface to **`192.168.0.66/24`** statically.

On macOS, install `tftp-hpa` or use a Python TFTP server:
```
pip3 install --user py3tftp
sudo $(which python3) -m py3tftp -p 69 --host 192.168.0.66 -d /tmp/tftp
```

(`sudo` is required because UDP/69 is a privileged port.)

On Linux:
```
sudo apt install tftpd-hpa
# or
sudo dnf install tftp-server
```

Configure it to serve `/tmp/tftp` and listen on `192.168.0.66:69`.

### Step 3 — Trigger the recovery

1. **Disconnect** the PoE injector from power.
2. Connect Ethernet straight from the computer to the PoE injector's LAN port (no router in between).
3. Press and **hold** the reset button on the PoE injector (or on the antenna housing if your model has it there).
4. While holding reset, **plug in PoE power**.
5. Continue holding reset for **30-40 seconds**. You should see TFTP server log entries showing the device requesting `recovery.bin`. Once the download starts, release the reset button.
6. The device will write the recovered firmware to flash and reboot. Total time ~5 minutes.

If the TFTP server logs no requests after 60 seconds of holding reset, the device may not be in recovery mode. Power-cycle and try again, holding the button slightly differently — some users report the button needs to be pressed before applying power.

### Step 4 — Verify

After ~5 minutes, the device boots Pharos at `192.168.0.254`. Set your computer back to `192.168.0.10/24` and open `https://192.168.0.254/` in a browser.

## Notes

- Stock Pharos 2.2.6 EU is the firmware version in this repo's archive (`firmware/CPE210-Pharos-2.2.6-EU.bin`, SHA-256 `e89602113d4699a414e1744fa106baecdf31fccb0a96d3893f120cbde23a94b4`). This is what was running on the device before the OpenWrt migration.
- A newer Pharos UN 2.3.3 firmware exists (`firmware/CPE210-Pharos-2.3.3-UN-encrypted.bin`). It is **not** recommended as a rollback target because:
  - It is irreversible per TP-Link's release notes.
  - It encrypts firmware, which complicates future OpenWrt installation.
  - The TX power slider on EU-region hardware is expected to remain at 11 dBm even on UN firmware (region is decided by `mtd2`, not by the firmware image).
- The Pharos special_id partition (`mtd2`) is preserved across all of these operations. The device still reads itself as an EU CPE210 v3.20 after rollback.

## TFTP recovery troubleshooting

- **Wrong IP for the computer.** Bootloader strictly expects to reach the TFTP server at `192.168.0.66`. Other IPs will not work.
- **Filename wrong.** Must be `recovery.bin` (lowercase, exact). Some bootloader builds also accept `tp_recovery.bin`; if `recovery.bin` doesn't trigger a request, try the alternate name.
- **TFTP server bound only to `127.0.0.1`.** Verify with `lsof -iUDP:69`. The server must listen on the Ethernet interface's IP, not just loopback.
- **Firewall blocking.** macOS Application Firewall and Linux `iptables`/`firewalld` can block incoming UDP/69. Temporarily disable while running recovery.

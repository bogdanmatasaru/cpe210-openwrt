# TFTP recovery — quick reference

For a step-by-step procedure see `docs/ROLLBACK.md`. This file is a quick command reference for when you already know what you're doing.

## TFTP server with py3tftp (macOS / Linux)

```bash
# Install once
pip3 install --user py3tftp

# Prepare the firmware as recovery.bin
mkdir -p /tmp/tftp
cp firmware/CPE210-Pharos-2.2.6-EU.bin /tmp/tftp/recovery.bin

# Set the host's Ethernet IP to 192.168.0.66 statically
# (macOS):
sudo networksetup -setmanual "USB 10/100/1000 LAN" 192.168.0.66 255.255.255.0 ""

# Run the TFTP server (UDP/69 needs root)
sudo $(which python3) -m py3tftp -p 69 --host 192.168.0.66 -d /tmp/tftp
```

## Bootloader recovery sequence

1. Disconnect PoE power from the injector.
2. Press and hold the reset button (on the injector for CPE210).
3. While holding reset, plug PoE back in.
4. Keep holding reset 30-40 seconds, until you see `recovery.bin` requested in the TFTP server log.
5. Release reset; the device flashes and reboots.

After reboot, the device returns to default Pharos: `192.168.0.254`, `admin/admin`.

## TFTP server alternatives

- **macOS built-in `tftpd`:** `/usr/libexec/tftpd` exists but launchd config is needed.
- **Linux `tftpd-hpa`:** edit `/etc/default/tftpd-hpa` to set `TFTP_ADDRESS="192.168.0.66:69"` and `TFTP_DIRECTORY="/tmp/tftp"`.
- **Windows `tftpd64`:** download from https://pjo2.github.io/tftpd64/ (referenced in TP-Link's official FAQ).

## File naming

CPE210 v3 bootloader looks for **`recovery.bin`** by default. Some bootloader variants accept `tp_recovery.bin` as fallback. If `recovery.bin` doesn't trigger a request, copy the same file under both names in the TFTP root.

# Installation guide — CPE210 v3.20 to OpenWrt 25.12.4

This guide walks through migrating a stock TP-Link CPE210 v3.20 (Pharos firmware) to OpenWrt 25.12.4 with the configuration in this repository.

## Prerequisites

- TP-Link CPE210 **v3.20** specifically (see "Verify your hardware" below; v1, v2, v3.0, v3.1 use different OpenWrt images).
- Computer with an Ethernet port (USB Ethernet adapter is fine).
- Stock Pharos firmware accessible on the device (web UI on `https://192.168.0.254/` by default, or wherever you set it).
- The `firmware/openwrt-25.12.4-cpe210v3-factory.bin` from this repo. Verify SHA-256:
  ```
  shasum -a 256 firmware/openwrt-25.12.4-cpe210v3-factory.bin
  # expected:
  # ef63e288ce742f2634e5e6f82e2efa9d809198ad02c338cf39fcb9bda851caa4
  ```

## Verify your hardware

Before flashing, confirm the device is exactly the v3.20 hardware revision the OpenWrt image targets.

If you can SSH into Pharos (default user `admin`, the same password as the web UI):
```
cat /tmp/device-info        # should print: CPE210:3.20
cat /tmp/special_id         # 45550000 (EU), 55530000 (US), or 00000000 (UN)
```

If you cannot SSH, the web UI shows the hardware revision under **Status** or printed on the device label.

Flashing the wrong image will cause the Pharos UI to reject it ("invalid file"); recovery is via TFTP (see `docs/ROLLBACK.md`).

## Step 1 — Optional pre-flash backup

Save the Pharos config from the web UI: **System → Backup & Restore → Backup**. The resulting `.cfg` file cannot be restored on OpenWrt, but it documents your current SSID, password, channel, and operation mode in case you need to reconfigure the device later or roll back.

Note your current values:
- Operation mode (AP / Client / Bridge / etc.)
- SSID and WPA2 passphrase
- Static IP, gateway, DNS
- Channel and channel width

## Step 2 — Flash OpenWrt factory image via Pharos UI

1. Open `https://<pharos-ip>/` in a browser. Accept the self-signed cert. Log in.
2. Go to **System → Firmware Update**.
3. Click **Browse** and select `firmware/openwrt-25.12.4-cpe210v3-factory.bin`.
4. Click **Upgrade**. Confirm the prompt.
5. Wait 3-5 minutes. **Do not** disconnect power.
6. The browser session will lose connection (this is expected — the device is no longer Pharos and now boots OpenWrt at `192.168.1.1`).
7. After 4-5 minutes from clicking Upgrade, power-cycle the device once: unplug PoE, wait 10 seconds, plug it back in. Wait 2 more minutes for OpenWrt's first-boot setup to complete.

## Step 3 — Connect to OpenWrt at 192.168.1.1

OpenWrt's default LAN IP after first boot is `192.168.1.1` with DHCP server enabled.

Set your computer's Ethernet interface to a static address in that range:

On macOS:
```
sudo networksetup -setmanual "USB 10/100/1000 LAN" 192.168.1.10 255.255.255.0 ""
```

On Linux:
```
sudo ip addr add 192.168.1.10/24 dev eth0
sudo ip link set eth0 up
```

Verify connectivity:
```
ping -c 3 192.168.1.1
ssh -o StrictHostKeyChecking=no root@192.168.1.1   # no password yet on first boot
```

(`StrictHostKeyChecking=no` accepts the device's fresh SSH host key without prompting. Drop the option after first connection — it will be cached in `~/.ssh/known_hosts`.)

## Step 4 — Set a root password

Either via LuCI at `http://192.168.1.1/cgi-bin/luci/admin/system/admin`, or by SSH:
```
ssh root@192.168.1.1
passwd
# enter your password twice
exit
```

OpenWrt without a root password leaves SSH and LuCI wide open on the LAN. Set a password before adding the device to a network where it would be reachable from other hosts.

## Step 5 — Apply this repo's configuration

Two options:

### Option A — Restore the included sysupgrade backup
The backup was taken on the working device after all configuration was applied. It contains exactly the wireless, network, dhcp, dropbear, and uhttpd settings used in this repo.

Note that the backup contains the static IP `192.168.68.131`. After restore the device will switch to that IP on next reload, so you will lose access at `192.168.1.1`. Make sure your machine can reach `192.168.68.0/24` before you reconnect.

```
scp -O backups/cpe210-config-backup-YYYYMMDD.tar.gz root@192.168.1.1:/tmp/
ssh root@192.168.1.1 "sysupgrade -r /tmp/cpe210-config-backup-YYYYMMDD.tar.gz && reboot"
```

(Note: `-O` enables legacy SCP protocol; OpenWrt's dropbear does not include sftp-server.)

### Option B — Apply config files directly
Copy `config/wireless`, `config/network`, `config/dhcp` to `/etc/config/` on the device, then reload:
```
scp -O config/wireless config/network config/dhcp root@192.168.1.1:/etc/config/
ssh root@192.168.1.1 "wifi reload && /etc/init.d/network reload"
```

After reload, the device will switch its IP from `192.168.1.1` to `192.168.68.131`. Your computer will lose connectivity at the old address.

## Step 6 — Connect the device to your main network

1. Disconnect the Ethernet cable from your computer.
2. Plug it into a free LAN port on your main router (the gateway at `192.168.68.1`).
3. From any computer on your main network, the device should now respond at `192.168.68.131`:
   ```
   ping 192.168.68.131
   ssh root@192.168.68.131
   ```

## Step 7 — Verify the wireless setup

```
ssh root@192.168.68.131
iw dev phy0-ap0 info     # confirm SSID, channel, txpower
iw reg get               # confirm country code
logread | grep hostapd   # confirm AP-ENABLED
```

You should see something like:
```
ssid Airport-Hotspot 2.4GHz
type AP
channel 6 (2437 MHz), width: 40 MHz, center1: 2447 MHz
txpower 25.00 dBm
```

A client connecting to `Airport-Hotspot 2.4GHz` with WPA2 password `fib33fib` should associate at MCS 15 (HT40 SGI = 300 Mbps PHY) when within reasonable range.

## Step 8 — Optional: change SSID/password

Either edit `/etc/config/wireless` over SSH, or use LuCI at `http://192.168.68.131/`:
- **Network → Wireless → Edit (radio0)** — change channel, htmode
- **Edit (default_radio0)** — change SSID, encryption, key

After any change, click **Save & Apply** in LuCI. If the change disrupts your SSH connection (e.g., changing the IP), LuCI will roll back automatically after 90 seconds unless you click "Apply unchecked" within that window.

## Troubleshooting

### Device unreachable after flash
Wait 5 minutes total before declaring it bricked. First-boot setup on OpenWrt takes ~2 minutes after reboot.

### Pharos UI rejects the OpenWrt image
The device is not v3.20. Check `cat /tmp/device-info` over Pharos SSH or read the label on the device.

### LuCI rolls back IP changes
LuCI tries to keep the SSH/web session alive by reverting changes if it can't reconnect within 90 seconds. To apply changes that disconnect you (like changing the LAN IP), either click "Apply unchecked" in the dialog, or apply via SSH using `uci commit && reload_config && wifi reload && /etc/init.d/network reload`.

### TX power varies by channel
The EEPROM calibration ceiling is non-uniform: ~21 dBm on channel 1, **~25 dBm on channel 6**, ~18 dBm on channel 11. The repo's default is channel 6 to maximize TX power. See `docs/REPORT.md § Why 25 dBm on channel 6 and 21 dBm on channel 1`.

### Need to revert to Pharos
See `docs/ROLLBACK.md`.

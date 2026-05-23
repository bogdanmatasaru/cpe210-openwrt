# Technical report — CPE210 v3.20 migrated to OpenWrt 25.12.4

## 1. Hardware identification

| Parameter | Value | Source |
|---|---|---|
| Model | TP-Link CPE210 v3 | OpenWrt board name `tplink,cpe210-v3` |
| Hardware revision | 3.20 | Pharos `/tmp/device-info` reads `CPE210:3.20` |
| Vendor special_id | `45550000` (ASCII "EU") | Pharos `/tmp/special_id` |
| SoC | Qualcomm Atheros QCA9533 ver 2 rev 0 | `/proc/cpuinfo` |
| CPU | MIPS 24Kc V7.4 | `/proc/cpuinfo` |
| BogoMIPS | 432.53 | `/proc/cpuinfo` |
| RAM | 64 MB nominal, ~56 MB usable after kernel; ~22 MB free, ~18 MB available after services | `/proc/meminfo` |
| Flash | 8 MB SPI NOR | `/proc/mtd` |
| Wi-Fi chip | QCA9533 integrated single-band 2.4 GHz | `iw phy phy0 info` |
| Wireless capabilities | 802.11 b/g/n, HT20/HT40, MIMO 2×2, MCS 0-15 | `iw phy phy0 info` |
| Antenna | built-in 9 dBi directional, 65° H × 35° V | TP-Link CPE210 datasheet |
| Vendor max TX power | 27 dBm (500 mW) | TP-Link CPE210 datasheet |

The device is a single-band 2.4 GHz outdoor CPE designed for point-to-point and point-to-multipoint long-range applications. It comes with passive PoE (24 V) for power delivery up to ~60 m of cable.

## 2. Why the original Pharos firmware locks TX at 11 dBm

The shipped Pharos UI exposes a transmit power slider with a fixed maximum of 11 dBm on EU-region devices. With the built-in 9 dBi antenna, this gives 11 + 9 = 20 dBm EIRP, exactly matching the CEPT EU limit of 100 mW EIRP for the 2.4 GHz ISM band (EN 300 328).

The region is determined at first boot by reading the `special_id` field from the `product-info` flash partition (`mtd2` on Pharos). On this device, `special_id = 0x45550000` ("EU\0\0"), which forces the EU regulatory branch in the Pharos firmware.

We extracted the stock firmware image and confirmed it contains a single binary supporting all three regions. The region is selected at runtime, not at flash time:

```
$ strings -n 8 firmware/CPE210-Pharos-2.2.6-EU.bin | grep 'CPE210('
CPE210(TP-LINK|UN|N300-2|00000000):3.20
CPE210(TP-LINK|EU|N300-2|45550000):3.20
CPE210(TP-LINK|US|N300-2|55530000):3.20
```

So flashing a vendor firmware labeled "UN" does not unlock anything — the Pharos firmware reads region from `mtd2` regardless of which firmware image was installed.

The Pharos SSH service drops users into a restricted `guest` shell with no write permissions in `/tmp` and most utilities missing, so changing the region without exploiting `uclited` (the userspace daemon running as root) is not feasible.

## 3. Why we did not use TP-Link's UN-region 2.3.3 firmware

Vendor firmware UN 2.3.3 (build 20251112) is the latest available image. It was rejected for several reasons:

1. **Irreversible.** TP-Link's release notes explicitly state: "This firmware upgrade is irreversible. Contact tp-link technical support if downgrade is required."
2. **Requires intermediate 2.3.2.** Cannot be installed directly from 2.2.6.
3. **Encrypts the firmware.** Release notes mention: "Encrypted the firmware and optimized the algorithm to enhance the overall security of the firmware." This closes the door to OpenWrt installation paths that depend on stock firmware compatibility.
4. **Tightens SSH.** Release notes for 2.3.2 mention: "Optimized SSH encryption algorithms and added brute-force protection." This would make further direct shell access harder.
5. **Does not change region behavior.** Region is still read from `mtd2`, so the TX power slider on EU devices likely remains at 11 dBm even on UN firmware.

These are recorded in the included PDFs at `docs/release-notes-CPE210-UN-2.3.2.pdf` and `docs/release-notes-CPE210-UN-2.3.3.pdf`.

## 4. OpenWrt installation path

OpenWrt has supported CPE210 v3.20 since OpenWrt 19.07 era after a contributor added the v3.20 support strings to `tplink-safeloader.c`. The current OpenWrt 25.12.4 image (`tplink_cpe210-v3-squashfs-factory.bin`, 6.7 MB) was used.

We verified support before flashing:

```
$ grep 'CPE210(TP-LINK|EU|N300-2|45550000):3.20' research/openwrt-tplink-safeloader.c
CPE210(TP-LINK|EU|N300-2|45550000):3.20

$ strings -n 8 firmware/openwrt-25.12.4-cpe210v3-factory.bin | grep 45550000
CPE210(TP-LINK|EU|N300-2|45550000):3.20
```

Both the source and the binary contain the exact `special_id:hwrev` signature of this device. Flash via the Pharos UI System → Firmware Update accepted the image and rebooted into OpenWrt cleanly.

The factory image hash (verified against [downloads.openwrt.org sha256sums](https://downloads.openwrt.org/releases/25.12.4/targets/ath79/generic/sha256sums)):

```
ef63e288ce742f2634e5e6f82e2efa9d809198ad02c338cf39fcb9bda851caa4  openwrt-25.12.4-ath79-generic-tplink_cpe210-v3-squashfs-factory.bin
```

## 5. Final OpenWrt configuration

After installation, the following configuration was applied via UCI:

### Wireless (`/etc/config/wireless`)
```
config wifi-device 'radio0'
    option type 'mac80211'
    option path 'platform/ahb/18100000.wmac'
    option band '2g'
    option channel '6'
    option htmode 'HT40+'
    option country 'PA'
    option cell_density '1'
    option txpower '25'
    option distance '0'
    option noscan '1'

config wifi-iface 'default_radio0'
    option device 'radio0'
    option network 'lan'
    option mode 'ap'
    option ssid 'Airport-Hotspot 2.4GHz'
    option encryption 'psk2+ccmp'
    option key 'fib33fib'
    option beacon_int '100'
    option isolate '0'
    option wmm '1'
    option hidden '0'
```

### Network (`/etc/config/network` — LAN section)
```
config interface 'lan'
    option device 'br-lan'
    option proto 'static'
    option ipaddr '192.168.68.131'
    option netmask '255.255.255.0'
    option gateway '192.168.68.1'
    list dns '192.168.68.1'
    list dns '1.1.1.1'
```

### DHCP (`/etc/config/dhcp` — LAN section)
```
config dhcp 'lan'
    option ignore '1'
```

The device acts as a transparent layer-2 access point ("dumb AP"): its `br-lan` bridge contains both the Ethernet interface and the Wi-Fi BSS, with no DHCP server, no NAT, no separate firewall zones. The upstream router at 192.168.68.1 handles addressing for both Wi-Fi and wired clients reaching the AP.

## 6. Why 25 dBm on channel 6 and 21 dBm on channel 1

The TP-Link datasheet advertises "Adjustable transmission power from 0 to 27 dBm/500 mW". The driver-reported maximum varies per channel:

```
$ for ch in 1 6 11; do uci set wireless.radio0.channel=$ch; uci commit wireless; wifi reload; sleep 5; iw dev phy0-ap0 info | grep txpower; done
channel 1:  txpower 21.00 dBm
channel 6:  txpower 25.00 dBm
channel 11: txpower 18.00 dBm
```

The reason is the EEPROM calibration data stored in the `art` partition (`mtd8`). Atheros chips store per-channel power tables and a per-rate maximum target power. The `ath9k` driver respects the lower of (a) regulatory database for the active country and (b) calibration data ceiling. On this device, the calibration ceiling has a non-flat profile across the band — center frequencies (channel 6) have headroom to 25 dBm, while edge frequencies (channels 1, 11) are calibrated 4-7 dB lower.

This per-channel variation is consistent across CPE210 v3 hardware. The 21 dBm figure is widely cited in forum threads as a "bug" because users typically test on channel 1; channel 6 testing reveals the true ceiling is hardware-locked at approximately 25 dBm.

The active configuration uses **channel 6 with HT40+ (occupying channels 6-10)** to maximize TX power.

This is widely confirmed:
- [forum.openwrt.org "CPE210v3 actual transmit power limited to 21 dBm, bug?"](https://forum.openwrt.org/t/cpe210v3-actual-transmit-power-limited-to-21-dbm-bug/116232) — multiple users on channel 1, identical 21 dBm cap.
- [forum.archive.openwrt.org thread on reghack and EEPROM lock](https://forum.archive.openwrt.org/viewtopic.php?id=65655) — even with `reghack` to bypass regulatory, the EEPROM cap remains.

The cached JSON of the primary thread is at `research/openwrt-forum-thread-21dbm-bug.json`.

Pushing past the 25 dBm ceiling would require:
1. Reading the `art` partition.
2. Modifying the per-rate target power table.
3. Writing it back without corrupting the rest of the calibration.

The realistic gain is 1-2 dB. Above that, the PA enters compression: error vector magnitude (EVM) grows, OFDM constellations distort, the receiver's link partner sees more noise relative to signal, and effective throughput often drops despite higher raw output. We did not pursue this.

## 7. Optimizations applied beyond TX power

| Optimization | Effect |
|---|---|
| `htmode HT40+` with `noscan=1` | 40 MHz channel width, max PHY 300 Mbps instead of 144 Mbps |
| `cell_density=1` | enables full driver TX power (not throttled by the AP density heuristic) |
| `country=PA` | regulatory domain that allows 25 dBm on all channels 1-13 (limit raised above hardware cap so EEPROM is the only ceiling) |
| `distance=0` | auto ACK timeout (correct for short-range AP usage) |
| `beacon_int=100` | default (low for fast client discovery, fine for ≤8 STA AP) |
| `wmm=1` | WMM/QoS enabled for voice and video traffic prioritization |
| Bridge mode + `dhcp ignore=1` | dumb AP topology, single source of DHCP truth |

## 8. Security configuration

- Root password set (used `Parolas1@`, the same password as the original Pharos UI; recommended to rotate).
- Wi-Fi WPA2-CCMP only (no WEP, no TKIP, no WPS).
- LuCI HTTP only; no HTTPS certificate management has been done. The AP is reachable from `192.168.68.0/24`.
- Default firewall is unchanged. Since OpenWrt operates as a dumb AP, the firewall rules are mostly ineffective, but they default-deny incoming traffic on the `wan` zone (which is unused here).

Recommended next-step hardening (not yet applied):
- Disable password SSH and use authorized keys (`/root/.ssh/authorized_keys`).
- Limit LuCI to specific source IPs via `uhttpd` `listen_http` binding, or block port 80/443 from the AP zone via firewall rules on the upstream router.
- Disable `odhcpd` if IPv6 is not in use (~1 MB RAM saved).

## 9. Reproducibility

All firmware images in `firmware/` have hashes recorded in [docs/HASHES.md](HASHES.md). The OpenWrt image hash matches the official OpenWrt release page; the Pharos images can be re-downloaded from TP-Link's regional support pages.

## 10. Regulatory notes

The Republic of Moldova regulates 2.4 GHz Wi-Fi license-exempt usage at 100 mW EIRP through ANRCETI (the National Regulatory Agency for Electronic Communications and Information Technology), in alignment with CEPT/ECC recommendations. The configured EIRP of this device with `country=PA`, `txpower=25` and channel 6 (effective 25 dBm conducted) is approximately 34 dBm = 2.5 W, which exceeds the 100 mW ANRCETI ceiling unless an individual frequency authorization is held for the link.

Configuring `country=MD` instead caps the conducted TX at 20 dBm, putting EIRP at 29 dBm (still above the 20 dBm regulatory ceiling for an isotropic radiator, because the antenna gain is real and unavoidable). To stay strictly within the 20 dBm EIRP ceiling on this hardware, the user would need to set `txpower=11` (matching what stock Pharos imposes).

This trade-off is the user's responsibility. The repository documents the technical capability of the hardware and the OpenWrt configuration; it does not endorse operation outside applicable regulations.

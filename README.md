# TP-Link CPE210 v3.20 — Pharos to OpenWrt migration

Complete documentation, firmware archive, scripts, and configuration backup for migrating a TP-Link CPE210 v3.20 outdoor access point from the stock Pharos firmware (EU region, locked at 11 dBm slider) to OpenWrt 25.12.4 with maximum hardware-allowed transmit power.

## Quick summary

| Metric | Stock Pharos 2.2.6 EU | OpenWrt 25.12.4 (this repo) |
|---|---|---|
| TX power conducted | 11 dBm | **25 dBm** on channel 6 (hardware EEPROM cap) |
| EIRP (with built-in 9 dBi antenna) | 20 dBm / 100 mW | **34 dBm / 2.5 W** |
| Channel width | 20 MHz | 40 MHz (HT40+) |
| Max PHY rate | 144 Mbps | 300 Mbps |
| Region lock | EU permanent (mtd2 special_id 45550000) | configurable per `country` UCI option |
| Root SSH | restricted `guest` shell | full root |
| Update support | abandoned by TP-Link | active OpenWrt releases |

The 25 dBm hardware ceiling on this device is enforced by the EEPROM calibration data written at the factory and is **not** a software regulatory limit. The ceiling is non-uniform across the 2.4 GHz band: 21 dBm on channel 1, 25 dBm on channel 6, 18 dBm on channel 11. See [docs/REPORT.md](docs/REPORT.md) section "Why 25 dBm on channel 6 and 21 dBm on channel 1" for details and references.

## Repository layout

```
.
├── README.md                          # this file
├── docs/
│   ├── REPORT.md                      # full technical report
│   ├── INSTALL.md                     # step-by-step install guide
│   ├── ROLLBACK.md                    # how to revert to Pharos
│   ├── tp-link-upgrade-guide.pdf      # vendor upgrade procedure
│   └── release-notes-CPE210-UN-*.pdf  # vendor release notes 2.3.2 / 2.3.3
├── firmware/
│   ├── openwrt-25.12.4-cpe210v3-factory.bin   # the image actually flashed
│   ├── CPE210-Pharos-2.2.6-EU.bin             # stock firmware for rollback
│   └── CPE210-Pharos-2.3.3-UN-encrypted.bin   # latest vendor firmware (NOT used; see notes)
├── scripts/
│   ├── ssh-cpe.sh                     # helper for SSH to OpenWrt antenna
│   ├── ssh-cpe-pharos-legacy.py       # paramiko-based SSH for legacy Pharos (ssh-dss host key)
│   ├── apply-config.sh                # idempotent config script
│   └── tftp-recovery.md               # recovery procedure if device gets bricked
├── config/
│   ├── wireless                       # OpenWrt UCI wireless config
│   ├── network                        # OpenWrt UCI network config
│   └── dhcp                           # OpenWrt UCI dhcp config
├── backups/
│   └── cpe210-config-backup-*.tar.gz  # full sysupgrade backup tarball
└── research/
    ├── openwrt-tplink-safeloader.c    # vendored copy of safeloader.c showing v3.20 support
    ├── openwrt-forum-thread-21dbm-bug.json
    └── openwrt-forum-thread-cpe210-v320.json
```

## Hardware

- **Device:** TP-Link CPE210 v3.20
- **SoC:** Qualcomm Atheros QCA9533 (MIPS 24Kc)
- **RAM:** 64 MB nominal (`/proc/meminfo` reports ~56 MB usable after kernel)
- **Flash:** 8 MB SPI NOR
- **Wi-Fi:** built-in QCA9533 radio, 2×2 MIMO
- **Antenna:** built-in 9 dBi directional, 65° H × 35° V
- **Vendor max TX:** 27 dBm (per datasheet)
- **OpenWrt target:** `ath79/generic`, image id `tplink_cpe210-v3`

## What this repo does NOT do

- Does not bypass the hardware EEPROM 25 dBm ceiling (per channel; some channels are calibrated 4-7 dB lower). That would require a custom OpenWrt build with a patched `ath9k_hw_get_max_txpower` and is not worth the trade-off (PA distortion above calibration reduces SNR).
- Does not enable Wi-Fi configurations that violate ANRCETI 2.4 GHz limits in the Republic of Moldova or CEPT/EU 2.4 GHz limits beyond what hardware natively allows. The user is responsible for selecting a `country` value compatible with their jurisdiction. See [docs/REPORT.md § Regulatory notes](docs/REPORT.md#regulatory-notes).
- Does not run on CPE210 v1, v2, v3.0, or v3.1. Image is specific to v3.20 (board id `tplink,cpe210-v3` with hardware revision 3.20).

## Quick start

If you already have a CPE210 v3.20 on stock Pharos firmware and want to reproduce this setup, follow [docs/INSTALL.md](docs/INSTALL.md).

If you have flashed OpenWrt and want to apply the same configuration, restore the backup from `backups/` via `sysupgrade -r` or apply `config/*` files to `/etc/config/` and run `wifi reload && /etc/init.d/network reload`.

## License and attribution

- OpenWrt firmware images are distributed under their original license. See [openwrt.org](https://openwrt.org).
- Vendor firmware files are TP-Link copyright; included only for archival and rollback purposes.
- This documentation and the scripts in `scripts/` are released under the MIT License (see [LICENSE](LICENSE)).

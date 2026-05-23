# Changelog

## 2026-05-23 — Initial migration

- Identified hardware as TP-Link CPE210 v3.20, EU region (`special_id = 45550000`).
- Confirmed stock Pharos 2.2.6 firmware imposes 11 dBm TX cap due to EU regulatory branch in vendor firmware (not removable via vendor firmware swap; region read from `mtd2`).
- Investigated TP-Link's UN 2.3.3 firmware path; rejected due to irreversibility, mandatory intermediate 2.3.2 step, and likely unchanged region behavior on EU hardware.
- Verified OpenWrt 25.12.4 supports CPE210 v3.20 explicitly via `tplink-safeloader.c` entry `CPE210(TP-LINK|EU|N300-2|45550000):3.20`.
- Flashed `openwrt-25.12.4-ath79-generic-tplink_cpe210-v3-squashfs-factory.bin` via Pharos UI.
- Applied configuration: country `PA` (regulatory ceiling 25 dBm), `txpower=25`, `htmode=HT40+`, `cell_density=1`, initial channel 1, SSID/passphrase preserved from prior Pharos setup.
- Confirmed effective conducted TX 21 dBm on channel 1 (EEPROM calibration ceiling, consistent with public reports for all CPE210 v3 hardware).
- EIRP increased from 20 dBm (stock Pharos EU) to ~30 dBm (1 W) — +10 dB.
- Channel width upgraded from 20 MHz to 40 MHz; max PHY rate 144 → 300 Mbps.
- Configured device as dumb AP at `192.168.68.131` in upstream network `192.168.68.0/24`, gateway `192.168.68.1`.
- Verified reboot persistence; took sysupgrade backup tarball.

## 2026-05-23 — Channel optimization

- Performed full 2.4 GHz scan: 13 APs on channel 1, 1 on channel 6, 0 on channel 10.
- Tested TX power per channel: channel 1 caps at 21 dBm, channel 6 caps at 25 dBm, channel 11 caps at 18 dBm (EEPROM calibration is non-uniform across the band).
- Switched to channel 6 with HT40+ (using channels 6-10): TX 25 dBm, EIRP ~34 dBm (+4 dB conducted, total +14 dB over original Pharos EU).
- Channel busy time: ~25% on channel 6 (vs 30% on channel 1). Area is generally crowded; further improvement on 2.4 GHz is not feasible without dual-band hardware.
- Re-took sysupgrade backup tarball with new channel value.

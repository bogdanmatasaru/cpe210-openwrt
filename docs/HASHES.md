# File hashes

SHA-256 of all firmware images in `firmware/`. Verify before flashing.

| File | SHA-256 |
|---|---|
| `firmware/openwrt-25.12.4-cpe210v3-factory.bin` | `ef63e288ce742f2634e5e6f82e2efa9d809198ad02c338cf39fcb9bda851caa4` |
| `firmware/CPE210-Pharos-2.2.6-EU.bin` | `e89602113d4699a414e1744fa106baecdf31fccb0a96d3893f120cbde23a94b4` |
| `firmware/CPE210-Pharos-2.3.3-UN-encrypted.bin` | `3369d4ea260a347d85efeb49534a370635abd7b6d506028161955c55de26f2c0` |

## Verification

To verify a file:

```bash
shasum -a 256 firmware/openwrt-25.12.4-cpe210v3-factory.bin
```

The OpenWrt hash matches the official OpenWrt release manifest at:

https://downloads.openwrt.org/releases/25.12.4/targets/ath79/generic/sha256sums

The Pharos firmware hashes were computed from images downloaded from the regional TP-Link support pages on 2026-05-23. They are also linked from forum threads as the official build IDs.

## Why these specific images

- **OpenWrt 25.12.4 factory** — latest stable OpenWrt at time of installation, supports CPE210 v3.20 explicitly via `tplink-safeloader.c` entry `CPE210(TP-LINK|EU|N300-2|45550000):3.20`.
- **CPE210 Pharos 2.2.6 EU** — the firmware that was running on the device prior to OpenWrt migration. Kept as the preferred rollback target.
- **CPE210 Pharos 2.3.3 UN encrypted** — kept for completeness. Not a recommended rollback target (see `ROLLBACK.md`).

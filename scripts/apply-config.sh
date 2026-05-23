#!/bin/bash
#
# Apply the wireless / network / DHCP configuration from this repo to a
# CPE210 antenna already running OpenWrt.
#
# This script is idempotent: running it multiple times converges the device
# to the same state. It uses UCI rather than overwriting /etc/config files
# directly, so existing comments and unrelated options are preserved.
#
# Reads SSH credentials from environment or .env (see .env.example).
#
# Usage:
#   ./scripts/apply-config.sh [--ip 192.168.1.1]
#
# By default the script connects to ${CPE_HOST:-192.168.68.131}. If you are
# applying config for the first time and the device is still on its OpenWrt
# default address, use --ip 192.168.1.1.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Load .env
if [ -f "${SCRIPT_DIR}/../.env" ]; then
    # shellcheck disable=SC1091
    . "${SCRIPT_DIR}/../.env"
fi

CPE_HOST="${CPE_HOST:-192.168.68.131}"
CPE_USER="${CPE_USER:-root}"

while [ $# -gt 0 ]; do
    case "$1" in
        --ip)
            CPE_HOST="$2"
            shift 2
            ;;
        -h|--help)
            cat <<'EOF'
Usage: ./scripts/apply-config.sh [--ip <address>]

Apply the wireless / network / DHCP configuration from this repo to a
CPE210 antenna already running OpenWrt.

Environment (or .env at repo root):
  CPE_HOST     IP of the antenna (default: 192.168.68.131)
  CPE_USER     SSH user (default: root)
  CPE_PASSWORD root password

Options:
  --ip <addr>  Connect to this address instead of CPE_HOST.
               Use 192.168.1.1 when applying config for the first time
               on a freshly flashed device.

The script is idempotent: running it multiple times converges the device
to the same state.
EOF
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            echo "Run with --help for usage." >&2
            exit 2
            ;;
    esac
done

if [ -z "${CPE_PASSWORD:-}" ]; then
    echo "Error: CPE_PASSWORD is not set." >&2
    exit 1
fi

ssh_run() {
    sshpass -p "$CPE_PASSWORD" ssh \
        -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null \
        -o LogLevel=ERROR \
        "${CPE_USER}@${CPE_HOST}" "$@"
}

echo "Applying configuration to ${CPE_USER}@${CPE_HOST}..."

# Wireless: radio0 (2.4 GHz)
ssh_run "
    uci set wireless.radio0.country='PA'
    uci set wireless.radio0.cell_density='1'
    uci set wireless.radio0.txpower='25'
    uci set wireless.radio0.channel='6'
    uci set wireless.radio0.htmode='HT40+'
    uci set wireless.radio0.noscan='1'
    uci set wireless.radio0.distance='0'
    uci set wireless.radio0.disabled='0'
    uci commit wireless
"

# Wireless: default_radio0 (the AP BSS)
ssh_run "
    uci set wireless.default_radio0.ssid='Airport-Hotspot 2.4GHz'
    uci set wireless.default_radio0.encryption='psk2+ccmp'
    uci set wireless.default_radio0.key='fib33fib'
    uci set wireless.default_radio0.network='lan'
    uci set wireless.default_radio0.mode='ap'
    uci set wireless.default_radio0.beacon_int='100'
    uci set wireless.default_radio0.isolate='0'
    uci set wireless.default_radio0.wmm='1'
    uci set wireless.default_radio0.hidden='0'
    uci set wireless.default_radio0.disabled='0'
    uci commit wireless
"

# Network: LAN
ssh_run "
    uci set network.lan.proto='static'
    uci set network.lan.ipaddr='192.168.68.131'
    uci set network.lan.netmask='255.255.255.0'
    uci set network.lan.gateway='192.168.68.1'
    uci -q delete network.lan.dns
    uci add_list network.lan.dns='192.168.68.1'
    uci add_list network.lan.dns='1.1.1.1'
    uci commit network
"

# DHCP: disable on LAN (dumb AP)
ssh_run "
    uci set dhcp.lan.ignore='1'
    uci commit dhcp
"

echo "Configuration committed. Reloading services..."
ssh_run "wifi reload && /etc/init.d/network reload"

echo "Done. The device may have switched IPs to 192.168.68.131 if it was on 192.168.1.1."
echo "Verify with: ssh ${CPE_USER}@192.168.68.131 'iw dev phy0-ap0 info'"

#!/bin/bash
#
# SSH helper for the CPE210 antenna running OpenWrt.
#
# Reads SSH credentials from environment or from a sibling .env file.
# Run `./ssh-cpe.sh` for an interactive shell, or `./ssh-cpe.sh "<command>"` to
# run a command and print its output.
#
# Required environment variables (or .env entries):
#   CPE_HOST     — IP or hostname of the antenna (default: 192.168.68.131)
#   CPE_USER     — SSH user (default: root)
#   CPE_PASSWORD — root password
#
# Example:
#   CPE_PASSWORD='my-pass' ./scripts/ssh-cpe.sh 'iw dev phy0-ap0 info'

set -eu

# Load .env if present
if [ -f "$(dirname "$0")/../.env" ]; then
    # shellcheck disable=SC1091
    . "$(dirname "$0")/../.env"
fi

CPE_HOST="${CPE_HOST:-192.168.68.131}"
CPE_USER="${CPE_USER:-root}"

if [ -z "${CPE_PASSWORD:-}" ]; then
    echo "Error: CPE_PASSWORD is not set." >&2
    echo "Set it via environment or create a .env file (see .env.example)." >&2
    exit 1
fi

if ! command -v sshpass >/dev/null 2>&1; then
    echo "Error: sshpass not installed. Install with: brew install hudochenkov/sshpass/sshpass" >&2
    exit 1
fi

sshpass -p "$CPE_PASSWORD" ssh \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR \
    "${CPE_USER}@${CPE_HOST}" "$@"

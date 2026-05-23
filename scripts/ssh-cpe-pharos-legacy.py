#!/usr/bin/env python3
"""
Connect to a stock TP-Link Pharos CPE210 (firmware 2.2.6 era) over SSH using
the legacy ssh-dss host key and SHA-1 KEX algorithms that modern OpenSSH
clients have removed by default.

This script is only useful before OpenWrt is installed. After flashing, use
scripts/ssh-cpe.sh instead.

Required environment variables (or via a sibling .env file at repo root):
    CPE_HOST     — IP of the Pharos device (default: 192.168.68.131)
    CPE_USER     — SSH user (default: admin)
    CPE_PASSWORD — admin password (matches the web UI password)

Usage:
    ./scripts/ssh-cpe-pharos-legacy.py "<command>"
    # if no command is provided, runs `uname -a`

Requires:
    pip install 'paramiko<3.5'   # newer paramiko drops sha1 KEX too
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

import paramiko


def _load_env() -> None:
    env_path = Path(__file__).resolve().parent.parent / ".env"
    if not env_path.exists():
        return
    for line in env_path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, _, value = line.partition("=")
        os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def _patch_paramiko_for_legacy_dss() -> None:
    """Allow ssh-dss host key + SHA-1 KEX, both removed from defaults."""
    paramiko.transport.Transport._preferred_keys = ("ssh-dss", "ssh-rsa")
    paramiko.transport.Transport._preferred_kex = (
        "diffie-hellman-group14-sha1",
        "diffie-hellman-group1-sha1",
        "diffie-hellman-group-exchange-sha1",
    )
    paramiko.transport.Transport._preferred_ciphers = (
        "aes128-cbc",
        "3des-cbc",
        "aes128-ctr",
        "aes256-ctr",
    )
    paramiko.transport.Transport._preferred_macs = (
        "hmac-sha1",
        "hmac-md5",
        "hmac-sha2-256",
    )


def main() -> int:
    _load_env()

    host = os.environ.get("CPE_HOST", "192.168.68.131")
    user = os.environ.get("CPE_USER", "admin")
    password = os.environ.get("CPE_PASSWORD")
    if not password:
        print("Error: CPE_PASSWORD not set.", file=sys.stderr)
        print("Set it via environment or .env file (see .env.example).", file=sys.stderr)
        return 2

    cmd = sys.argv[1] if len(sys.argv) > 1 else "uname -a"

    _patch_paramiko_for_legacy_dss()

    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    client.connect(
        host,
        port=22,
        username=user,
        password=password,
        look_for_keys=False,
        allow_agent=False,
        timeout=15,
        banner_timeout=15,
        auth_timeout=15,
        disabled_algorithms={"pubkeys": ["rsa-sha2-256", "rsa-sha2-512"]},
    )
    try:
        _stdin, stdout, stderr = client.exec_command(cmd, timeout=30)
        out = stdout.read().decode(errors="replace")
        err = stderr.read().decode(errors="replace")
        sys.stdout.write(out)
        if err.strip():
            sys.stderr.write(err)
        return stdout.channel.recv_exit_status()
    finally:
        client.close()


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""
Standalone 1-Click Installer / Manager for JIDU OpenWrt Futuristic Cyber-Aura & Safety LED Suite.
Copyright (c) 2026 kr1sh-0x | MIT License | Educational & Research Purpose Only.

Works standalone (double-click on Windows or `python3 jidu_led_installer.py`) without git clone:
uses local repo files if present, otherwise fetches directly from GitHub using Python stdlib only.
"""
import argparse
import datetime
import getpass
import os
import platform
import shutil
import subprocess
import sys
import tempfile
import urllib.request

REPO_RAW = "https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main"
REPO_ROOT = os.path.dirname(os.path.abspath(__file__))

FILES_TO_DEPLOY = [
    ("config/led_futuristic.conf", "/etc/led_futuristic.conf"),
    ("src/led_monitor.sh", "/usr/bin/led_monitor.sh"),
    ("src/led_ctl", "/usr/bin/led_ctl"),
    ("install.sh", "/tmp/led_install.sh"),
]


def detect_gateway() -> str:
    if platform.system() == "Windows":
        cmd = (
            "(Get-NetRoute -DestinationPrefix '0.0.0.0/0' | "
            "Where-Object { $_.InterfaceAlias -match 'Ethernet|Wi-Fi' } | "
            "Sort-Object RouteMetric | Select-Object -First 1).NextHop"
        )
        try:
            gw = subprocess.check_output(
                ["powershell", "-NoProfile", "-Command", cmd], stderr=subprocess.DEVNULL
            ).decode().strip()
            if gw:
                return gw
        except Exception:
            pass
    return "192.168.1.1"


def make_ssh_env(password: str):
    env = os.environ.copy()
    askpass = None
    if password:
        if platform.system() == "Windows":
            escaped = password.replace("%", "%%")
            for ch in ("^", "&", "|", "<", ">"):
                escaped = escaped.replace(ch, "^" + ch)
            fd, askpass = tempfile.mkstemp(suffix=".cmd")
            os.close(fd)
            with open(askpass, "w", encoding="utf-8") as fp:
                fp.write(f"@echo off\necho {escaped}\n")
        else:
            escaped = password.replace("'", "'\"'\"'")
            fd, askpass = tempfile.mkstemp(suffix=".sh")
            os.close(fd)
            with open(askpass, "w", encoding="utf-8") as fp:
                fp.write(f"#!/bin/sh\necho '{escaped}'\n")
            os.chmod(askpass, 0o700)
        env["SSH_ASKPASS"] = askpass
        env["SSH_ASKPASS_REQUIRE"] = "force"
        env["DISPLAY"] = "1"
    return env, askpass


def ssh_opts(password: str):
    opts = ["-o", "StrictHostKeyChecking=no", "-o", "ConnectTimeout=8"]
    if not password:
        opts.extend(["-o", "BatchMode=yes"])
    return opts


def load_file_bytes(rel_path: str) -> bytes:
    local_path = os.path.join(REPO_ROOT, rel_path.replace("/", os.sep))
    if os.path.isfile(local_path):
        with open(local_path, "rb") as fp:
            return fp.read().replace(b"\r\n", b"\n")
    url = f"{REPO_RAW}/{rel_path}"
    print(f"[*] Downloading {rel_path} ...")
    with urllib.request.urlopen(url, timeout=20) as resp:
        return resp.read().replace(b"\r\n", b"\n")


def run_ssh(host: str, cmd: str, env: dict, password: str) -> str:
    res = subprocess.run(
        ["ssh", *ssh_opts(password), f"root@{host}", cmd],
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    out = res.stdout.decode(errors="replace")
    if res.returncode != 0:
        raise RuntimeError(f"SSH command failed (exit {res.returncode}):\n{out}")
    return out


def scp_bytes(host: str, data: bytes, remote_path: str, env: dict, password: str) -> None:
    fd, tmp_path = tempfile.mkstemp()
    os.close(fd)
    try:
        with open(tmp_path, "wb") as fp:
            fp.write(data)
        res = subprocess.run(
            ["scp", "-O", *ssh_opts(password), tmp_path, f"root@{host}:{remote_path}"],
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        if res.returncode != 0:
            raise RuntimeError(f"SCP upload to {remote_path} failed:\n{res.stdout.decode(errors='replace')}")
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)


def do_install(host: str, env: dict, password: str) -> None:
    print(f"\n[*] Connecting to OpenWrt router at {host} ...")
    now_str = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    run_ssh(host, f'date -s "{now_str}" >/dev/null 2>&1 || true', env, password)

    for rel, dst in FILES_TO_DEPLOY:
        data = load_file_bytes(rel)
        if dst == "/etc/led_futuristic.conf":
            # Stage default config safely; install.sh preserves an existing /etc/led_futuristic.conf
            exists = run_ssh(host, "[ -f /etc/led_futuristic.conf ] && echo YES || echo NO", env, password).strip()
            target = "/etc/led_futuristic.conf.default" if exists == "YES" else "/etc/led_futuristic.conf"
            scp_bytes(host, data, target, env, password)
        else:
            scp_bytes(host, data, dst, env, password)

    print("[*] Running installer on router...")
    out = run_ssh(host, "sh /tmp/led_install.sh && rm -f /tmp/led_install.sh", env, password)
    print(out)


def do_uninstall(host: str, env: dict, password: str) -> None:
    data = load_file_bytes("uninstall.sh")
    scp_bytes(host, data, "/tmp/led_uninstall.sh", env, password)
    print(run_ssh(host, "sh /tmp/led_uninstall.sh && rm -f /tmp/led_uninstall.sh", env, password))


def main() -> int:
    parser = argparse.ArgumentParser(description="1-Click JIDU OpenWrt Futuristic LED Installer")
    parser.add_argument("--host", help="Router IP address (auto-detected if omitted)")
    parser.add_argument("--password", help="Router root password (leave empty if none)")
    parser.add_argument("--uninstall", action="store_true", help="Uninstall from router")
    parser.add_argument("--status", action="store_true", help="Show live led_ctl status")
    parser.add_argument("--demo", action="store_true", help="Run full LED demo on router")
    parser.add_argument("-y", "--yes", action="store_true", help="Non-interactive install")
    args = parser.parse_args()

    if not shutil.which("ssh") or not shutil.which("scp"):
        print("[-] OpenSSH client ('ssh' / 'scp') was not found in PATH.")
        return 1

    print("==============================================================")
    print("  JIDU OpenWrt Futuristic Cyber-Aura & Safety LED Installer")
    print("==============================================================\n")

    default_gw = detect_gateway()
    interactive = not (args.yes or args.uninstall or args.status or args.demo or args.host is not None)

    host = args.host or (input(f"Router IP [{default_gw}]: ").strip() if interactive else default_gw) or default_gw
    password = args.password if args.password is not None else (
        getpass.getpass(f"Root password for {host} (press Enter if none): ") if interactive else ""
    )

    action = "install"
    if args.uninstall:
        action = "uninstall"
    elif args.status:
        action = "status"
    elif args.demo:
        action = "demo"
    elif interactive:
        print("\nChoose an action:")
        print("  1) Install / Update Futuristic LED Suite  [Default]")
        print("  2) Show live LED & health status (led_ctl status)")
        print("  3) Play full LED showcase demo (led_ctl demo)")
        print("  4) Uninstall & restore stock LEDs")
        choice = input("Select [1-4]: ").strip() or "1"
        action = {"1": "install", "2": "status", "3": "demo", "4": "uninstall"}.get(choice, "install")

    env, askpass = make_ssh_env(password)
    try:
        if action == "install":
            do_install(host, env, password)
        elif action == "uninstall":
            do_uninstall(host, env, password)
        elif action == "status":
            print(run_ssh(host, "led_ctl status", env, password))
        elif action == "demo":
            print("[*] Playing LED demo on router...")
            print(run_ssh(host, "led_ctl demo", env, password))
    except Exception as exc:
        print(f"\n[-] Error: {exc}")
        if interactive:
            input("\nPress Enter to exit...")
        return 1
    finally:
        if askpass and os.path.exists(askpass):
            os.remove(askpass)

    if interactive:
        input("\nDone! Press Enter to close...")
    return 0


if __name__ == "__main__":
    sys.exit(main())

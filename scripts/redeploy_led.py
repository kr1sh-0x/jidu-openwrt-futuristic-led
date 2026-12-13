#!/usr/bin/env python3
"""Deploy or update JIDU Futuristic Cyber-Aura & Safety LED Suite from a Windows/Linux/macOS PC over SSH."""
import datetime
import getpass
import os
import platform
import subprocess
import sys
import tempfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def get_active_gateway():
    if platform.system() == 'Windows':
        cmd = (
            "(Get-NetRoute -DestinationPrefix '0.0.0.0/0' | "
            "Where-Object { $_.InterfaceAlias -match 'Ethernet|Wi-Fi' } | "
            "Sort-Object RouteMetric | Select-Object -First 1).NextHop"
        )
        gw = subprocess.check_output(['powershell', '-NoProfile', '-Command', cmd]).decode().strip()
        if gw:
            return gw
    return '192.168.1.1'


def main():
    gw = sys.argv[1] if len(sys.argv) > 1 else get_active_gateway()
    pw = sys.argv[2] if len(sys.argv) > 2 else getpass.getpass(f"Router root password for {gw} (leave empty if none): ")

    env = os.environ.copy()
    askpass = None
    if pw:
        if platform.system() == 'Windows':
            fd, askpass = tempfile.mkstemp(suffix='.cmd')
            os.close(fd)
            with open(askpass, 'w') as f:
                f.write(f"@echo off\necho {pw}\n")
        else:
            fd, askpass = tempfile.mkstemp(suffix='.sh')
            os.close(fd)
            with open(askpass, 'w') as f:
                f.write(f"#!/bin/sh\necho '{pw}'\n")
            os.chmod(askpass, 0o700)
        env['SSH_ASKPASS'] = askpass
        env['SSH_ASKPASS_REQUIRE'] = 'force'
        env['DISPLAY'] = '1'

    try:
        print(f"[*] Deploying Futuristic Cyber-Aura + Safety LED Suite to {gw}...")
        now_str = datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        subprocess.run(
            ['ssh', '-o', 'StrictHostKeyChecking=no', '-o', 'ConnectTimeout=8', f'root@{gw}', f'date -s "{now_str}" >/dev/null'],
            env=env, check=True,
        )
        for src_rel, dst in [
            (os.path.join('config', 'led_futuristic.conf'), '/etc/led_futuristic.conf'),
            (os.path.join('src', 'led_monitor.sh'), '/usr/bin/led_monitor.sh'),
            (os.path.join('src', 'led_ctl'), '/usr/bin/led_ctl'),
            ('install.sh', '/tmp/led_install.sh'),
        ]:
            data = open(os.path.join(REPO_ROOT, src_rel), 'rb').read().replace(b'\r\n', b'\n')
            tfd, tpath = tempfile.mkstemp()
            os.close(tfd)
            with open(tpath, 'wb') as tf:
                tf.write(data)
            subprocess.run(['scp', '-O', '-o', 'StrictHostKeyChecking=no', tpath, f'root@{gw}:{dst}'], env=env, check=True)
            os.remove(tpath)

        out = subprocess.check_output(
            ['ssh', '-o', 'StrictHostKeyChecking=no', f'root@{gw}', 'sh /tmp/led_install.sh && rm -f /tmp/led_install.sh'],
            env=env,
        ).decode()
        print(out)
    finally:
        if askpass and os.path.exists(askpass):
            os.remove(askpass)


if __name__ == '__main__':
    main()

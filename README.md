# JIDU AX6000 Futuristic Cyber-Aura & Device Safety LED Engine for OpenWrt

A lightweight, flash-safe (`0%` continuous NAND writes), collision-free **7-color RGB LED monitor** and CLI controller (`led_ctl`) built for **Reliance JioRouter / AirFiber AX6000 (`JIDU`)** routers running OpenWrt (`6101`, `6j01`, `6j11`, `6801`) — or any OpenWrt router with `red` / `green` / `blue` status LEDs.

> [!WARNING]
> **Educational & Research Purpose Only:** Use this repository strictly for educational purposes and only on hardware you personally own or have explicit permission to modify. Provided **"AS IS"** with no warranty or liability — see [DISCLAIMER.md](DISCLAIMER.md) and [LICENSE](LICENSE).

---

## Key Features

- **7-Color Futuristic Cyber-Aura:** Uses hardware combinations of `red`, `green`, and `blue` status LEDs (`Red`, `Green`, `Blue`, `Amber`, `Cyan`, `Purple/Pink`, `White`, `Off`).
- **Route & Traffic Awareness:** Instant visual distinction between **Ethernet/PPPoE WAN**, **Heavy Download/Upload/Duplex**, **USB Tethering (`usb0`)**, **Mobile Wi-Fi Hotspot Client (`wwan`)**, **PPPoE Session Down**, **No Internet**, and **WAN Cable Unplugged**.
- **Active Device Safety Guard (`3s` Danger / `30s` Safe Heartbeat):**
  - Continuously monitors **CPU & Wi-Fi thermal sensors**, **RAM pressure**, **CPU load**, and **`/overlay` flash usage**.
  - Pulses a brief **"System Safe"** aura every **`30s`** when everything is healthy, and alerts **every `3s`** with distinct fault colors if overheating (`>= 75°C`), low on RAM (`>= 80%`), or overloaded.
- **Peer-Aware Ethernet Speed-Drop Detection (`ethtool`):**
  - Reads each peer's advertised capabilities (`Link partner advertised link modes`) on `wan` and `lan1`–`lan4` so **100 Mbps-only devices do NOT trigger false warnings at `100M`**, while alerting immediately with distinct colors on **`1000M → 10M`**, **`1000M → 100M`**, and **`100M → 10M`** drops.
- **Silent Auto-Activated Service & Device Hooks (`NOT_SETUP` until installed/connected):**
  - Automatically activates timed LED checks **only once actually set up** on the router or LAN: **VPN** (`2.5 min`), **AdGuard Home** (`3 min`), **USB Storage** (`3.5 min`), **Homelab** (`4 min`), **AP Backhaul** (`4.5 min`), **CCTV / NVR** (`5 min`), **DDNS** (`6 min`), plus **Wi-Fi Radio/DFS drop (`9s`)**, **High Ping/Packet Loss (`29s`)**, and **NTP Unsynced (`43s`)**.
- **Collision-Free Scheduler (`MIN_EVENT_GAP_S=4`s):** Staggered timer phases and a strict 4-second slot spacing ensure no two animations ever overlap or cut each other off.
- **Night Stealth (`23:00–05:00`):** Turns all LEDs completely OFF overnight (gated on NTP time verification so no-RTC offline reboots never go dark accidentally), with an optional `120 ms` safety emergency blip only during critical overheat/RAM overload.
- **Hardware & Flash Safe:** All runtime state, lock files, port peaks, and logs stay in RAM (`/tmp` `tmpfs`). Tested on OpenWrt `25.12.6` (`MT7986A`): `~1.6 MB` RAM, `~0–1%` CPU, `97%` CPU idle, zero LED lifespan wear.

---

## Supported Devices

| Family | Hardware | Supported Models |
| :--- | :--- | :--- |
| **`6101` / `6j01`** | MediaTek MT7986A (`filogic`) | `JIDU6101`, `JIDU6201`, `JIDU6401`, `JIDU6601`, `JIDU6701`, `JIDU6801` |
| **`6j11`** | Qualcomm IPQ9574 (`ipq95xx`) | `JIDU6111`, `JIDU6411`, `JIDU6611`, `JIDU6711`, `JIDU6811`, `JIDU6911` |
| Generic RGB | Any OpenWrt 3-LED RGB router | Any board with `red`/`green`/`blue` sysfs LEDs |

---

## Installation

### Method 1: One-Line Install Directly on the Router (SSH)
SSH into your OpenWrt router (`ssh root@192.168.1.1`) and run:

```sh
sh -c "$(wget -qO- https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/install.sh)"
```
*(Works with `curl -fsSL` or `uclient-fetch` as well; automatically detects `apk` on OpenWrt `25.12+`/SNAPSHOT or `opkg` on `24.10`/older, installs tiny `ethtool`, sets up `/etc/init.d/led_monitor`, preserves files in `/etc/sysupgrade.conf`, and starts immediately.)*

### Method 2: 1-Click Standalone Python Installer (Windows / macOS / Linux PC)
Download just [**jidu_led_installer.py**](https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/jidu_led_installer.py) (no `git clone` or `pip install` needed — uses Python standard library + OpenSSH) and double-click it, or run:

```sh
python3 jidu_led_installer.py
```
*(Auto-detects your router gateway, fetches the latest scripts from GitHub, installs/updates everything cleanly, or lets you check `status`, run `demo`, or `uninstall` in one click. CLI flags `--host`, `--password`, `--status`, `--demo`, `--uninstall`, and `-y` are also supported.)*

### Method 3: Deploy From Cloned Repo
```sh
git clone https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led.git
cd jidu-openwrt-futuristic-led
python3 scripts/redeploy_led.py 192.168.1.1
```

### Method 4: Offline Manual Install
Copy `src/led_monitor.sh` -> `/usr/bin/led_monitor.sh`, `src/led_ctl` -> `/usr/bin/led_ctl`, `config/led_futuristic.conf` -> `/etc/led_futuristic.conf`, and run `sh install.sh` inside the copied directory.

---

## Complete RGB Color & Timing Reference

### 1. Continuous Ambient Internet & Traffic States
| State | RGB Color & Pattern | When It Glows |
| :--- | :--- | :--- |
| **`wan_idle`** | **Emerald Green** solid + **Cyan** packet shimmer | Normal WAN/PPPoE online (`< 500 KB/s`) |
| **`wan_download`** | **Electric Cyan** + **White** RX hyper-flicker | Heavy Download `>= 500 KB/s` |
| **`wan_upload`** | **Neon Purple/Pink** + **White** TX hyper-flicker | Heavy Upload `>= 500 KB/s` |
| **`wan_duplex`** | **Cyan ↔ White** rapid alternating pulse | Heavy Simultaneous DL + UL `>= 500 KB/s` |
| **`usb_idle`** | **Electric Blue** solid + **Cyan** packet burst | USB Mobile Tethering (`usb0`) active (`< 500 KB/s`) |
| **`usb_active`** | **Blue ↔ Cyan** fast shimmer | USB Mobile Tethering heavy traffic `>= 500 KB/s` |
| **`wwan_idle`** | **Electric Indigo/Violet** (**Blue** + **Red** burst) | Mobile Wi-Fi Hotspot Client (`wwan`), `< 500 KB/s` |
| **`wwan_active`** | **Purple ↔ Cyan** fast shimmer | Mobile Wi-Fi Hotspot heavy traffic `>= 500 KB/s` |
| **`pppoe_down`** | **Amber Blinking** (`600 ms` on/off) | WAN cable plugged, PPPoE session down |
| **`no_internet`** | **Solid Red** | WAN/PPPoE connected, upstream ISP/DNS unreachable |
| **`wan_unplugged`** | **Red Blinking** (`500 ms` on/off) | WAN Ethernet cable unplugged |
| **`night_stealth`** | **All LEDs OFF** | `23:00–05:00` (NTP-verified) while system is safe |

### 2. Device Safety Timers (Always Active)
| ID | Trigger Condition | Color Sequence | Interval |
| :--- | :--- | :--- | :--- |
| **`safe_ok`** | Temp `< 75°C`, RAM `< 80%`, CPU `< 85%`, Flash `< 85%` | **Green → Cyan → White → Cyan → Green** | **Every `30 sec`** |
| **`heat_warn`** | Max CPU / Wi-Fi sensor `>= 75°C` | **Red ↔ Amber** thermal surge strobe | **Every `3 sec`** |
| **`ram_warn`** | RAM used `>= 80%` | **Amber ↔ Neon Purple** pressure strobe | **Every `3 sec`** |
| **`crit_both`** | Temp `>= 75°C` **AND** RAM `>= 80%` | **Red → White → Amber** emergency triple strobe | **Every `3 sec`** |
| **`sys_warn`** | CPU load `>= 85%` or `/overlay >= 85%` | **White ↔ Amber** stress pulse | **Every `3 sec`** |
| Night Blip | Overheat / High RAM during `23:00–05:00` | Ultra-brief `120 ms` **Red-Amber** blip | **Every `15 sec`** |

### 3. Hardware, Cable, Radio & Latency Faults
| ID | Trigger Condition | Color Sequence | Interval |
| :--- | :--- | :--- | :--- |
| **`wifi_radio_down`** | Enabled AP Wi-Fi radio stopped / DFS drop | **White ↔ Purple ↔ Red** | **Every `9 sec`** |
| **`link_1000to10`** | `1000M`-capable device dropped to `10M` | **Red → Amber → White → Red** | **Every `11 sec`** |
| **`link_1000to100`** | `1000M`-capable device dropped to `100M` | **Amber → Off → Amber → White** | **Every `13 sec`** |
| **`link_100to10`** | `100M`-max device dropped to `10M` *(quiet at `100M`)* | **Amber ↔ Cyan → Off** | **Every `15 sec`** |
| **`latency_warn`** | Ping `>= 150 ms` or packet loss `>= 34%` | **Green → Amber → Green → Amber** | **Every `29 sec`** |
| **`ntp_warn`** | Online `> 120s` and clock unsynced | **Blue ↔ Amber** | **Every `43 sec`** |

### 4. Auto-Activated Services (`NOT_SETUP` Until Configured/Detected)
| Service | Live / Healthy Pattern | Live Timer | Offline / Alert Pattern | Alert Timer |
| :--- | :--- | :--- | :--- | :--- |
| **VPN** (`wg*`/`tun*`/`tailscale`/`zerotier`) | **Cyan → Blue → Purple → Cyan** | **Every `2.5 min`** | **Purple ↔ White ↔ Red** | **Every `23s`** + instant |
| **AdGuard Home** (local / DNS forwarder / DHCP) | **Purple → Cyan → Green → Cyan → Purple** | **Every `3 min`** | **Neon Purple ↔ Red** | **Every `3 min`** + instant |
| **USB Storage** (`/dev/sd*` or `/mnt/*`) | **Blue → Green → White → Green** | **Every `3.5 min`** | **Blue ↔ Amber ↔ Red** | **Every `19s`** + instant |
| **Homelab** (`dockerd`/NAS/Proxmox/DHCP) | **Blue → White → Cyan → Blue** | **Every `4 min`** | **Amber ↔ Blue → Red** | **Every `4 min`** + instant |
| **AP Backhaul** (Dumb AP gateway link) | **Green → Blue → White → Green** | **Every `4.5 min`** | **Red ↔ Blue ↔ Amber** | **Every `17s`** + instant |
| **CCTV / NVR** (NVR/camera DHCP or MAC) | **White ↔ Cyan** | **Every `5 min`** | **Red ↔ Purple** | **Every `5 min`** + instant |
| **DDNS** (`/etc/config/ddns` enabled) | **Cyan → Green → White → Cyan** | **Every `6 min`** | **Cyan ↔ Amber ↔ Red** | **Every `37s`** + instant |

### 5. Instant Network Events
- **Boot / Service Wakeup (`boot`):** **Blue → Cyan → White → Purple → Green**
- **New Device Joined (`newdev`):** **Cyan → White → Blue → Cyan → Green**
- **Device Disconnected (`leftdev`):** **Amber → Purple → Off** (x2)

---

## CLI Control (`led_ctl`)

```sh
led_ctl status                  # View live WAN/traffic/temp/RAM/port speeds & active services
led_ctl demo                    # Showcase all 26 animations live
led_ctl test safe_ok            # Test any individual animation
led_ctl stealth on|off|auto     # Override or restore automatic 23:00-05:00 Night Stealth
```

Edit `/etc/led_futuristic.conf` to customize thresholds, schedule hours, or optional explicit IP/MAC targets, then run `/etc/init.d/led_monitor restart`.

---

## Uninstall

```sh
sh -c "$(wget -qO- https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/uninstall.sh)"
```

---

## Copyright, License & Disclaimer

- **Copyright:** `Copyright (c) 2026 kr1sh-0x` — Licensed under the [MIT License](LICENSE). Any fork or redistribution must retain the copyright notice and license terms.
- **Educational Purpose Only:** This project is created solely for educational, hobbyist, and personal research purposes. You assume all responsibility for modifying your own device. See [DISCLAIMER.md](DISCLAIMER.md) for full terms and non-affiliation notice.

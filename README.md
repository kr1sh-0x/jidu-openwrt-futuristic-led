# JIDU Router Futuristic RGB LED Indicator (OpenWrt)

[![OpenWrt](https://img.shields.io/badge/OpenWrt-23.05%20%7C%2024.10%20%7C%2025.12%2B%20%7C%20SNAPSHOT-00B5E2?logo=openwrt&logoColor=white)](https://openwrt.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/kr1sh-0x/jidu-openwrt-futuristic-led?label=Release)](https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led/releases)
[![GitHub Stars](https://img.shields.io/github/stars/kr1sh-0x/jidu-openwrt-futuristic-led?style=social)](https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led/stargazers)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-kr1sh0x-FFDD00?logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/kr1sh0x)

**Turn your JioRouter AX6000 (`JIDU`) light into a smart, futuristic 7-color mixed RGB LED indicator on OpenWrt!**

Instead of a boring single-color light, your router blends its Red, Green, and Blue LEDs into **smooth futuristic RGB animations and mixed color patterns** (`Green`, `Blue`, `Red`, `Amber/Yellow`, `Cyan`, `Purple/Pink`, `White`, and `Off`) so you can see everything your router is doing **at a glance**:

- **Internet & Speed Colors:** **Green** when internet is normal, **Neon Cyan** on heavy downloads, **Neon Purple/Pink** on heavy uploads, **Blue** on mobile USB tethering, **Violet** on mobile Wi-Fi hotspot, and **Red** when internet drops or the cable is unplugged.
- **Router Safety Alerts:** Pulses a calm **Green → Cyan → White** heartbeat every `30s` when temperature & RAM are safe, and flashes clear **Red / Amber / Purple** alerts every `3s` if your router is overheating (`75°C+`), running low on RAM (`80%+`), or a Gigabit Ethernet cable slows down.
- **Cool Event Ripples & Night Mode:** Plays futuristic color waves whenever a device connects or leaves, checks AdGuard/Homelab/CCTV/VPN automatically (only when set up), and turns **completely OFF at night (`11 PM – 5 AM`)** so it never disturbs your sleep.

Works on **all JIDU OpenWrt routers** (`6101`, `6201`, `6401`, `6601`, `6701`, `6801`, `6111`, `6411`, `6611`, `6711`, `6811`, `6911`) as well as any OpenWrt router with Red/Green/Blue status LEDs.

> [!TIP]
> **Like this project?** If these futuristic LED animations look cool on your router, please click **Star ⭐** at the top right so more JIDU & OpenWrt users can find it!

> [!WARNING]
> **Educational & Research Purpose Only:** Use this repository strictly for educational purposes and only on hardware you personally own or have explicit permission to modify. Provided **"AS IS"** with no warranty or liability — see [DISCLAIMER.md](DISCLAIMER.md) and [LICENSE](LICENSE).

---

## Key Features (Under the Hood)

- **7-Color Mixed RGB Animations:** Blends hardware `red`, `green`, and `blue` status LEDs smoothly with zero flicker conflicts.
- **Route & Traffic Awareness:** Shows different colors for Ethernet/PPPoE WAN, Heavy Download/Upload/Duplex (`>= 500 KB/s`), USB Tethering (`usb0`), Mobile Wi-Fi Hotspot (`wwan`), PPPoE down, No Internet, and Unplugged WAN.
- **Device Health & Safety Guard (`3s` Alert / `30s` Safe Pulse):** Watches CPU & Wi-Fi temperatures, RAM usage, CPU load, and flash storage.
- **Smart Ethernet Cable Speed Check (`ethtool`):** Checks what max speed each plugged-in device actually supports so normal `100 Mbps` devices never cause false alarms, while warning immediately if a `1000 Mbps` device drops to `100M`/`10M` or a `100M` device drops to `10M`.
- **Auto-Activated Add-On Timers (Silent Until Set Up):** Checks **VPN** (`2.5 min`), **AdGuard Home** (`3 min`), **USB Drive** (`3.5 min`), **Homelab** (`4 min`), **AP Backhaul** (`4.5 min`), **CCTV** (`5 min`), **DDNS** (`6 min`), **Guest Wi-Fi Client** (`1s` **Solid Purple** every `61s` when a guest is connected), plus **Wi-Fi radio** (`9s`), **high ping/packet loss** (`29s`), and **clock sync** (`43s`).
- **No Overlapping Animations:** Uses a 4-second spacing queue so two LED notifications never clash at the same second.
- **Auto Night Off (`11 PM – 5 AM`):** Keeps all LEDs off overnight after your router syncs real internet time (with an optional tiny emergency blip only if overheating or RAM overload happens).
- **Safe for Router Hardware & Flash:** Uses only RAM (`/tmp`), `~1.6 MB` memory, `~0–1%` CPU (`97%` idle), and zero continuous flash writes.

---

## Supported Devices

| Family | Hardware | Supported Models |
| :--- | :--- | :--- |
| **`6101` / `6j01`** | MediaTek MT7986A (`filogic`) | `JIDU6101`, `JIDU6201`, `JIDU6401`, `JIDU6601`, `JIDU6701`, `JIDU6801` |
| **`6j11`** | Qualcomm IPQ9574 (`ipq95xx`) | `JIDU6111`, `JIDU6411`, `JIDU6611`, `JIDU6711`, `JIDU6811`, `JIDU6911` |
| Generic RGB | Any OpenWrt 3-LED RGB router | Any board with `red`/`green`/`blue` sysfs LEDs |

---

## Before You Start (No Coding Needed!)

Make sure these 3 things are ready:
1. Your router is already running **OpenWrt** and is reachable from your PC (over Wi-Fi or Ethernet, typically at `192.168.1.1`).
2. You know your OpenWrt **`root` password** (if you never set one, leave it blank and just press **Enter**).
3. Your router (or PC, for Method 1) has an active internet connection so `ethtool` (~96 KiB) and the script files can be fetched.

---

## Installation (Pick Any 1 Method Below)

### Method 1: Easiest — 1-Click Python Installer (Windows / Mac / Linux, No Coding Needed)

You only need **one file** — no `git` and no extra Python libraries (`pip`) required.

1. **Check Python 3 & SSH on your PC:**
   - **Windows 10/11:** OpenSSH (`ssh`/`scp`) is built in. If Python 3 isn't installed yet, open **PowerShell** and run:
     ```powershell
     winget install Python.Python.3.12
     ```
     *(After installing, close PowerShell and open a new window.)*
   - **macOS / Linux:** Both `python3` and `ssh` are already built in (or install Python from https://www.python.org).
2. **Download the 1-click installer:**
   - Click [**jidu_led_installer.py**](https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/jidu_led_installer.py), press **`Ctrl + S`** (or right-click the link → **Save link as...**), and save it as `jidu_led_installer.py` (for example in your `Downloads` folder).
3. **Run it:**
   - **Windows:** Double-click `jidu_led_installer.py` — or open PowerShell in `Downloads` and type:
     ```powershell
     py jidu_led_installer.py
     ```
   - **macOS / Linux:**
     ```sh
     python3 jidu_led_installer.py
     ```
4. **Follow the 3 prompts on screen:**
   - **Router IP:** Press **Enter** to accept the auto-detected IP (or type your router IP like `192.168.1.1`).
   - **Root password:** Type your OpenWrt admin/root password and press **Enter** *(note: characters stay invisible while typing for security; if no password is set, just press **Enter**)*.
   - **Choose an action:** Type **`1`** (or just press **Enter**) to **Install / Update Futuristic LED Suite**.
5. **Done!** Within ~5 seconds your router LED will sweep **Blue → Cyan → White → Purple → Green** and print live status. You can double-click `jidu_led_installer.py` again anytime to check **2) Status**, play **3) Full Demo**, or **4) Uninstall**.

<details>
<summary>Optional: Silent 1-command flags for Method 1</summary>

```sh
python3 jidu_led_installer.py --host 192.168.1.1 --password YOUR_PW -y
python3 jidu_led_installer.py --host 192.168.1.1 --status
python3 jidu_led_installer.py --host 192.168.1.1 --demo
python3 jidu_led_installer.py --host 192.168.1.1 --uninstall
```
</details>

---

### Method 2: 1-Line Copy-Paste Inside Router SSH (No Python Needed)

If you don't want to install Python on your PC:

1. Open **Windows Terminal / PowerShell** (or Terminal on Mac/Linux, or **PuTTY** on Windows).
2. Connect to your router:
   ```sh
   ssh root@192.168.1.1
   ```
   *(If asked `Are you sure you want to continue connecting (yes/no)?`, type **`yes`** and press **Enter**. Then enter your root password.)*
3. Copy and paste this **single line** and press **Enter**:
   ```sh
   sh -c "$(wget -qO- https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/install.sh)"
   ```
   *(If your build uses `curl` or `uclient-fetch` instead of `wget`, run one of these:)*
   ```sh
   sh -c "$(curl -fsSL https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/install.sh)"
   ```
   ```sh
   sh -c "$(uclient-fetch -qO- https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/install.sh)"
   ```
4. Wait ~5 seconds. The installer automatically picks `apk` (OpenWrt `25.12+` / SNAPSHOT) or `opkg` (`24.10` / older), installs tiny `ethtool`, enables `/etc/init.d/led_monitor`, adds files to `/etc/sysupgrade.conf`, starts the LED engine, and prints `led_ctl status`.

---

### Method 3: Download Full ZIP / Git Clone (Great If Your Router Has No Internet Yet)

1. At the top of this GitHub page, click the green **`<> Code`** button → **`Download ZIP`**, and extract the ZIP folder (or run `git clone https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led.git`).
2. **Easiest way from the extracted folder:** Double-click **`jidu_led_installer.py`** inside the folder (or run `python3 scripts/redeploy_led.py 192.168.1.1`). Because the files are already inside the folder, **neither the PC nor the router needs internet** to push them!
3. **Manual WinSCP / `scp` way (no Python):**
   - Upload `src/led_monitor.sh`, `src/led_ctl`, `config/led_futuristic.conf`, and `install.sh` (keeping folder layout `src/`, `config/`, `install.sh`) into `/tmp/led_pkg/` on the router using **WinSCP** (SCP mode) or:
     ```sh
     scp -O -r config src install.sh root@192.168.1.1:/tmp/led_pkg/
     ```
   - Then run via SSH:
     ```sh
     sh /tmp/led_pkg/install.sh && rm -rf /tmp/led_pkg
     ```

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
| **Guest Wi-Fi Client** (`Guest*` SSID active, `guest_active`) | **Solid Purple (`1 full sec`)** | **Every `61s`** *(non-conflicting prime)* | — *(silent when 0 guests)* | — |

### 5. Instant Network Events
- **Boot / Service Wakeup (`boot`):** **Blue → Cyan → White → Purple → Green**
- **New Device Joined (`newdev`):** **Cyan → White → Blue → Cyan → Green**
- **Device Disconnected (`leftdev`):** **Amber → Purple → Off** (x2)

---

## CLI Control (`led_ctl`)

```sh
led_ctl status                  # View live WAN/traffic/temp/RAM/port speeds & active services
led_ctl demo                    # Showcase all 27 animations live
led_ctl test safe_ok            # Test any individual animation
led_ctl stealth on|off|auto     # Override or restore automatic 23:00-05:00 Night Stealth
```

## Customizing Settings & Monitoring Devices (No Coding Required)

Open `/etc/led_futuristic.conf` on your router (`vi /etc/led_futuristic.conf` or edit with **WinSCP**), adjust any option, then apply changes:
```sh
/etc/init.d/led_monitor restart
```

Common things you can customize in plain text:
```sh
NIGHT_START=23                          # Night Stealth start hour (23 = 11:00 PM)
NIGHT_END=5                             # Night Stealth end hour (5 = 5:00 AM)
TEMP_WARN_C=75                          # Overheat alert threshold in Celsius
RAM_WARN_PCT=80                         # High RAM alert threshold (%)
CCTV_TARGETS="192.168.1.101"            # Optional: pin specific CCTV camera IP or MAC
ADGUARD_TARGETS="192.168.1.50:3000"     # Optional: pin external AdGuard Home IP:port
HOMELAB_TARGETS="192.168.1.60"          # Optional: pin Proxmox / NAS / Homelab IP
MIN_PORT_SPEEDS="wan:1000"              # Optional: always require 1000M on WAN port
```
*(Note: Local **AdGuard Home**, **VPN** (`wg*`/`tun*`/`tailscale`/`zerotier`), **USB drives**, **DDNS**, **Dumb AP backhaul**, and DHCP devices named `cam`/`cctv`/`nvr`/`hikvision`/`tapo`/`homelab`/`proxmox`/`truenas`/`adguard` are detected automatically—no editing needed!)*

---

## Troubleshooting & FAQ

- **Windows says `python was not found`:** Use `py jidu_led_installer.py` in PowerShell, or turn off Microsoft Store `python.exe` aliases in **Settings → Apps → Advanced app settings → App execution aliases**.
- **SSH warns `REMOTE HOST IDENTIFICATION HAS CHANGED`:** Run `ssh-keygen -R 192.168.1.1` in PowerShell/Terminal (use your actual router IP) and retry.
- **LEDs stayed ON after 11:00 PM (`23:00`):** Night Stealth intentionally waits for NTP internet clock sync (`NIGHT_REQUIRE_NTP=1`) so offline routers don't turn dark at boot. Run `led_ctl status` (`NIGHT=1` when active) or test manually with `led_ctl stealth on` / `led_ctl stealth auto`.
- **Will upgrading OpenWrt (`sysupgrade`) erase this?** No — `install.sh` automatically registers all 5 LED files inside `/etc/sysupgrade.conf` so your configuration survives firmware upgrades.
- **Check live logs anytime:** Run `logread -e led_monitor` over SSH.

---

## Report a Bug / Request a Feature

Found an issue on your router or want support for a new router/service?
- **Report a Bug / Issue:** [Open a Bug Report](https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led/issues/new?template=bug_report.yml)
- **Request a Feature / New Model:** [Open a Feature Request](https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led/issues/new?template=feature_request.yml)
- **All Issues:** https://github.com/kr1sh-0x/jidu-openwrt-futuristic-led/issues

*(When reporting an issue, please include your router model, OpenWrt version, `led_ctl status` output, and `logread -e led_monitor`.)*

---

## Uninstall

**Via 1-Click Python file:** Run `jidu_led_installer.py` and select **`4) Uninstall & restore stock LEDs`** (or `--uninstall`).

**Or via 1-line SSH command on the router:**
```sh
sh -c "$(wget -qO- https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main/uninstall.sh)"
```

---

## Support / Donate

This project is **100% free and open-source** under the MIT License. If it helped make your JIDU / OpenWrt setup cleaner and you would like to leave an optional appreciation tip:

* **Buy Me a Coffee:** https://buymeacoffee.com/kr1sh0x
* **UPI (India):**
  ```text
  playbox@axl
  ```
  *(Works with GPay, PhonePe, Paytm, BHIM, or any UPI app.)*

> **Voluntary Tip Notice:** All software here is free without payment. Any donation via Buy Me a Coffee or UPI is strictly a **voluntary, non-refundable gift/tip**—not a purchase of software, warranty, paid support, or service obligation. See [DISCLAIMER.md](DISCLAIMER.md).

---

## Copyright, License & Disclaimer

- **Copyright:** `Copyright (c) 2026 kr1sh-0x` — Licensed under the [MIT License](LICENSE). Any fork or redistribution must retain the copyright notice and license terms.
- **Educational Purpose Only:** This project is created solely for educational, hobbyist, and personal research purposes. You assume all responsibility for modifying your own device. See [DISCLAIMER.md](DISCLAIMER.md) for full terms and non-affiliation notice.

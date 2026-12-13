# Security & Privacy Policy

## Scope & Guarantees

This repository provides LED status and hardware health monitoring (`led_monitor.sh` + `led_ctl`) for OpenWrt routers. By design:

- **No Telemetry or External Uploads:** None of the scripts send device identifiers, MAC addresses, IP addresses, logs, or network data to any external server.
- **No Traffic Inspection:** Only interface byte counters (`/proc/net/dev`), link speeds (`ethtool`), local sensor readings (`/sys/class/thermal`, `/proc/meminfo`), and ICMP reachability checks (`1.1.1.1` / `8.8.8.8` / `9.9.9.9`) are used.
- **No Bootloader / Carrier / Bypass Modifications:** This repository contains **zero** bootloader flashers, stock exploit scripts, SIM/IMEI tools, or ISP restriction bypass utilities.
- **No Continuous Flash Wear:** Runtime state and lock files are stored solely in RAM (`/tmp` `tmpfs`).

## Reporting a Vulnerability

If you discover a shell injection issue, unintended privilege bug, or hardware safety flaw in any script in this repository, please open a **GitHub Security Advisory** (private report) or an issue without exposing sensitive personal device credentials.

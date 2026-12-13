#!/bin/sh
# One-Click Installer for JIDU OpenWrt Futuristic Cyber-Aura & Safety LED Suite
# Works on OpenWrt 23.05 / 24.10 (opkg) and OpenWrt 25.12+ / SNAPSHOT (apk)

set -e
export PATH="/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/kr1sh-0x/jidu-openwrt-futuristic-led/main}"
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd || echo "")"

echo "=============================================================="
echo "  JIDU AX6000 Futuristic Cyber-Aura & Safety LED Installer"
echo "=============================================================="

# 1. Install ethtool (96 KiB) if missing, for peer-aware Ethernet speed-drop detection
if ! command -v ethtool >/dev/null 2>&1; then
    echo "[*] Installing 'ethtool' for peer-aware Ethernet speed-drop detection..."
    if command -v apk >/dev/null 2>&1; then
        apk update >/dev/null 2>&1 || true
        apk add ethtool >/dev/null 2>&1 || echo "[!] Warning: could not install ethtool (speed-drop fallback to sysfs)"
    elif command -v opkg >/dev/null 2>&1; then
        opkg update >/dev/null 2>&1 || true
        opkg install ethtool >/dev/null 2>&1 || echo "[!] Warning: could not install ethtool (speed-drop fallback to sysfs)"
    fi
else
    echo "[+] ethtool already installed."
fi

fetch_file() {
    local rel="$1" dst="$2"
    if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/install.sh" ] && [ -f "$SCRIPT_DIR/$rel" ]; then
        cp -f "$SCRIPT_DIR/$rel" "$dst"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$dst" "$REPO_RAW/$rel" || { echo "[-] Download failed ($rel). Check router internet or use Method 3 (Offline ZIP)."; exit 1; }
    elif command -v uclient-fetch >/dev/null 2>&1; then
        uclient-fetch -qO "$dst" "$REPO_RAW/$rel" || { echo "[-] Download failed ($rel). Check router internet or use Method 3 (Offline ZIP)."; exit 1; }
    elif command -v curl >/dev/null 2>&1; then
        curl -fsSL "$REPO_RAW/$rel" -o "$dst" || { echo "[-] Download failed ($rel). Check router internet or use Method 3 (Offline ZIP)."; exit 1; }
    else
        echo "[-] No wget, uclient-fetch, or curl found to download $rel"
        exit 1
    fi
}

echo "[*] Installing engine, CLI controller, and configuration..."
fetch_file "src/led_monitor.sh" "/usr/bin/led_monitor.sh"
fetch_file "src/led_ctl" "/usr/bin/led_ctl"

if [ -f /etc/led_futuristic.conf ]; then
    echo "[*] Existing /etc/led_futuristic.conf preserved (saving new reference to /etc/led_futuristic.conf.default)."
    fetch_file "config/led_futuristic.conf" "/etc/led_futuristic.conf.default"
else
    fetch_file "config/led_futuristic.conf" "/etc/led_futuristic.conf"
fi

sed -i 's/\r$//' /usr/bin/led_monitor.sh /usr/bin/led_ctl /etc/led_futuristic.conf 2>/dev/null || true
chmod +x /usr/bin/led_monitor.sh /usr/bin/led_ctl

sh -n /usr/bin/led_monitor.sh
sh -n /usr/bin/led_ctl

# 2. Neutralize any legacy /root/led_status.sh or rogue custom LED init script (never touching stock /etc/init.d/led)
for svc in /etc/init.d/*led*; do
    [ -f "$svc" ] || continue
    b="$(basename "$svc")"
    case "$b" in
        led|led_monitor) continue ;;
        *)
            echo "[*] Disabling conflicting legacy LED service: $b"
            "$svc" stop >/dev/null 2>&1 || true
            "$svc" disable >/dev/null 2>&1 || true
            chmod -x "$svc" 2>/dev/null || true
            ;;
    esac
done

# 3. Create procd init service
cat << 'EOF' > /etc/init.d/led_monitor
#!/bin/sh /etc/rc.common
START=99
STOP=10
USE_PROCD=1

start_service() {
    procd_open_instance
    procd_set_param command /usr/bin/led_monitor.sh
    procd_set_param respawn
    procd_close_instance
}
EOF
chmod +x /etc/init.d/led_monitor

# 4. Preserve across OpenWrt sysupgrades
for p in /usr/bin/led_monitor.sh /usr/bin/led_ctl /etc/led_futuristic.conf /etc/init.d/led_monitor /etc/led_detected_targets; do
    grep -qxF "$p" /etc/sysupgrade.conf 2>/dev/null || echo "$p" >> /etc/sysupgrade.conf
done

# 5. Enable and start service
/etc/init.d/led_monitor enable
/etc/init.d/led_monitor restart
sleep 3

echo ""
echo "[+] Installation complete! Run 'led_ctl demo' to preview all colors or 'led_ctl status' anytime."
led_ctl status || true

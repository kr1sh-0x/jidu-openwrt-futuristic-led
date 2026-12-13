#!/bin/sh
# Clean Uninstaller for JIDU OpenWrt Futuristic Cyber-Aura & Safety LED Suite

export PATH="/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

echo "[*] Stopping and disabling led_monitor..."
if [ -x /etc/init.d/led_monitor ]; then
    /etc/init.d/led_monitor stop >/dev/null 2>&1 || true
    /etc/init.d/led_monitor disable >/dev/null 2>&1 || true
fi

rm -f /etc/init.d/led_monitor /usr/bin/led_monitor.sh /usr/bin/led_ctl
rm -f /tmp/led_monitor_state /tmp/led_monitor_anim.lock /tmp/led_stealth_override /tmp/led_port_peak_*

# Remove entries from /etc/sysupgrade.conf
if [ -f /etc/sysupgrade.conf ]; then
    for p in /usr/bin/led_monitor.sh /usr/bin/led_ctl /etc/led_futuristic.conf /etc/init.d/led_monitor /etc/led_detected_targets; do
        grep -vxF "$p" /etc/sysupgrade.conf > /tmp/sysup.tmp 2>/dev/null && mv /tmp/sysup.tmp /etc/sysupgrade.conf
    done
fi

# Restore stock green status LED or UCI system LEDs
for c in red green blue; do
    for d in /sys/class/leds/${c}:status; do
        [ -d "$d" ] || continue
        echo none > "$d/trigger" 2>/dev/null || true
        echo 0 > "$d/brightness" 2>/dev/null || true
    done
done
[ -d /sys/class/leds/green:status ] && echo 1 > /sys/class/leds/green:status/brightness 2>/dev/null || true
[ -x /etc/init.d/led ] && /etc/init.d/led restart >/dev/null 2>&1 || true

echo "[+] Uninstalled led_monitor cleanly. Note: /etc/led_futuristic.conf and /etc/led_detected_targets were kept (delete manually if not needed)."

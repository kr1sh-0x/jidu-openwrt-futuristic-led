#!/bin/sh
# Futuristic Cyber-Aura, Device Safety & Full-Service LED Engine
# Supports JIDU6101 / 6201 / 6401 / 6601 / 6701 (6j01) & JIDU6111 / 6411 / 6611 / 6811 / 6911 (6j11)

CONF_FILE="/etc/led_futuristic.conf"
OVERRIDE_FILE="/tmp/led_stealth_override"
STATE_FILE="/tmp/led_monitor_state"
LOCK_FILE="/tmp/led_monitor_anim.lock"
AUTO_CACHE_FILE="/etc/led_detected_targets"

# Defaults (overridden by /etc/led_futuristic.conf)
NIGHT_START=23
NIGHT_END=5
NIGHT_MODE="off"
NIGHT_CRITICAL_BLIP=0
NIGHT_SAFETY_BLIP=1
NIGHT_REQUIRE_NTP=1
TRAFFIC_DL_KBPS=500
TRAFFIC_UL_KBPS=500
MIN_EVENT_GAP_S=4

ENABLE_SAFETY_LED=1
TEMP_WARN_C=75
RAM_WARN_PCT=80
CPU_LOAD_WARN_PCT=85
FLASH_WARN_PCT=85
HEALTH_OK_INTERVAL=30
HEALTH_ALERT_INTERVAL=3

CHECK_ETH_SPEED_DROP=1
ETH_MONITOR_PORTS="wan lan1 lan2 lan3 lan4 eth1 eth2 eth3 eth4"
MIN_PORT_SPEEDS=""
LINK_DROP_1000_10_INTERVAL=11
LINK_DROP_1000_100_INTERVAL=13
LINK_DROP_100_10_INTERVAL=15

CHECK_WIFI_RADIO=1
WIFI_RADIO_INTERVAL=9

CHECK_LATENCY=1
PING_WARN_MS=150
LOSS_WARN_PCT=34
LATENCY_CHECK_INTERVAL=15
LATENCY_ALERT_INTERVAL=29

CHECK_NTP_SYNC=1
NTP_WARN_INTERVAL=43

AP_BACKHAUL_HOST=""
AP_BACKHAUL_INTERVAL=270
AP_BACKHAUL_ALERT_INTERVAL=17

ADGUARD_TARGETS=""
ADGUARD_INTERVAL=180
HOMELAB_TARGETS=""
HOMELAB_CHECKS=""
HOMELAB_INTERVAL=240
CCTV_TARGETS=""
CCTV_INTERVAL=300
VPN_INTERFACES=""
VPN_INTERVAL=150
VPN_ALERT_INTERVAL=23
USB_STORAGE_WARN_PCT=90
USB_DISK_INTERVAL=210
USB_DISK_ALERT_INTERVAL=19
DDNS_INTERVAL=360
DDNS_ALERT_INTERVAL=37
GUEST_CHECK_INTERVAL=61
GUEST_COUNT=0

BOOT_SWEEP=1

[ -f "$CONF_FILE" ] && . "$CONF_FILE"
[ -z "$HOMELAB_TARGETS" ] && [ -n "$HOMELAB_CHECKS" ] && HOMELAB_TARGETS="$HOMELAB_CHECKS"

WAN_DEV="$(uci -q get network.wan.device)"
[ -z "$WAN_DEV" ] && WAN_DEV="wan"
WAN_BASE_DEV="${WAN_DEV%%.*}"
WAN_PROTO="$(uci -q get network.wan.proto)"

PREV_STATE=""
FORCE_LED_REFRESH=0
ACTIVE_TARGET=""
ACTIVE_ROUTE_DEV=""
LAST_RX_BYTES=0
LAST_TX_BYTES=0
LAST_TRAFFIC_DEV=""
LAST_SAMPLE_TS=0
DL_KBPS=0
UL_KBPS=0

LAST_ANIM_TS=0
LAST_MICRO_TS=0
LAST_PING_TS=0
LAST_LAT_SAMPLE_TS=0
LAST_HEALTH_SAMPLE_TS=0
LAST_FLASH_SAMPLE_TS=0
LAST_ETH_PROBE_TS=0
LAST_CFG_REFRESH_TS=0
LAST_WRITE_TS=0
EXPECTED_AP_RADIOS=""

LAST_HEALTH_OK_TS=0
LAST_HEALTH_ALERT_TS=0
LAST_RADIO_ALERT_TS=0
LAST_LINK_1000_10_TS=0
LAST_LINK_1000_100_TS=0
LAST_LINK_100_10_TS=0
LAST_AP_IND_TS=0
LAST_USBDISK_IND_TS=0
LAST_VPN_IND_TS=0
LAST_LAT_ALERT_TS=0
LAST_DDNS_IND_TS=0
LAST_NTP_ALERT_TS=0
LAST_ADGUARD_IND_TS=0
LAST_HOMELAB_IND_TS=0
LAST_CCTV_IND_TS=0

TEMP_C=0
RAM_PCT=0
RAM_USED_MB=0
RAM_TOTAL_MB=0
CPU_LOAD_PCT=0
FLASH_PCT=0
HEALTH_STATUS="SAFE"
HEALTH_ALERT_ANIM=""

PING_MS=0
PING_LOSS=0
LATENCY_BAD=0
LINK_DROP_ANIM=""
LINK_DROP_DETAIL=""
LINK_PORTS_SUMMARY=""
WIFI_RADIO_BAD=0
WIFI_RADIO_DETAIL=""
NTP_OK=1

KNOWN_MACS=""
MISSING_MACS=""

ADGUARD_ENABLED=0
ADGUARD_STATE=1
HOMELAB_ENABLED=0
HOMELAB_STATE=1
CCTV_ENABLED=0
CCTV_STATE=1
VPN_ENABLED=0
VPN_STATE=1
USBDISK_ENABLED=0
USBDISK_STATE=1
USBDISK_SEEN_MOUNTS=""
AP_ENABLED=0
AP_STATE=1
DDNS_ENABLED=0
DDNS_STATE=1

AUTO_ADGUARD_MACS=""
AUTO_ADGUARD_HOSTS=""
AUTO_HOMELAB_MACS=""
AUTO_CCTV_MACS=""
[ -f "$AUTO_CACHE_FILE" ] && . "$AUTO_CACHE_FILE"

ONLINE=0
TARGET_STATE="wan_unplugged"
NET_DEV="$WAN_BASE_DEV"
TICK=0

CPU_CORES="$(grep -c '^processor' /proc/cpuinfo 2>/dev/null)"
[ -z "$CPU_CORES" ] || [ "$CPU_CORES" -lt 1 ] && CPU_CORES=4

msleep() {
    ucode -e "sleep($1);" >/dev/null 2>&1 || sleep 1
}

resolve_led() {
    local c="$1"
    if [ -d "/sys/class/leds/${c}:status" ]; then
        echo "${c}:status"
        return 0
    fi
    for d in /sys/class/leds/*"${c}"*; do
        [ -d "$d" ] || continue
        case "$(basename "$d")" in
            phy*|mt76*|ath*) continue ;;
            *) basename "$d"; return 0 ;;
        esac
    done
    echo "${c}:status"
}

RED_LED="$(resolve_led red)"
GREEN_LED="$(resolve_led green)"
BLUE_LED="$(resolve_led blue)"

led_sysfs() {
    case "$1" in
        red)   echo "/sys/class/leds/$RED_LED" ;;
        green) echo "/sys/class/leds/$GREEN_LED" ;;
        blue)  echo "/sys/class/leds/$BLUE_LED" ;;
        *)     echo "/sys/class/leds/$1:status" ;;
    esac
}

led_chan_off() {
    local p="$(led_sysfs "$1")"
    echo none > "$p/trigger" 2>/dev/null
    echo 0 > "$p/brightness" 2>/dev/null
}

led_chan_on() {
    local p="$(led_sysfs "$1")" maxb
    maxb="$(cat "$p/max_brightness" 2>/dev/null)"
    [ -z "$maxb" ] && maxb=1
    echo none > "$p/trigger" 2>/dev/null
    echo "$maxb" > "$p/brightness" 2>/dev/null
}

led_chan_timer() {
    local p="$(led_sysfs "$1")" on_ms="$2" off_ms="$3"
    echo timer > "$p/trigger" 2>/dev/null
    echo "$on_ms" > "$p/delay_on" 2>/dev/null
    echo "$off_ms" > "$p/delay_off" 2>/dev/null
}

led_chan_netdev() {
    local p="$(led_sysfs "$1")" dev="$2" rx="$3" tx="$4" interval="${5:-45}"
    echo netdev > "$p/trigger" 2>/dev/null
    echo "$dev" > "$p/device_name" 2>/dev/null
    echo 0 > "$p/link" 2>/dev/null
    echo "$rx" > "$p/rx" 2>/dev/null
    echo "$tx" > "$p/tx" 2>/dev/null
    echo "$interval" > "$p/interval" 2>/dev/null
}

set_rgb() {
    local r="$1" g="$2" b="$3"
    [ "$r" -eq 1 ] && led_chan_on red || led_chan_off red
    [ "$g" -eq 1 ] && led_chan_on green || led_chan_off green
    [ "$b" -eq 1 ] && led_chan_on blue || led_chan_off blue
}

set_color() {
    case "$1" in
        off)     set_rgb 0 0 0 ;;
        red)     set_rgb 1 0 0 ;;
        green)   set_rgb 0 1 0 ;;
        blue)    set_rgb 0 0 1 ;;
        amber)   set_rgb 1 1 0 ;;
        cyan)    set_rgb 0 1 1 ;;
        purple)  set_rgb 1 0 1 ;;
        white)   set_rgb 1 1 1 ;;
    esac
}

# Animated popups & safety/service indications (unique color signature per event)
play_anim() {
    local anim="$1"
    touch "$LOCK_FILE"
    case "$anim" in
        boot)
            for col in blue cyan white purple green; do set_color "$col"; msleep 120; done
            set_color off; msleep 80
            ;;
        safe_ok)
            # 30s Safe-Zone Heartbeat: Emerald -> Cyan -> White -> Cyan -> Emerald
            for col in green cyan white cyan green; do set_color "$col"; msleep 90; done
            ;;
        heat_warn)
            # 3s Overheat Alert: Red <-> Amber thermal surge
            for i in 1 2 3; do set_color red; msleep 120; set_color amber; msleep 120; done
            set_color red; msleep 100
            ;;
        ram_warn)
            # 3s High RAM Alert: Amber <-> Neon Purple
            for i in 1 2 3; do set_color amber; msleep 120; set_color purple; msleep 120; done
            set_color amber; msleep 100
            ;;
        crit_both)
            # 3s CRITICAL Overheat + High RAM: Red -> White -> Amber triple-strobe
            for i in 1 2; do set_color red; msleep 110; set_color white; msleep 110; set_color amber; msleep 110; done
            set_color red; msleep 100
            ;;
        sys_warn)
            # 3s High CPU Load or Overlay Flash Full: White <-> Amber
            for i in 1 2; do set_color white; msleep 130; set_color amber; msleep 130; done
            ;;
        wifi_radio_down)
            # 9s Wi-Fi Radio Down / DFS Drop: White <-> Purple <-> Red
            for i in 1 2; do set_color white; msleep 110; set_color purple; msleep 110; set_color red; msleep 110; done
            ;;
        link_1000to10)
            # 11s 1000M Device Dropped to 10M (SEVERE): Red -> Amber -> White -> Red
            for i in 1 2; do set_color red; msleep 130; set_color amber; msleep 130; set_color white; msleep 110; done
            set_color red; msleep 120
            ;;
        link_1000to100)
            # 13s 1000M Device Dropped to 100M: Amber -> Off -> Amber -> White
            for i in 1 2; do set_color amber; msleep 145; set_color off; msleep 90; done
            set_color amber; msleep 145; set_color white; msleep 130
            ;;
        link_100to10)
            # 15s 100M Device Dropped to 10M: Amber <-> Cyan -> Off
            for i in 1 2; do set_color amber; msleep 140; set_color cyan; msleep 140; set_color off; msleep 90; done
            ;;
        ap_backhaul_up)
            # 4.5m AP Backhaul Healthy: Green -> Blue -> White
            for col in green blue white green; do set_color "$col"; msleep 110; done
            ;;
        ap_backhaul_down)
            # 17s AP Backhaul Lost: Red <-> Blue <-> Amber
            for i in 1 2; do set_color red; msleep 130; set_color blue; msleep 130; set_color amber; msleep 130; done
            ;;
        usb_disk_ok)
            # 3.5m USB Drive Healthy: Blue -> Green -> White -> Green
            for col in blue green white green; do set_color "$col"; msleep 110; done
            ;;
        usb_disk_alert)
            # 19s USB Drive Full / Error / Pulled: Blue <-> Amber <-> Red
            for i in 1 2; do set_color blue; msleep 120; set_color amber; msleep 120; set_color red; msleep 120; done
            ;;
        vpn_up)
            # 2.5m VPN Tunnel Active: Cyan -> Blue -> Purple -> Cyan
            for col in cyan blue purple cyan; do set_color "$col"; msleep 115; done
            ;;
        vpn_down)
            # 23s VPN Tunnel Dropped: Purple <-> White <-> Red
            for i in 1 2; do set_color purple; msleep 120; set_color white; msleep 120; set_color red; msleep 120; done
            ;;
        latency_warn)
            # 29s High Ping / Packet Loss: Green -> Amber -> Green -> Amber
            for i in 1 2; do set_color green; msleep 130; set_color amber; msleep 130; done
            ;;
        ddns_ok)
            # 6m DDNS Healthy: Cyan -> Green -> White
            for col in cyan green white cyan; do set_color "$col"; msleep 105; done
            ;;
        ddns_fail)
            # 37s DDNS Failed: Cyan <-> Amber <-> Red
            for i in 1 2; do set_color cyan; msleep 120; set_color amber; msleep 120; set_color red; msleep 120; done
            ;;
        ntp_warn)
            # 43s NTP Time Unsynced: Blue <-> Amber
            for i in 1 2 3; do set_color blue; msleep 130; set_color amber; msleep 130; done
            ;;
        newdev)
            for col in cyan white blue cyan green; do set_color "$col"; msleep 110; done
            ;;
        leftdev)
            for i in 1 2; do set_color amber; msleep 140; set_color purple; msleep 140; set_color off; msleep 100; done
            ;;
        adguard_up)
            # 3m AdGuard Live: Purple -> Cyan -> Green -> Cyan -> Purple
            for col in purple cyan green cyan purple; do set_color "$col"; msleep 95; done
            ;;
        adguard_down)
            # 3m / Instant AdGuard Offline: Neon Purple <-> Red
            for i in 1 2 3; do set_color purple; msleep 120; set_color red; msleep 120; done
            ;;
        homelab_up)
            # 4m Homelab Live: Electric Blue -> White -> Cyan -> Blue
            for col in blue white cyan blue; do set_color "$col"; msleep 115; done
            ;;
        homelab_down)
            # 4m / Instant Homelab Offline: Amber <-> Blue -> Red
            for i in 1 2; do set_color amber; msleep 130; set_color blue; msleep 130; set_color red; msleep 130; done
            ;;
        cctv_up)
            # 5m CCTV Live: White <-> Cyan
            for i in 1 2 3; do set_color white; msleep 90; set_color cyan; msleep 90; done
            ;;
        cctv_down)
            # 5m / Instant CCTV Offline: Red <-> Purple
            for i in 1 2 3 4; do set_color red; msleep 150; set_color purple; msleep 150; done
            ;;
        guest_active)
            # ~1m (61s prime) Guest Connected: Solid Purple for 1 full second
            set_color purple; msleep 1000
            ;;
    esac
    rm -f "$LOCK_FILE"
    FORCE_LED_REFRESH=1
    LAST_ANIM_TS="$(date +%s)"
}

can_play_slot() {
    local now="$1"
    [ $((now - LAST_ANIM_TS)) -ge "$MIN_EVENT_GAP_S" ]
}

sample_system_health() {
    local now="$1" max_c=0 val c
    for f in /sys/class/thermal/thermal_zone*/temp /sys/class/hwmon/hwmon*/temp*_input; do
        [ -r "$f" ] || continue
        val="$(cat "$f" 2>/dev/null)"
        case "$val" in ""|*[!0-9-]*) continue ;; esac
        [ "$val" -lt 0 ] && continue
        if [ "$val" -ge 1000 ]; then
            c=$(( (val + 500) / 1000 ))
        else
            c="$val"
        fi
        [ "$c" -gt "$max_c" ] && max_c="$c"
    done
    TEMP_C="$max_c"

    eval "$(awk '
        /^MemTotal:/     { tot=$2 }
        /^MemAvailable:/ { avail=$2 }
        /^MemFree:/      { free=$2 }
        /^Buffers:/      { buf=$2 }
        /^Cached:/       { cach=$2 }
        END {
            if (!avail) avail = free + buf + cach
            used = tot - avail
            if (used < 0) used = 0
            pct = (tot > 0) ? int((used * 100 + tot / 2) / tot) : 0
            printf "RAM_PCT=%d RAM_USED_MB=%d RAM_TOTAL_MB=%d\n", pct, int(used/1024), int(tot/1024)
        }
    ' /proc/meminfo 2>/dev/null)"

    CPU_LOAD_PCT="$(awk -v c="$CPU_CORES" '{printf "%d", ($1 * 100) / c}' /proc/loadavg 2>/dev/null)"
    [ -z "$CPU_LOAD_PCT" ] && CPU_LOAD_PCT=0

    if [ $((now - LAST_FLASH_SAMPLE_TS)) -ge 15 ]; then
        LAST_FLASH_SAMPLE_TS="$now"
        FLASH_PCT="$(df -P /overlay 2>/dev/null | awk 'NR==2{gsub(/%/,"",$5); print $5}')"
        [ -z "$FLASH_PCT" ] && FLASH_PCT=0
    fi

    local hot=0 high_ram=0 sys_bad=0 reasons=""
    [ "$TEMP_C" -ge "$TEMP_WARN_C" ] && { hot=1; reasons="${reasons:+$reasons+}OVERHEAT(${TEMP_C}C)"; }
    [ "$RAM_PCT" -ge "$RAM_WARN_PCT" ] && { high_ram=1; reasons="${reasons:+$reasons+}HIGH_RAM(${RAM_PCT}%)"; }
    [ "$CPU_LOAD_PCT" -ge "$CPU_LOAD_WARN_PCT" ] && { sys_bad=1; reasons="${reasons:+$reasons+}HIGH_CPU(${CPU_LOAD_PCT}%)"; }
    [ "$FLASH_PCT" -ge "$FLASH_WARN_PCT" ] && { sys_bad=1; reasons="${reasons:+$reasons+}FLASH_FULL(${FLASH_PCT}%)"; }

    if [ "$hot" -eq 1 ] && [ "$high_ram" -eq 1 ]; then
        HEALTH_STATUS="$reasons"; HEALTH_ALERT_ANIM="crit_both"
    elif [ "$hot" -eq 1 ]; then
        HEALTH_STATUS="$reasons"; HEALTH_ALERT_ANIM="heat_warn"
    elif [ "$high_ram" -eq 1 ]; then
        HEALTH_STATUS="$reasons"; HEALTH_ALERT_ANIM="ram_warn"
    elif [ "$sys_bad" -eq 1 ]; then
        HEALTH_STATUS="$reasons"; HEALTH_ALERT_ANIM="sys_warn"
    else
        HEALTH_STATUS="SAFE"; HEALTH_ALERT_ANIM=""
    fi
}

is_night_time() {
    if [ -f "$OVERRIDE_FILE" ]; then
        local ov
        ov="$(cat "$OVERRIDE_FILE" 2>/dev/null)"
        [ "$ov" = "on" ] && return 0
        [ "$ov" = "off" ] && return 1
    fi
    if [ "${NIGHT_REQUIRE_NTP:-1}" -eq 1 ] && [ ! -f /var/state/dnsmasqsec ] && [ ! -f /tmp/ntp_synced ]; then
        return 1
    fi
    local hr
    hr="$(date +%H | sed 's/^0//')"
    [ -z "$hr" ] && hr=12
    if [ "$NIGHT_START" -gt "$NIGHT_END" ]; then
        [ "$hr" -ge "$NIGHT_START" ] || [ "$hr" -lt "$NIGHT_END" ]
    else
        [ "$hr" -ge "$NIGHT_START" ] && [ "$hr" -lt "$NIGHT_END" ]
    fi
}

check_internet() {
    ACTIVE_TARGET=""
    if ping -c 1 -W 1 1.1.1.1 >/dev/null 2>&1; then ACTIVE_TARGET="1.1.1.1"; return 0; fi
    if ping -c 1 -W 1 8.8.8.8 >/dev/null 2>&1; then ACTIVE_TARGET="8.8.8.8"; return 0; fi
    case "$PREV_STATE" in
        wan_*|usb_*|wwan_*)
            if ping -c 1 -W 1 9.9.9.9 >/dev/null 2>&1; then ACTIVE_TARGET="9.9.9.9"; return 0; fi
            ;;
    esac
    return 1
}

is_usb_dev() {
    local dev="$1"
    [ -z "$dev" ] && return 1
    local sysdev subsys
    sysdev="$(readlink -f "/sys/class/net/${dev}/device" 2>/dev/null)"
    subsys="$(readlink -f "/sys/class/net/${dev}/device/subsystem" 2>/dev/null)"
    case "$subsys" in */usb) return 0 ;; esac
    case "$sysdev" in */usb*) return 0 ;; esac
    case "$dev" in usb*|rndis*) return 0 ;; esac
    return 1
}

is_wwan_dev() {
    local dev="$1" wwan_l3
    [ -z "$dev" ] && return 1
    wwan_l3="$(ubus call network.interface.wwan status 2>/dev/null | jsonfilter -e '@.l3_device' 2>/dev/null)"
    [ -n "$wwan_l3" ] && [ "$dev" = "$wwan_l3" ] && return 0
    case "$dev" in *sta*|apcli*|wwan*) return 0 ;; esac
    return 1
}

is_pppoe_session_down() {
    [ "$WAN_PROTO" = "pppoe" ] || return 1
    local up
    up="$(ubus call network.interface.wan status 2>/dev/null | jsonfilter -e '@.up' 2>/dev/null)"
    [ "$up" != "true" ]
}

get_route_dev() {
    ip route get "${ACTIVE_TARGET:-1.1.1.1}" 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}'
}

wan_plugged() {
    local carrier
    carrier="$(cat "/sys/class/net/${WAN_BASE_DEV}/carrier" 2>/dev/null)"
    [ "$carrier" = "1" ]
}

get_port_min_override() {
    local port="$1" item
    for item in $MIN_PORT_SPEEDS; do
        case "$item" in
            "${port}:"*) echo "${item#*:}"; return 0 ;;
        esac
    done
    return 1
}

check_eth_port_drops() {
    local now="$1" force_ethtool=0
    [ $((now - LAST_ETH_PROBE_TS)) -ge 10 ] && { force_ethtool=1; LAST_ETH_PROBE_TS="$now"; }

    LINK_DROP_ANIM=""
    LINK_DROP_DETAIL=""
    LINK_PORTS_SUMMARY=""
    [ "$CHECK_ETH_SPEED_DROP" -eq 1 ] || return 0

    local p car sys_spd cur_spd peer_max forced_min peak_file prev_peak peak_spd sum_part new_link
    local has_ethtool=0
    command -v ethtool >/dev/null 2>&1 && has_ethtool=1

    for p in $ETH_MONITOR_PORTS; do
        [ -d "/sys/class/net/$p" ] || continue
        peak_file="/tmp/led_port_peak_${p}"
        car="$(cat "/sys/class/net/$p/carrier" 2>/dev/null)"
        if [ "$car" != "1" ]; then
            [ -f "$peak_file" ] && rm -f "$peak_file"
            continue
        fi

        sys_spd="$(cat "/sys/class/net/$p/speed" 2>/dev/null)"
        case "$sys_spd" in ""|*[!0-9]*) sys_spd=0 ;; esac
        cur_spd="$sys_spd"
        peer_max=0
        new_link=0
        [ ! -f "$peak_file" ] && new_link=1

        # Invoke ethtool only when port newly links up, speed changed, or every 10s
        if [ "$has_ethtool" -eq 1 ] && { [ "$new_link" -eq 1 ] || [ "$force_ethtool" -eq 1 ] || [ "$sys_spd" -le 0 ]; }; then
            eval "$(ethtool "$p" 2>/dev/null | awk '
                /Link partner advertised link modes:/ { in_lp=1; line=$0; sub(/.*Link partner advertised link modes:/,"",line); lp=lp " " line; next }
                in_lp && /^[[:space:]]+[0-9]+base/ { lp=lp " " $0; next }
                in_lp { in_lp=0 }
                /Speed:/ { spd=$2; gsub(/[^0-9]/,"",spd) }
                END {
                    max=0
                    if (lp ~ /2500base/) max=2500
                    else if (lp ~ /1000base/) max=1000
                    else if (lp ~ /100base/) max=100
                    else if (lp ~ /10base/) max=10
                    printf "cur_spd=%d peer_max=%d\n", spd+0, max+0
                }
            ')"
        fi
        [ "$cur_spd" -le 0 ] && continue

        prev_peak="$(cat "$peak_file" 2>/dev/null || echo 0)"
        case "$prev_peak" in ""|*[!0-9]*) prev_peak=0 ;; esac
        peak_spd="$prev_peak"
        [ "$cur_spd" -gt "$peak_spd" ] && peak_spd="$cur_spd"
        [ "$peer_max" -gt "$peak_spd" ] && peak_spd="$peer_max"
        forced_min="$(get_port_min_override "$p" || echo 0)"
        [ "$forced_min" -gt "$peak_spd" ] && peak_spd="$forced_min"
        [ "$peak_spd" != "$prev_peak" ] && echo "$peak_spd" > "$peak_file"

        sum_part="${p}:${cur_spd}/${peak_spd}M"
        LINK_PORTS_SUMMARY="${LINK_PORTS_SUMMARY:+$LINK_PORTS_SUMMARY }$sum_part"

        if [ "$peak_spd" -ge 1000 ] && [ "$cur_spd" -le 10 ]; then
            LINK_DROP_ANIM="link_1000to10"
            LINK_DROP_DETAIL="${p}:1000->10M"
            return 0
        elif [ "$peak_spd" -ge 1000 ] && [ "$cur_spd" -lt 1000 ]; then
            if [ "$LINK_DROP_ANIM" != "link_1000to10" ]; then
                LINK_DROP_ANIM="link_1000to100"
                LINK_DROP_DETAIL="${p}:${peak_spd}->${cur_spd}M"
            fi
        elif [ "$peak_spd" -eq 100 ] && [ "$cur_spd" -le 10 ]; then
            if [ -z "$LINK_DROP_ANIM" ]; then
                LINK_DROP_ANIM="link_100to10"
                LINK_DROP_DETAIL="${p}:100->10M"
            fi
        fi
    done
}

refresh_expected_radios() {
    EXPECTED_AP_RADIOS="$(uci show wireless 2>/dev/null | awk -F. '
        BEGIN { q = sprintf("%c", 39) }
        /\.disabled=.1./ { if ($2 ~ /^radio/) dis_dev[$2]=1; else dis_if[$2]=1 }
        /\.device=/      { gsub(q,"",$0); split($0,a,"="); dev[$2]=a[2] }
        /\.mode=.ap./    { ap[$2]=1 }
        END {
            c=0
            for (i in ap) if (!dis_if[i] && !dis_dev[dev[i]]) c++
            print c+0
        }
    ')"
}

check_wifi_radios() {
    WIFI_RADIO_BAD=0
    WIFI_RADIO_DETAIL=""
    [ "$CHECK_WIFI_RADIO" -eq 1 ] || return 0
    [ -z "$EXPECTED_AP_RADIOS" ] && refresh_expected_radios
    [ -z "$EXPECTED_AP_RADIOS" ] || [ "$EXPECTED_AP_RADIOS" -eq 0 ] && return 0
    local live=0
    for w in /sys/class/net/phy*-ap* /sys/class/net/ath*; do
        [ -d "$w" ] || continue
        if ip link show "$(basename "$w")" 2>/dev/null | grep -qE "<[^>]*,UP[,>]"; then
            live=$((live + 1))
        fi
    done
    if [ "$live" -lt "$EXPECTED_AP_RADIOS" ]; then
        WIFI_RADIO_BAD=1
        WIFI_RADIO_DETAIL="up=${live}/expected=${EXPECTED_AP_RADIOS}"
    fi
}

check_latency_sample() {
    [ "$CHECK_LATENCY" -eq 1 ] || { LATENCY_BAD=0; PING_MS=0; PING_LOSS=0; return 0; }
    [ "$ONLINE" -eq 1 ] || { LATENCY_BAD=0; return 0; }
    local out
    out="$(ping -c 3 -W 1 "${ACTIVE_TARGET:-1.1.1.1}" 2>/dev/null | awk '
        /packet loss/ { for(i=1;i<=NF;i++) if($i ~ /%$/) { gsub(/%/,"",$i); loss=int($i) } }
        /round-trip/  { split($4, a, "/"); avg=int(a[2]) }
        END { printf "PING_LOSS=%d PING_MS=%d\n", loss+0, avg+0 }
    ')"
    eval "$out"
    if [ "$PING_LOSS" -ge "$LOSS_WARN_PCT" ] || [ "$PING_MS" -ge "$PING_WARN_MS" ]; then
        LATENCY_BAD=1
    else
        LATENCY_BAD=0
    fi
}

check_ntp_state() {
    [ "$CHECK_NTP_SYNC" -eq 1 ] || { NTP_OK=1; return 0; }
    if [ -f /var/state/dnsmasqsec ] || [ -f /tmp/ntp_synced ]; then
        NTP_OK=1
        return 0
    fi
    local up_s
    up_s="$(awk '{print int($1)}' /proc/uptime 2>/dev/null)"
    [ -z "$up_s" ] && up_s=0
    if [ "$ONLINE" -eq 1 ] && [ "$up_s" -ge 120 ]; then
        NTP_OK=0
    else
        NTP_OK=1
    fi
}

update_traffic_rates() {
    local dev="$1" now_ts="$2"
    [ -z "$dev" ] && { DL_KBPS=0; UL_KBPS=0; return; }
    local line rx tx elapsed
    line="$(awk -v d="${dev}:" '$1==d {print $2, $10}' /proc/net/dev 2>/dev/null)"
    [ -z "$line" ] && { DL_KBPS=0; UL_KBPS=0; return; }
    rx="${line%% *}"
    tx="${line##* }"
    elapsed=$((now_ts - LAST_SAMPLE_TS))
    [ "$elapsed" -lt 1 ] && elapsed=1
    if [ "$dev" = "$LAST_TRAFFIC_DEV" ] && [ "$LAST_SAMPLE_TS" -gt 0 ]; then
        local drx dtx
        drx=$(( (rx - LAST_RX_BYTES) / (elapsed * 1024) ))
        dtx=$(( (tx - LAST_TX_BYTES) / (elapsed * 1024) ))
        [ "$drx" -lt 0 ] && drx=0
        [ "$dtx" -lt 0 ] && dtx=0
        DL_KBPS="$drx"
        UL_KBPS="$dtx"
    else
        DL_KBPS=0; UL_KBPS=0
    fi
    LAST_RX_BYTES="$rx"
    LAST_TX_BYTES="$tx"
    LAST_TRAFFIC_DEV="$dev"
    LAST_SAMPLE_TS="$now_ts"
}

get_active_macs() {
    {
        for w in /sys/class/net/phy*-ap*; do
            [ -d "$w" ] && iw dev "$(basename "$w")" station dump 2>/dev/null | awk '/^Station /{print tolower($2)}'
        done
        ip -4 neigh show dev br-lan 2>/dev/null | awk '/REACHABLE|DELAY|STALE/ && $5 ~ /:/ {print tolower($5)}'
    } | sort -u | tr '\n' ' '
}

save_auto_cache() {
    cat << EOF > "$AUTO_CACHE_FILE"
AUTO_ADGUARD_MACS="$AUTO_ADGUARD_MACS"
AUTO_ADGUARD_HOSTS="$AUTO_ADGUARD_HOSTS"
AUTO_HOMELAB_MACS="$AUTO_HOMELAB_MACS"
AUTO_CCTV_MACS="$AUTO_CCTV_MACS"
EOF
}

add_unique_token() {
    local list="$1" item
    item="$(echo "$2" | tr 'A-Z' 'a-z')"
    [ -z "$item" ] && { echo "$list"; return; }
    case " $list " in
        *" $item "*) echo "$list" ;;
        *) echo "${list:+$list }$item" ;;
    esac
}

classify_host_and_mac() {
    local host="$1" mac="$2" changed=0
    mac="$(echo "$mac" | tr 'A-Z' 'a-z')"
    [ -z "$mac" ] && return 1
    if echo "$host" | grep -qiE '(cam|cctv|nvr|dvr|hikvision|dahua|cpplus|tapo|ezviz|imou|reolink|onvif)'; then
        case " $AUTO_CCTV_MACS " in *" $mac "*) ;; *) AUTO_CCTV_MACS="$(add_unique_token "$AUTO_CCTV_MACS" "$mac")"; changed=1 ;; esac
    elif echo "$host" | grep -qiE '(homelab|proxmox|pve|truenas|synology|unraid|homeassistant|hassio|portainer|casaos|umbrel|openmediavault|omv)'; then
        case " $AUTO_HOMELAB_MACS " in *" $mac "*) ;; *) AUTO_HOMELAB_MACS="$(add_unique_token "$AUTO_HOMELAB_MACS" "$mac")"; changed=1 ;; esac
    elif echo "$host" | grep -qiE '(adguard|pihole)'; then
        case " $AUTO_ADGUARD_MACS " in *" $mac "*) ;; *) AUTO_ADGUARD_MACS="$(add_unique_token "$AUTO_ADGUARD_MACS" "$mac")"; changed=1 ;; esac
    fi
    return "$changed"
}

discover_auto_targets() {
    local full_cfg="${1:-0}" any_changed=0 line mac host srv srv_ip srv_port
    if [ -f /tmp/dhcp.leases ]; then
        while read -r _ mac _ host _; do
            classify_host_and_mac "$host" "$mac" || any_changed=1
        done < /tmp/dhcp.leases
    fi
    if [ "$full_cfg" -eq 1 ]; then
        while read -r host mac; do
            classify_host_and_mac "$host" "$mac" || any_changed=1
        done << EOF
$(uci show dhcp 2>/dev/null | awk -F. '
    BEGIN { q = sprintf("%c", 39) }
    /\.name=/ { gsub(q,"",$0); split($0,a,"="); nm[$2]=a[2] }
    /\.mac=/  { gsub(q,"",$0); split($0,a,"="); mc[$2]=a[2] }
    END { for (k in nm) if (mc[k]) print nm[k], mc[k] }
')
EOF
        for srv in $(uci -q get dhcp.@dnsmasq[0].server); do
            case "$srv" in
                *#5353|*#5354)
                    srv_ip="${srv%%#*}"; srv_port="${srv##*#}"
                    [ "$srv_ip" = "127.0.0.1" ] && srv_ip="127.0.0.1:$srv_port" || srv_ip="${srv_ip}:${srv_port}"
                    case " $AUTO_ADGUARD_HOSTS " in *" $srv_ip "*) ;; *) AUTO_ADGUARD_HOSTS="$(add_unique_token "$AUTO_ADGUARD_HOSTS" "$srv_ip")"; any_changed=1 ;; esac
                    ;;
                192.168.*|10.*|172.1[6-9].*|172.2[0-9].*|172.3[0-1].*)
                    srv_ip="${srv%%#*}"
                    srv_port="${srv##*#}"
                    [ "$srv_ip" = "$srv_port" ] && srv_port="53"
                    case " $AUTO_ADGUARD_HOSTS " in *" ${srv_ip}:${srv_port} "*) ;; *) AUTO_ADGUARD_HOSTS="$(add_unique_token "$AUTO_ADGUARD_HOSTS" "${srv_ip}:${srv_port}")"; any_changed=1 ;; esac
                    ;;
            esac
        done
    fi
    [ "$any_changed" -eq 1 ] && save_auto_cache
}

check_target_list() {
    local targets="$1" t ip tl
    for t in $targets; do
        case "$t" in
            *:*:*:*:*:*)
                tl="$(echo "$t" | tr 'A-Z' 'a-z')"
                ip="$(awk -v m="$tl" 'tolower($2)==m {print $3; exit}' /tmp/dhcp.leases 2>/dev/null)"
                if [ -n "$ip" ]; then
                    ping -c 1 -W 1 "$ip" >/dev/null 2>&1 || return 1
                else
                    case " $KNOWN_MACS " in *" $tl "*) ;; *) return 1 ;; esac
                fi
                ;;
            *:*)
                local host="${t%%:*}" port="${t##*:}"
                if [ "$host" = "127.0.0.1" ] || [ "$host" = "::1" ] || [ "$host" = "localhost" ]; then
                    local hexp
                    hexp="$(printf '%04X' "$port" 2>/dev/null)"
                    [ -n "$hexp" ] && grep -qiE ":${hexp}[[:space:]]+[0-9A-Fa-f:]+[[:space:]]+0A[[:space:]]" /proc/net/tcp /proc/net/tcp6 2>/dev/null && continue
                fi
                case "$port" in
                    53|5353|5354)
                        nslookup -port="$port" localhost "$host" >/dev/null 2>&1 && continue
                        ;;
                esac
                (echo "" | nc "$host" "$port" >/dev/null 2>&1) || nc -z -w 2 "$host" "$port" >/dev/null 2>&1 || return 1
                ;;
            *)
                ping -c 1 -W 1 "$t" >/dev/null 2>&1 || return 1
                ;;
        esac
    done
    return 0
}

# ---- Service Detection & Health Checks (SILENT until set up) ----
adguard_is_setup() {
    [ -n "$ADGUARD_TARGETS" ] && return 0
    [ -n "$AUTO_ADGUARD_MACS" ] && return 0
    [ -n "$AUTO_ADGUARD_HOSTS" ] && return 0
    [ -x /etc/init.d/AdGuardHome ] || [ -x /etc/init.d/adguardhome ] && return 0
    [ -x /usr/bin/AdGuardHome ] || [ -x /opt/AdGuardHome/AdGuardHome ] && return 0
    [ -f /etc/AdGuardHome.yaml ] || [ -f /etc/adguardhome.yaml ] || [ -f /etc/config/adguardhome ] && return 0
    pidof AdGuardHome >/dev/null 2>&1 && return 0
    return 1
}

check_adguard_online() {
    if [ -x /etc/init.d/AdGuardHome ] || [ -x /etc/init.d/adguardhome ] || [ -x /usr/bin/AdGuardHome ] || [ -x /opt/AdGuardHome/AdGuardHome ]; then
        pidof AdGuardHome >/dev/null 2>&1 || return 1
    fi
    [ -n "$ADGUARD_TARGETS" ] && { check_target_list "$ADGUARD_TARGETS" || return 1; }
    [ -n "$AUTO_ADGUARD_MACS" ] && { check_target_list "$AUTO_ADGUARD_MACS" || return 1; }
    [ -n "$AUTO_ADGUARD_HOSTS" ] && { check_target_list "$AUTO_ADGUARD_HOSTS" || return 1; }
    return 0
}

homelab_is_setup() {
    [ -n "$HOMELAB_TARGETS" ] && return 0
    [ -n "$AUTO_HOMELAB_MACS" ] && return 0
    for svc in dockerd k3s portainer homeassistant hass mosquitto smbd minidlna; do
        [ -x "/etc/init.d/$svc" ] && return 0
    done
    return 1
}

check_homelab_online() {
    for svc in dockerd k3s portainer homeassistant hass mosquitto smbd minidlna; do
        [ -x "/etc/init.d/$svc" ] && { pidof "$svc" >/dev/null 2>&1 || return 1; }
    done
    [ -n "$HOMELAB_TARGETS" ] && { check_target_list "$HOMELAB_TARGETS" || return 1; }
    [ -n "$AUTO_HOMELAB_MACS" ] && { check_target_list "$AUTO_HOMELAB_MACS" || return 1; }
    return 0
}

cctv_is_setup() {
    [ -n "$CCTV_TARGETS" ] && return 0
    [ -n "$AUTO_CCTV_MACS" ] && return 0
    for svc in frigate motion mediamtx; do
        [ -x "/etc/init.d/$svc" ] && return 0
    done
    return 1
}

check_cctv_online() {
    for svc in frigate motion mediamtx; do
        [ -x "/etc/init.d/$svc" ] && { pidof "$svc" >/dev/null 2>&1 || return 1; }
    done
    [ -n "$CCTV_TARGETS" ] && { check_target_list "$CCTV_TARGETS" || return 1; }
    [ -n "$AUTO_CCTV_MACS" ] && { check_target_list "$AUTO_CCTV_MACS" || return 1; }
    return 0
}

is_cctv_mac_or_host() {
    local mac tl
    mac="$(echo "$1" | tr 'A-Z' 'a-z')"
    case " $AUTO_CCTV_MACS " in *" $mac "*) return 0 ;; esac
    for t in $CCTV_TARGETS; do
        tl="$(echo "$t" | tr 'A-Z' 'a-z')"
        [ "$tl" = "$mac" ] && return 0
        grep -qi "^[0-9]* $mac $t " /tmp/dhcp.leases 2>/dev/null && return 0
    done
    return 1
}

get_configured_vpn_ifaces() {
    uci show network 2>/dev/null | awk -F. '
        /\.proto=.(wireguard|openvpn|tailscale|zerotier)./ { prot[$2]=1 }
        /\.disabled=.1./ { dis[$2]=1 }
        END { for (k in prot) if (!dis[k]) print k }
    '
}

vpn_is_setup() {
    [ -n "$VPN_INTERFACES" ] && return 0
    [ -n "$(get_configured_vpn_ifaces)" ] && return 0
    for svc in openvpn tailscale zerotier; do
        [ -x "/etc/init.d/$svc" ] && /etc/init.d/"$svc" enabled 2>/dev/null && return 0
    done
    for d in /sys/class/net/wg* /sys/class/net/tun* /sys/class/net/tailscale* /sys/class/net/zt*; do
        [ -d "$d" ] && return 0
    done
    return 1
}

check_vpn_online() {
    local ifc up d ok=0
    for ifc in $VPN_INTERFACES $(get_configured_vpn_ifaces); do
        up="$(ubus call "network.interface.${ifc}" status 2>/dev/null | jsonfilter -e '@.up' 2>/dev/null)"
        if [ "$up" = "true" ]; then
            ok=1
        elif [ -d "/sys/class/net/$ifc" ] && ip link show "$ifc" 2>/dev/null | grep -qE "<[^>]*,UP[,>]"; then
            ok=1
        elif [ -d "/sys/class/net/${ifc}_b" ] && ip link show "${ifc}_b" 2>/dev/null | grep -qE "<[^>]*,UP[,>]"; then
            ok=1
        else
            return 1
        fi
    done
    for svc in openvpn tailscale zerotier; do
        if [ -x "/etc/init.d/$svc" ] && /etc/init.d/"$svc" enabled 2>/dev/null; then
            pidof "$svc" >/dev/null 2>&1 || pidof "${svc}d" >/dev/null 2>&1 || pidof zerotier-one >/dev/null 2>&1 || return 1
            ok=1
        fi
    done
    if [ "$ok" -eq 0 ]; then
        for d in /sys/class/net/wg* /sys/class/net/tun* /sys/class/net/tailscale* /sys/class/net/zt*; do
            [ -d "$d" ] || continue
            ip link show "$(basename "$d")" 2>/dev/null | grep -qE "<[^>]*,UP[,>]" && ok=1 || return 1
        done
    fi
    [ "$ok" -eq 1 ]
}

get_usb_mounts() {
    awk '$1 ~ /^\/dev\/(sd|nvme)/ || $2 ~ /^\/mnt\// {print $2}' /proc/mounts 2>/dev/null | tr '\n' ' '
}

usbdisk_is_setup() {
    local cur
    cur="$(get_usb_mounts)"
    [ -n "$cur" ] && { USBDISK_SEEN_MOUNTS="$cur"; return 0; }
    [ -n "$USBDISK_SEEN_MOUNTS" ] && return 0
    return 1
}

check_usbdisk_online() {
    local cur mp pct ro
    cur="$(get_usb_mounts)"
    [ -z "$cur" ] && return 1
    for mp in $cur; do
        pct="$(df -P "$mp" 2>/dev/null | awk 'NR==2{gsub(/%/,"",$5); print $5}')"
        [ -n "$pct" ] && [ "$pct" -ge "$USB_STORAGE_WARN_PCT" ] && return 1
        ro="$(awk -v m="$mp" '$2==m {print $4}' /proc/mounts 2>/dev/null)"
        case "$ro" in ro,*|*,ro,*|*,ro) return 1 ;; esac
    done
    return 0
}

ap_is_setup() {
    [ -n "$AP_BACKHAUL_HOST" ] && return 0
    local lan_gw wan_dis
    lan_gw="$(uci -q get network.lan.gateway)"
    wan_dis="$(uci -q get network.wan.disabled)"
    if [ -n "$lan_gw" ] && { [ "$wan_dis" = "1" ] || [ -z "$WAN_PROTO" ]; }; then
        AP_BACKHAUL_HOST="$lan_gw"
        return 0
    fi
    return 1
}

check_ap_backhaul_online() {
    [ -n "$AP_BACKHAUL_HOST" ] && ping -c 1 -W 1 "$AP_BACKHAUL_HOST" >/dev/null 2>&1
}

ddns_is_setup() {
    [ -f /etc/config/ddns ] && uci show ddns 2>/dev/null | grep -q "\.enabled='1'"
}

check_ddns_online() {
    local err
    err="$(grep -liE 'error|failed' /var/log/ddns/*.log 2>/dev/null | head -n1)"
    [ -n "$err" ] && return 1
    [ -n "$(ls /var/run/ddns/*.pid 2>/dev/null)" ] && return 0
    return 1
}

apply_ambient_state() {
    local state="$1" dev="$2"
    [ -f "$LOCK_FILE" ] && return 0
    [ "$state" = "$PREV_STATE" ] && [ "$FORCE_LED_REFRESH" -eq 0 ] && return 0

    case "$state" in
        night_stealth)
            set_color off
            ;;
        wan_idle)
            led_chan_off red
            led_chan_on green
            [ -n "$dev" ] && [ -d "/sys/class/net/$dev" ] && led_chan_netdev blue "$dev" 1 1 55 || led_chan_off blue
            ;;
        wan_download)
            led_chan_off red
            led_chan_on green
            led_chan_on blue
            [ -n "$dev" ] && [ -d "/sys/class/net/$dev" ] && led_chan_netdev red "$dev" 1 0 35
            ;;
        wan_upload)
            led_chan_on red
            led_chan_on blue
            [ -n "$dev" ] && [ -d "/sys/class/net/$dev" ] && led_chan_netdev green "$dev" 0 1 35 || led_chan_off green
            ;;
        wan_duplex)
            led_chan_on green
            led_chan_on blue
            led_chan_timer red 120 120
            ;;
        usb_idle)
            led_chan_off red
            led_chan_on blue
            [ -n "$dev" ] && [ -d "/sys/class/net/$dev" ] && led_chan_netdev green "$dev" 1 1 45 || led_chan_off green
            ;;
        usb_active)
            led_chan_off red
            led_chan_on blue
            led_chan_timer green 140 140
            ;;
        wwan_idle)
            # Mobile Wi-Fi Hotspot Client: Electric Indigo/Violet (Blue + Pink/Red netdev burst)
            led_chan_off green
            led_chan_on blue
            [ -n "$dev" ] && [ -d "/sys/class/net/$dev" ] && led_chan_netdev red "$dev" 1 1 45 || led_chan_on red
            ;;
        wwan_active)
            # Heavy Hotspot Traffic: Purple <-> Cyan fast shimmer
            led_chan_on blue
            led_chan_timer red 130 130
            led_chan_timer green 130 130
            ;;
        pppoe_down)
            # WAN link UP, PPPoE dial/auth down: Blinking Amber
            led_chan_off blue
            led_chan_timer red 600 600
            led_chan_timer green 600 600
            ;;
        no_internet)
            # WAN / PPPoE up, ISP/DNS unreachable: Solid Red
            set_color red
            ;;
        wan_unplugged)
            # WAN cable unplugged: Blinking Red
            led_chan_off green
            led_chan_off blue
            led_chan_timer red 500 500
            ;;
    esac

    if [ "$state" != "$PREV_STATE" ]; then
        logger -t led_monitor "State: ${PREV_STATE:-init} -> $state (dev=${dev:-none} dl=${DL_KBPS}KB/s ul=${UL_KBPS}KB/s temp=${TEMP_C}C ram=${RAM_PCT}% ping=${PING_MS}ms health=$HEALTH_STATUS)"
    fi
    PREV_STATE="$state"
    FORCE_LED_REFRESH=0
}

get_guest_clients_count() {
    local iface cnt=0 c=0
    for iface in $(iw dev 2>/dev/null | awk '/Interface /{i=$2} tolower($0) ~ /ssid .*guest/{print i}'); do
        c="$(iw dev "$iface" station dump 2>/dev/null | grep -c '^Station ')"
        cnt=$((cnt + ${c:-0}))
    done
    echo "$cnt"
}

write_status() {
    local a_txt="NOT_SETUP" h_txt="NOT_SETUP" c_txt="NOT_SETUP" v_txt="NOT_SETUP" u_txt="NOT_SETUP" ap_txt="NOT_SETUP" d_txt="NOT_SETUP"
    [ "$ADGUARD_ENABLED" -eq 1 ] && { [ "$ADGUARD_STATE" -eq 1 ] && a_txt="LIVE" || a_txt="OFFLINE"; }
    [ "$HOMELAB_ENABLED" -eq 1 ] && { [ "$HOMELAB_STATE" -eq 1 ] && h_txt="LIVE" || h_txt="OFFLINE"; }
    [ "$CCTV_ENABLED" -eq 1 ]    && { [ "$CCTV_STATE" -eq 1 ]    && c_txt="LIVE" || c_txt="OFFLINE"; }
    [ "$VPN_ENABLED" -eq 1 ]     && { [ "$VPN_STATE" -eq 1 ]     && v_txt="UP"   || v_txt="DOWN"; }
    [ "$USBDISK_ENABLED" -eq 1 ] && { [ "$USBDISK_STATE" -eq 1 ] && u_txt="OK"   || u_txt="ALERT"; }
    [ "$AP_ENABLED" -eq 1 ]      && { [ "$AP_STATE" -eq 1 ]      && ap_txt="OK"  || ap_txt="DOWN"; }
    [ "$DDNS_ENABLED" -eq 1 ]    && { [ "$DDNS_STATE" -eq 1 ]    && d_txt="OK"   || d_txt="FAIL"; }

    cat << EOF > "$STATE_FILE"
STATE=$PREV_STATE
ACTIVE_DEV=$ACTIVE_ROUTE_DEV
DL_KBPS=$DL_KBPS
UL_KBPS=$UL_KBPS
PING=${PING_MS}ms (loss=${PING_LOSS}%)
TEMP_C=${TEMP_C}C
RAM=${RAM_USED_MB}/${RAM_TOTAL_MB}MB (${RAM_PCT}%)
CPU_LOAD=${CPU_LOAD_PCT}%
FLASH=${FLASH_PCT}%
HEALTH_STATUS=$HEALTH_STATUS
ETH_PORTS=${LINK_PORTS_SUMMARY:-none}
ETH_SPEED_DROP=${LINK_DROP_DETAIL:-OK}
WIFI_RADIO=${WIFI_RADIO_BAD} (${WIFI_RADIO_DETAIL:-OK})
NTP_OK=$NTP_OK
ADGUARD=$a_txt
HOMELAB=$h_txt
CCTV=$c_txt
VPN=$v_txt
USB_DISK=$u_txt
AP_BACKHAUL=$ap_txt
DDNS=$d_txt
NIGHT=$(is_night_time && echo 1 || echo 0)
DEVICES_COUNT=$(echo "$KNOWN_MACS" | wc -w)
GUEST_CLIENTS=${GUEST_COUNT:-0}
UPDATED=$(date '+%Y-%m-%d %H:%M:%S')
EOF
}

if [ "$1" = "--anim" ] && [ -n "$2" ]; then
    play_anim "$2"
    exit 0
fi

if [ "$BOOT_SWEEP" -eq 1 ] && ! is_night_time; then
    play_anim boot
fi

KNOWN_MACS="$(get_active_macs)"
discover_auto_targets 1
refresh_expected_radios
adguard_is_setup && { ADGUARD_ENABLED=1; check_adguard_online && ADGUARD_STATE=1 || ADGUARD_STATE=0; } || ADGUARD_ENABLED=0
homelab_is_setup && { HOMELAB_ENABLED=1; check_homelab_online && HOMELAB_STATE=1 || HOMELAB_STATE=0; } || HOMELAB_ENABLED=0
cctv_is_setup    && { CCTV_ENABLED=1;    check_cctv_online    && CCTV_STATE=1    || CCTV_STATE=0; }    || CCTV_ENABLED=0
vpn_is_setup     && { VPN_ENABLED=1;     check_vpn_online     && VPN_STATE=1     || VPN_STATE=0; }     || VPN_ENABLED=0
usbdisk_is_setup && { USBDISK_ENABLED=1; check_usbdisk_online && USBDISK_STATE=1 || USBDISK_STATE=0; } || USBDISK_ENABLED=0
ap_is_setup      && { AP_ENABLED=1;      check_ap_backhaul_online && AP_STATE=1  || AP_STATE=0; }      || AP_ENABLED=0
ddns_is_setup    && { DDNS_ENABLED=1;    check_ddns_online    && DDNS_STATE=1    || DDNS_STATE=0; }    || DDNS_ENABLED=0

INIT_TS="$(date +%s)"
LAST_HEALTH_SAMPLE_TS="$INIT_TS"
LAST_CFG_REFRESH_TS="$INIT_TS"
sample_system_health "$INIT_TS"
check_eth_port_drops "$INIT_TS"
check_wifi_radios
LAST_ANIM_TS="$INIT_TS"
LAST_HEALTH_OK_TS="$INIT_TS"
LAST_VPN_IND_TS=$((INIT_TS - 25))
LAST_ADGUARD_IND_TS=$((INIT_TS - 50))
LAST_USBDISK_IND_TS=$((INIT_TS - 75))
LAST_HOMELAB_IND_TS=$((INIT_TS - 100))
LAST_AP_IND_TS=$((INIT_TS - 125))
LAST_CCTV_IND_TS=$((INIT_TS - 150))
LAST_DDNS_IND_TS=$((INIT_TS - 175))
LAST_GUEST_IND_TS=$((INIT_TS - 47))
GUEST_COUNT="$(get_guest_clients_count 2>/dev/null || echo 0)"

while true; do
    TICK=$((TICK + 1))
    NOW_TS="$(date +%s)"
    NIGHT_NOW=0
    is_night_time && NIGHT_NOW=1

    # 1. Sample hardware health every 3s (low CPU, matches 3s safety alert rate)
    if [ $((NOW_TS - LAST_HEALTH_SAMPLE_TS)) -ge 3 ]; then
        LAST_HEALTH_SAMPLE_TS="$NOW_TS"
        sample_system_health "$NOW_TS"
        check_ntp_state
    fi

    # Periodic UCI config & wireless radio refresh every 60s
    if [ $((NOW_TS - LAST_CFG_REFRESH_TS)) -ge 60 ]; then
        LAST_CFG_REFRESH_TS="$NOW_TS"
        discover_auto_targets 1
        refresh_expected_radios
    fi

    # 2. Internet + Route Type (WAN / USB Tethering / Mobile Hotspot / PPPoE) + Speed every ~2s
    if [ $((NOW_TS - LAST_PING_TS)) -ge 2 ]; then
        LAST_PING_TS="$NOW_TS"
        if check_internet; then
            ONLINE=1
            ACTIVE_ROUTE_DEV="$(get_route_dev)"
            if is_usb_dev "$ACTIVE_ROUTE_DEV"; then
                NET_DEV="$ACTIVE_ROUTE_DEV"
                update_traffic_rates "$NET_DEV" "$NOW_TS"
                [ "$DL_KBPS" -ge "$TRAFFIC_DL_KBPS" ] || [ "$UL_KBPS" -ge "$TRAFFIC_UL_KBPS" ] && TARGET_STATE="usb_active" || TARGET_STATE="usb_idle"
            elif is_wwan_dev "$ACTIVE_ROUTE_DEV"; then
                NET_DEV="$ACTIVE_ROUTE_DEV"
                update_traffic_rates "$NET_DEV" "$NOW_TS"
                [ "$DL_KBPS" -ge "$TRAFFIC_DL_KBPS" ] || [ "$UL_KBPS" -ge "$TRAFFIC_UL_KBPS" ] && TARGET_STATE="wwan_active" || TARGET_STATE="wwan_idle"
            else
                case "$ACTIVE_ROUTE_DEV" in
                    pppoe-*|"") NET_DEV="$WAN_BASE_DEV" ;;
                    *) NET_DEV="$ACTIVE_ROUTE_DEV" ;;
                esac
                update_traffic_rates "$NET_DEV" "$NOW_TS"
                if [ "$DL_KBPS" -ge "$TRAFFIC_DL_KBPS" ] && [ "$UL_KBPS" -ge "$TRAFFIC_UL_KBPS" ]; then
                    TARGET_STATE="wan_duplex"
                elif [ "$DL_KBPS" -ge "$TRAFFIC_DL_KBPS" ]; then
                    TARGET_STATE="wan_download"
                elif [ "$UL_KBPS" -ge "$TRAFFIC_UL_KBPS" ]; then
                    TARGET_STATE="wan_upload"
                else
                    TARGET_STATE="wan_idle"
                fi
            fi
        else
            ONLINE=0
            ACTIVE_ROUTE_DEV=""
            DL_KBPS=0; UL_KBPS=0
            if wan_plugged; then
                if is_pppoe_session_down; then
                    TARGET_STATE="pppoe_down"
                else
                    TARGET_STATE="no_internet"
                fi
            else
                TARGET_STATE="wan_unplugged"
            fi
        fi
        check_eth_port_drops "$NOW_TS"
        check_wifi_radios
    fi

    # 3. Latency & packet loss probe every 15s (only while online)
    if [ $((NOW_TS - LAST_LAT_SAMPLE_TS)) -ge "$LATENCY_CHECK_INTERVAL" ]; then
        LAST_LAT_SAMPLE_TS="$NOW_TS"
        check_latency_sample
    fi

    # 4. LAN devices + Auto-setup services every ~4s
    POPUP=""
    if [ $((TICK % 4)) -eq 0 ]; then
        discover_auto_targets 0
        GUEST_COUNT="$(get_guest_clients_count)"
        CUR_MACS="$(get_active_macs)"
        NEW_KNOWN="$CUR_MACS"
        NEW_MISSING=""
        for m in $CUR_MACS; do
            case " $KNOWN_MACS " in
                *" $m "*) ;;
                *)
                    logger -t led_monitor "Device connected: $m"
                    if cctv_is_setup && is_cctv_mac_or_host "$m"; then POPUP="cctv_up"; else [ -z "$POPUP" ] && POPUP="newdev"; fi
                    ;;
            esac
        done
        for m in $KNOWN_MACS; do
            case " $CUR_MACS " in
                *" $m "*) ;;
                *)
                    case " $MISSING_MACS " in
                        *" $m "*)
                            logger -t led_monitor "Device disconnected: $m"
                            if cctv_is_setup && is_cctv_mac_or_host "$m"; then POPUP="cctv_down"; else [ -z "$POPUP" ] && POPUP="leftdev"; fi
                            ;;
                        *)
                            NEW_KNOWN="$NEW_KNOWN $m"
                            NEW_MISSING="$NEW_MISSING $m"
                            ;;
                    esac
                    ;;
            esac
        done
        KNOWN_MACS="$NEW_KNOWN"
        MISSING_MACS="$NEW_MISSING"

        if adguard_is_setup; then
            ADGUARD_ENABLED=1
            if check_adguard_online; then
                [ "$ADGUARD_STATE" = "0" ] && { POPUP="${POPUP:-adguard_up}"; LAST_ADGUARD_IND_TS="$NOW_TS"; logger -t led_monitor "AdGuard Home LIVE"; }
                ADGUARD_STATE=1
            else
                [ "$ADGUARD_STATE" = "1" ] && { POPUP="${POPUP:-adguard_down}"; LAST_ADGUARD_IND_TS="$NOW_TS"; logger -t led_monitor "AdGuard Home OFFLINE"; }
                ADGUARD_STATE=0
            fi
        else
            ADGUARD_ENABLED=0
        fi

        if homelab_is_setup; then
            HOMELAB_ENABLED=1
            if check_homelab_online; then
                [ "$HOMELAB_STATE" = "0" ] && { POPUP="${POPUP:-homelab_up}"; LAST_HOMELAB_IND_TS="$NOW_TS"; logger -t led_monitor "Homelab LIVE"; }
                HOMELAB_STATE=1
            else
                [ "$HOMELAB_STATE" = "1" ] && { POPUP="${POPUP:-homelab_down}"; LAST_HOMELAB_IND_TS="$NOW_TS"; logger -t led_monitor "Homelab OFFLINE"; }
                HOMELAB_STATE=0
            fi
        else
            HOMELAB_ENABLED=0
        fi

        if cctv_is_setup; then
            CCTV_ENABLED=1
            if check_cctv_online; then
                [ "$CCTV_STATE" = "0" ] && { POPUP="${POPUP:-cctv_up}"; LAST_CCTV_IND_TS="$NOW_TS"; logger -t led_monitor "CCTV LIVE"; }
                CCTV_STATE=1
            else
                [ "$CCTV_STATE" = "1" ] && { POPUP="${POPUP:-cctv_down}"; LAST_CCTV_IND_TS="$NOW_TS"; logger -t led_monitor "CCTV OFFLINE"; }
                CCTV_STATE=0
            fi
        else
            CCTV_ENABLED=0
        fi

        if vpn_is_setup; then
            VPN_ENABLED=1
            if check_vpn_online; then
                [ "$VPN_STATE" = "0" ] && { POPUP="${POPUP:-vpn_up}"; LAST_VPN_IND_TS="$NOW_TS"; logger -t led_monitor "VPN UP"; }
                VPN_STATE=1
            else
                [ "$VPN_STATE" = "1" ] && { POPUP="${POPUP:-vpn_down}"; LAST_VPN_IND_TS="$NOW_TS"; logger -t led_monitor "VPN DOWN"; }
                VPN_STATE=0
            fi
        else
            VPN_ENABLED=0
        fi

        if usbdisk_is_setup; then
            USBDISK_ENABLED=1
            if check_usbdisk_online; then
                [ "$USBDISK_STATE" = "0" ] && { POPUP="${POPUP:-usb_disk_ok}"; LAST_USBDISK_IND_TS="$NOW_TS"; logger -t led_monitor "USB storage OK"; }
                USBDISK_STATE=1
            else
                [ "$USBDISK_STATE" = "1" ] && { POPUP="${POPUP:-usb_disk_alert}"; LAST_USBDISK_IND_TS="$NOW_TS"; logger -t led_monitor "USB storage ALERT"; }
                USBDISK_STATE=0
            fi
        else
            USBDISK_ENABLED=0
        fi

        if ap_is_setup; then
            AP_ENABLED=1
            if check_ap_backhaul_online; then
                [ "$AP_STATE" = "0" ] && { POPUP="${POPUP:-ap_backhaul_up}"; LAST_AP_IND_TS="$NOW_TS"; logger -t led_monitor "AP backhaul OK"; }
                AP_STATE=1
            else
                [ "$AP_STATE" = "1" ] && { POPUP="${POPUP:-ap_backhaul_down}"; LAST_AP_IND_TS="$NOW_TS"; logger -t led_monitor "AP backhaul DOWN"; }
                AP_STATE=0
            fi
        else
            AP_ENABLED=0
        fi

        if ddns_is_setup; then
            DDNS_ENABLED=1
            if check_ddns_online; then
                [ "$DDNS_STATE" = "0" ] && { POPUP="${POPUP:-ddns_ok}"; LAST_DDNS_IND_TS="$NOW_TS"; logger -t led_monitor "DDNS OK"; }
                DDNS_STATE=1
            else
                [ "$DDNS_STATE" = "1" ] && { POPUP="${POPUP:-ddns_fail}"; LAST_DDNS_IND_TS="$NOW_TS"; logger -t led_monitor "DDNS FAIL"; }
                DDNS_STATE=0
            fi
        else
            DDNS_ENABLED=0
        fi
    fi

    # 5. Night Stealth OR Collision-Free Priority Scheduler (at most ONE animation per slot, MIN_EVENT_GAP_S apart)
    NOW_TS="$(date +%s)"
    if [ "$NIGHT_NOW" -eq 1 ]; then
        apply_ambient_state "night_stealth" ""
        if [ "$ENABLE_SAFETY_LED" -eq 1 ] && [ "$NIGHT_SAFETY_BLIP" -eq 1 ] && [ -n "$HEALTH_ALERT_ANIM" ] && [ $((NOW_TS - LAST_MICRO_TS)) -ge 15 ]; then
            LAST_MICRO_TS="$NOW_TS"
            set_color red; msleep 60; set_color amber; msleep 60; set_color off
        elif [ "$NIGHT_MODE" = "micro" ] && [ $((NOW_TS - LAST_MICRO_TS)) -ge 15 ]; then
            LAST_MICRO_TS="$NOW_TS"
            if [ "$ONLINE" -eq 1 ]; then
                is_usb_dev "$ACTIVE_ROUTE_DEV" && set_color blue || { is_wwan_dev "$ACTIVE_ROUTE_DEV" && set_color purple || set_color green; }
            else
                set_color red
            fi
            msleep 40; set_color off
        elif [ "$NIGHT_CRITICAL_BLIP" -eq 1 ] && { { [ "$ADGUARD_ENABLED" -eq 1 ] && [ "$ADGUARD_STATE" -eq 0 ]; } || { [ "$HOMELAB_ENABLED" -eq 1 ] && [ "$HOMELAB_STATE" -eq 0 ]; } || { [ "$CCTV_ENABLED" -eq 1 ] && [ "$CCTV_STATE" -eq 0 ]; }; } && [ $((NOW_TS - LAST_MICRO_TS)) -ge 20 ]; then
            LAST_MICRO_TS="$NOW_TS"
            set_color purple; msleep 60; set_color off
        fi
    else
        RAN_ANIM=0

        # Priority 1: Hardware Safety Alert (every 3s, overrides slot gap on thermal/RAM overload)
        if [ "$ENABLE_SAFETY_LED" -eq 1 ] && [ -n "$HEALTH_ALERT_ANIM" ]; then
            if [ $((NOW_TS - LAST_HEALTH_ALERT_TS)) -ge "$HEALTH_ALERT_INTERVAL" ]; then
                LAST_HEALTH_ALERT_TS="$NOW_TS"
                logger -t led_monitor "SAFETY ALERT: $HEALTH_STATUS"
                play_anim "$HEALTH_ALERT_ANIM"
                RAN_ANIM=1
            fi
        fi

        # Priority 2: Instant State-Change Popup (new device, connect/disconnect, transition)
        if [ "$RAN_ANIM" -eq 0 ] && [ -n "$POPUP" ]; then
            play_anim "$POPUP"
            RAN_ANIM=1
        fi

        # Priority 3: Immediate Fault Alerts (spaced cleanly by MIN_EVENT_GAP_S=4s)
        if [ "$RAN_ANIM" -eq 0 ] && can_play_slot "$NOW_TS"; then
            if [ "$WIFI_RADIO_BAD" -eq 1 ] && [ $((NOW_TS - LAST_RADIO_ALERT_TS)) -ge "$WIFI_RADIO_INTERVAL" ]; then
                LAST_RADIO_ALERT_TS="$NOW_TS"; logger -t led_monitor "Wi-Fi Radio Alert: $WIFI_RADIO_DETAIL"
                play_anim wifi_radio_down; RAN_ANIM=1
            elif [ "$LINK_DROP_ANIM" = "link_1000to10" ] && [ $((NOW_TS - LAST_LINK_1000_10_TS)) -ge "$LINK_DROP_1000_10_INTERVAL" ]; then
                LAST_LINK_1000_10_TS="$NOW_TS"; logger -t led_monitor "Ethernet Speed Drop (1000->10M): $LINK_DROP_DETAIL"
                play_anim link_1000to10; RAN_ANIM=1
            elif [ "$LINK_DROP_ANIM" = "link_1000to100" ] && [ $((NOW_TS - LAST_LINK_1000_100_TS)) -ge "$LINK_DROP_1000_100_INTERVAL" ]; then
                LAST_LINK_1000_100_TS="$NOW_TS"; logger -t led_monitor "Ethernet Speed Drop (1000->100M): $LINK_DROP_DETAIL"
                play_anim link_1000to100; RAN_ANIM=1
            elif [ "$LINK_DROP_ANIM" = "link_100to10" ] && [ $((NOW_TS - LAST_LINK_100_10_TS)) -ge "$LINK_DROP_100_10_INTERVAL" ]; then
                LAST_LINK_100_10_TS="$NOW_TS"; logger -t led_monitor "Ethernet Speed Drop (100->10M): $LINK_DROP_DETAIL"
                play_anim link_100to10; RAN_ANIM=1
            elif [ "$AP_ENABLED" -eq 1 ] && [ "$AP_STATE" -eq 0 ] && [ $((NOW_TS - LAST_AP_IND_TS)) -ge "$AP_BACKHAUL_ALERT_INTERVAL" ]; then
                LAST_AP_IND_TS="$NOW_TS"; play_anim ap_backhaul_down; RAN_ANIM=1
            elif [ "$USBDISK_ENABLED" -eq 1 ] && [ "$USBDISK_STATE" -eq 0 ] && [ $((NOW_TS - LAST_USBDISK_IND_TS)) -ge "$USB_DISK_ALERT_INTERVAL" ]; then
                LAST_USBDISK_IND_TS="$NOW_TS"; play_anim usb_disk_alert; RAN_ANIM=1
            elif [ "$VPN_ENABLED" -eq 1 ] && [ "$VPN_STATE" -eq 0 ] && [ $((NOW_TS - LAST_VPN_IND_TS)) -ge "$VPN_ALERT_INTERVAL" ]; then
                LAST_VPN_IND_TS="$NOW_TS"; play_anim vpn_down; RAN_ANIM=1
            elif [ "$LATENCY_BAD" -eq 1 ] && [ $((NOW_TS - LAST_LAT_ALERT_TS)) -ge "$LATENCY_ALERT_INTERVAL" ]; then
                LAST_LAT_ALERT_TS="$NOW_TS"; logger -t led_monitor "High Latency: ${PING_MS}ms loss=${PING_LOSS}%"
                play_anim latency_warn; RAN_ANIM=1
            elif [ "$DDNS_ENABLED" -eq 1 ] && [ "$DDNS_STATE" -eq 0 ] && [ $((NOW_TS - LAST_DDNS_IND_TS)) -ge "$DDNS_ALERT_INTERVAL" ]; then
                LAST_DDNS_IND_TS="$NOW_TS"; play_anim ddns_fail; RAN_ANIM=1
            elif [ "$NTP_OK" -eq 0 ] && [ $((NOW_TS - LAST_NTP_ALERT_TS)) -ge "$NTP_WARN_INTERVAL" ]; then
                LAST_NTP_ALERT_TS="$NOW_TS"; play_anim ntp_warn; RAN_ANIM=1
            fi
        fi

        # Priority 4: Healthy Periodic Status Beats (30s / 2.5m / 3m / 3.5m / 4m / 4.5m / 5m / 6m — strict 4s slot spacing!)
        if [ "$RAN_ANIM" -eq 0 ] && can_play_slot "$NOW_TS"; then
            if [ "$ENABLE_SAFETY_LED" -eq 1 ] && [ -z "$HEALTH_ALERT_ANIM" ] && [ $((NOW_TS - LAST_HEALTH_OK_TS)) -ge "$HEALTH_OK_INTERVAL" ]; then
                LAST_HEALTH_OK_TS="$NOW_TS"; play_anim safe_ok; RAN_ANIM=1
            elif [ "$VPN_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_VPN_IND_TS)) -ge "$VPN_INTERVAL" ]; then
                LAST_VPN_IND_TS="$NOW_TS"
                [ "$VPN_STATE" -eq 1 ] && play_anim vpn_up || play_anim vpn_down
                RAN_ANIM=1
            elif [ "$ADGUARD_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_ADGUARD_IND_TS)) -ge "$ADGUARD_INTERVAL" ]; then
                LAST_ADGUARD_IND_TS="$NOW_TS"
                [ "$ADGUARD_STATE" -eq 1 ] && play_anim adguard_up || play_anim adguard_down
                RAN_ANIM=1
            elif [ "$USBDISK_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_USBDISK_IND_TS)) -ge "$USB_DISK_INTERVAL" ]; then
                LAST_USBDISK_IND_TS="$NOW_TS"
                [ "$USBDISK_STATE" -eq 1 ] && play_anim usb_disk_ok || play_anim usb_disk_alert
                RAN_ANIM=1
            elif [ "$HOMELAB_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_HOMELAB_IND_TS)) -ge "$HOMELAB_INTERVAL" ]; then
                LAST_HOMELAB_IND_TS="$NOW_TS"
                [ "$HOMELAB_STATE" -eq 1 ] && play_anim homelab_up || play_anim homelab_down
                RAN_ANIM=1
            elif [ "$AP_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_AP_IND_TS)) -ge "$AP_BACKHAUL_INTERVAL" ]; then
                LAST_AP_IND_TS="$NOW_TS"
                [ "$AP_STATE" -eq 1 ] && play_anim ap_backhaul_up || play_anim ap_backhaul_down
                RAN_ANIM=1
            elif [ "$CCTV_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_CCTV_IND_TS)) -ge "$CCTV_INTERVAL" ]; then
                LAST_CCTV_IND_TS="$NOW_TS"
                [ "$CCTV_STATE" -eq 1 ] && play_anim cctv_up || play_anim cctv_down
                RAN_ANIM=1
            elif [ "$DDNS_ENABLED" -eq 1 ] && [ $((NOW_TS - LAST_DDNS_IND_TS)) -ge "$DDNS_INTERVAL" ]; then
                LAST_DDNS_IND_TS="$NOW_TS"
                [ "$DDNS_STATE" -eq 1 ] && play_anim ddns_ok || play_anim ddns_fail
                RAN_ANIM=1
            elif [ "${GUEST_COUNT:-0}" -gt 0 ] && [ $((NOW_TS - LAST_GUEST_IND_TS)) -ge "$GUEST_CHECK_INTERVAL" ]; then
                LAST_GUEST_IND_TS="$NOW_TS"
                play_anim guest_active
                RAN_ANIM=1
            fi
        fi

        apply_ambient_state "$TARGET_STATE" "$NET_DEV"
    fi

    if [ $((NOW_TS - LAST_WRITE_TS)) -ge 3 ] || [ "${RAN_ANIM:-0}" -eq 1 ]; then
        LAST_WRITE_TS="$NOW_TS"
        write_status
    fi
    sleep 1
done

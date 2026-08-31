#!/system/bin/sh

STATE_DIR=/data/adb/coral_wifi_pmf_driver_fix_state
PENDING_FILE="$STATE_DIR/pending"
ACTIVE_FILE="$STATE_DIR/active"
SUCCESS_FILE="$STATE_DIR/boot-success"
LOG_FILE="$STATE_DIR/last-boot.log"

[ -f "$ACTIVE_FILE" ] || exit 0

attempt=0
while [ "$attempt" -lt 180 ]; do
    if [ "$(getprop sys.boot_completed)" = "1" ] &&
       [ -d /sys/module/wlan ] &&
       ip link show wlan0 >/dev/null 2>&1 &&
       pidof wpa_supplicant >/dev/null 2>&1; then
        printf 'boot_success uptime=%s build=%s wlan_refcnt=%s\n' \
            "$(cut -d' ' -f1 /proc/uptime)" \
            "$(getprop ro.build.id)" \
            "$(cat /sys/module/wlan/refcnt 2>/dev/null)" \
            > "$SUCCESS_FILE"
        printf 'boot_success pending_cleared uptime=%s\n' \
            "$(cut -d' ' -f1 /proc/uptime)" >> "$LOG_FILE"
        rm -f "$PENDING_FILE"
        sync
        exit 0
    fi
    sleep 1
    attempt=$((attempt + 1))
done

printf 'boot_validation_timeout pending_retained uptime=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" >> "$LOG_FILE"
sync
exit 0

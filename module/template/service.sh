#!/system/bin/sh

STATE_DIR=/data/adb/coral_wifi_pmf_driver_fix_state
PENDING_FILE="$STATE_DIR/pending"
ACTIVE_FILE="$STATE_DIR/active"
SUCCESS_FILE="$STATE_DIR/boot-success"
LOG_FILE="$STATE_DIR/last-boot.log"

[ -f "$ACTIVE_FILE" ] || exit 0

expected_build_id=$(sed -n 's/^build_id=//p' "$ACTIVE_FILE" 2>/dev/null)
active_profile=$(sed -n 's/^profile=//p' "$ACTIVE_FILE" 2>/dev/null)
OD_BIN=$(command -v od 2>/dev/null)
TR_BIN=$(command -v tr 2>/dev/null)

loaded_wlan_build_id() {
    note_file=/sys/module/wlan/notes/.note.gnu.build-id
    [ -r "$note_file" ] || return 1
    note_hex=$($OD_BIN -An -v -tx1 "$note_file" 2>/dev/null |
        $TR_BIN -d ' \n')
    case "$note_hex" in
        *474e5500*) printf '%s\n' "${note_hex##*474e5500}" ;;
        *) return 1 ;;
    esac
}

if [ -z "$expected_build_id" ] || [ -z "$active_profile" ] || \
   [ -z "$OD_BIN" ] || [ -z "$TR_BIN" ]; then
    printf 'boot_validation_unavailable pending_retained uptime=%s\n' \
        "$(cut -d' ' -f1 /proc/uptime)" >> "$LOG_FILE"
    exit 0
fi

attempt=0
while [ "$attempt" -lt 180 ]; do
    if [ "$(getprop sys.boot_completed)" = "1" ]; then
        loaded_build_id=$(loaded_wlan_build_id 2>/dev/null)
        if [ "$loaded_build_id" = "$expected_build_id" ]; then
            if ip link show wlan0 >/dev/null 2>&1; then
                wlan0_present=1
            else
                wlan0_present=0
            fi
            if pidof wpa_supplicant >/dev/null 2>&1; then
                supplicant_present=1
            else
                supplicant_present=0
            fi
            wifi_setting=$(settings get global wifi_on 2>/dev/null)
            case "$wifi_setting" in
                1|2) wifi_userspace_required=1 ;;
                *) wifi_userspace_required=0 ;;
            esac
            if [ "$wlan0_present" != "1" ]; then
                sleep 1
                attempt=$((attempt + 1))
                continue
            fi
            if [ "$wifi_userspace_required" = "1" ] && \
               [ "$supplicant_present" != "1" ]; then
                sleep 1
                attempt=$((attempt + 1))
                continue
            fi
            printf 'boot_success uptime=%s build=%s wlan_refcnt=%s profile=%s build_id=%s wlan0=%s supplicant=%s\n' \
                "$(cut -d' ' -f1 /proc/uptime)" \
                "$(getprop ro.build.id)" \
                "$(cat /sys/module/wlan/refcnt 2>/dev/null)" \
                "$active_profile" \
                "$loaded_build_id" \
                "$wlan0_present" \
                "$supplicant_present" \
                > "$SUCCESS_FILE"
            printf 'boot_success pending_cleared uptime=%s build_id=%s\n' \
                "$(cut -d' ' -f1 /proc/uptime)" "$loaded_build_id" \
                >> "$LOG_FILE"
            rm -f "$PENDING_FILE"
            sync
            exit 0
        fi
    fi
    sleep 1
    attempt=$((attempt + 1))
done

printf 'boot_validation_timeout pending_retained uptime=%s expected_build_id=%s actual_build_id=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" \
    "$expected_build_id" \
    "$(loaded_wlan_build_id 2>/dev/null)" >> "$LOG_FILE"
sync
exit 0

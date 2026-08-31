#!/system/bin/sh

MODDIR=${0%/*}
STATE_DIR=/data/adb/coral_wifi_pmf_driver_fix_state
COMPATIBILITY_FILE="$MODDIR/compatibility.conf"
PATCHED_MODULE="$MODDIR/payload/wlan.pmf.ko"
STOCK_MODULE="$MODDIR/payload/wlan.stock.ko"
PENDING_FILE="$STATE_DIR/pending"
ACTIVE_FILE="$STATE_DIR/active"
LOG_FILE="$STATE_DIR/last-boot.log"

mkdir -p "$STATE_DIR"
: > "$LOG_FILE"
exec >> "$LOG_FILE" 2>&1

printf 'start uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"

disable_module() {
    rm -f "$ACTIVE_FILE"
    touch "$MODDIR/disable"
    sync
}

if [ -f "$PENDING_FILE" ]; then
    printf 'rollback reason=previous_boot_did_not_clear_pending\n'
    cp "$PENDING_FILE" "$STATE_DIR/rollback-triggered"
    rm -f "$PENDING_FILE" "$ACTIVE_FILE"
    disable_module
    exit 0
fi

compatibility_ok=1

record_compatibility() {
    key=$1
    expected=$2
    actual=$3
    if [ -z "$expected" ] || [ "$actual" != "$expected" ]; then
        printf 'mismatch %s expected=%s actual=%s\n' \
            "$key" "$expected" "$actual"
        compatibility_ok=0
    else
        printf 'match %s value=%s\n' "$key" "$actual"
    fi
}

if [ ! -r "$COMPATIBILITY_FILE" ]; then
    printf 'mismatch compatibility_file expected=readable actual=missing\n'
    compatibility_ok=0
else
    # shellcheck disable=SC1090
    . "$COMPATIBILITY_FILE"

    printf 'context lineage_version=%s tested=%s\n' \
        "$(getprop ro.lineage.version)" "$TESTED_LINEAGE_VERSION"
    printf 'context build_id=%s tested=%s\n' \
        "$(getprop ro.build.id)" "$TESTED_BUILD_ID"
    printf 'context build_incremental=%s tested=%s\n' \
        "$(getprop ro.build.version.incremental)" \
        "$TESTED_BUILD_INCREMENTAL"
    printf 'context security_patch=%s tested=%s\n' \
        "$(getprop ro.build.version.security_patch)" \
        "$TESTED_SECURITY_PATCH"
    printf 'context slot_suffix=%s\n' "$(getprop ro.boot.slot_suffix)"

    record_compatibility device "$EXPECTED_DEVICE" \
        "$(getprop ro.product.device)"
    record_compatibility kernel_release "$EXPECTED_KERNEL_RELEASE" \
        "$(uname -r)"
    record_compatibility vendor_wlan_sha256 \
        "$EXPECTED_VENDOR_WLAN_SHA256" \
        "$(sha256sum /vendor/lib/modules/wlan.ko 2>/dev/null | cut -d' ' -f1)"
    record_compatibility stock_payload_sha256 \
        "$EXPECTED_STOCK_PAYLOAD_SHA256" \
        "$(sha256sum "$STOCK_MODULE" 2>/dev/null | cut -d' ' -f1)"
    record_compatibility patched_payload_sha256 \
        "$EXPECTED_PATCHED_PAYLOAD_SHA256" \
        "$(sha256sum "$PATCHED_MODULE" 2>/dev/null | cut -d' ' -f1)"
    payload_vermagic=$(/system/bin/modinfo "$PATCHED_MODULE" 2>/dev/null |
        /system/bin/sed -n 's/^vermagic:[[:space:]]*//p')
    record_compatibility patched_vermagic "$EXPECTED_VERMAGIC" \
        "$payload_vermagic"
fi

if [ "$compatibility_ok" != "1" ]; then
    printf 'abort reason=compatibility_gate\n'
    disable_module
    exit 0
fi

if [ ! -d /sys/module/wlan ]; then
    printf 'abort reason=stock_wlan_not_loaded\n'
    disable_module
    exit 0
fi

refcnt=$(cat /sys/module/wlan/refcnt 2>/dev/null)
if [ "$refcnt" != "0" ]; then
    printf 'abort reason=stock_wlan_busy refcnt=%s\n' "$refcnt"
    disable_module
    exit 0
fi

if [ "${CORAL_PMF_DRY_RUN:-0}" = "1" ]; then
    printf 'dry_run result=all_gates_passed refcnt=%s\n' "$refcnt"
    exit 0
fi

printf 'pending uptime=%s stock_refcnt=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" "$refcnt" > "$PENDING_FILE"
sync

if ! /system/bin/rmmod wlan; then
    printf 'abort reason=stock_rmmod_failed\n'
    rm -f "$PENDING_FILE" "$ACTIVE_FILE"
    disable_module
    exit 0
fi

printf 'stock_unloaded uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"

if ! /system/bin/insmod "$PATCHED_MODULE"; then
    printf 'patched_load_failed action=restore_stock_payload\n'
    if ! /system/bin/insmod "$STOCK_MODULE"; then
        printf 'stock_payload_load_failed action=restore_vendor_module\n'
        /system/bin/insmod /vendor/lib/modules/wlan.ko ||
            printf 'vendor_stock_load_failed\n'
    fi
    rm -f "$PENDING_FILE" "$ACTIVE_FILE"
    disable_module
    exit 0
fi

printf 'patched_loaded uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
printf 'patched_loaded uptime=%s sha256=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" \
    "$EXPECTED_PATCHED_PAYLOAD_SHA256" > "$ACTIVE_FILE"
sync
exit 0

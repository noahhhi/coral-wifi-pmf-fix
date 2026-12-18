#!/system/bin/sh

MODDIR=${0%/*}
STATE_DIR=/data/adb/coral_wifi_pmf_driver_fix_state
PROFILES_DIR="$MODDIR/profiles"
PENDING_FILE="$STATE_DIR/pending"
ACTIVE_FILE="$STATE_DIR/active"
SUCCESS_FILE="$STATE_DIR/boot-success"
ROLLBACK_FILE="$STATE_DIR/rollback-triggered"
LOG_FILE="$STATE_DIR/last-boot.log"

mkdir -p "$STATE_DIR"
: > "$LOG_FILE"
exec >> "$LOG_FILE" 2>&1

printf 'start uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"

disable_module() {
    rm -f "$ACTIVE_FILE"
    if touch "$MODDIR/disable"; then
        sync
        return 0
    fi
    printf 'error action=disable_module_failed\n'
    sync
    return 1
}

if [ -f "$PENDING_FILE" ]; then
    printf 'rollback reason=previous_boot_did_not_clear_pending\n'
    cp "$PENDING_FILE" "$ROLLBACK_FILE"
    if disable_module; then
        rm -f "$PENDING_FILE"
    else
        printf 'rollback pending_retained=1\n'
    fi
    exit 0
fi

# Installation writes only Magisk's staging directory. Shared v1.0 state is
# retired here, after the new module has actually become active on a boot and
# after any uncleared pending guard has had a chance to trigger.
rm -f "$ACTIVE_FILE" "$SUCCESS_FILE" "$ROLLBACK_FILE"

profile_value() {
    profile_file=$1
    profile_key=$2
    profile_count=$(grep -c "^${profile_key}=" "$profile_file" 2>/dev/null)
    [ "$profile_count" = "1" ] || return 1
    sed -n "s/^${profile_key}=//p" "$profile_file"
}

is_sha256() {
    [ "${#1}" -eq 64 ] || return 1
    case "$1" in
        *[!0-9a-f]*) return 1 ;;
    esac
}

is_build_id() {
    [ "${#1}" -ge 16 ] && [ "${#1}" -le 128 ] || return 1
    case "$1" in
        *[!0-9a-f]*) return 1 ;;
    esac
}

module_vermagic() {
    "$MODINFO_BIN" "$1" 2>/dev/null |
        sed -n 's/^vermagic:[[:space:]]*//p' |
        head -n 1
}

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

record_match() {
    match_key=$1
    match_expected=$2
    match_actual=$3
    if [ -z "$match_expected" ] || [ "$match_actual" != "$match_expected" ]; then
        printf 'profile=%s mismatch %s expected=%s actual=%s\n' \
            "$candidate_id" "$match_key" "$match_expected" "$match_actual"
        candidate_ok=0
    else
        printf 'profile=%s match %s value=%s\n' \
            "$candidate_id" "$match_key" "$match_actual"
    fi
}

record_reference() {
    reference_key=$1
    reference_expected=$2
    reference_actual=$3
    if [ "$reference_actual" = "$reference_expected" ]; then
        printf 'profile=%s verified_baseline %s value=%s\n' \
            "$candidate_id" "$reference_key" "$reference_actual"
    else
        printf 'profile=%s baseline_differs %s reference=%s actual=%s action=continue_same_kernel_vermagic\n' \
            "$candidate_id" "$reference_key" "$reference_expected" "$reference_actual"
    fi
}

profile_matches() {
    candidate_dir=$1
    candidate_file="$candidate_dir/compatibility.conf"
    candidate_patched="$candidate_dir/wlan.pmf.ko"
    candidate_stock="$candidate_dir/wlan.stock.ko"
    candidate_id=$(profile_value "$candidate_file" PROFILE_ID) || candidate_id=
    expected_kernel=$(profile_value "$candidate_file" EXPECTED_KERNEL_RELEASE) || expected_kernel=
    # Only the kernel selected at install time has a captured stock object.
    [ -n "$expected_kernel" ] && [ "$expected_kernel" = "$running_kernel" ] || return 1
    vendor_config_path=$(profile_value "$candidate_file" VENDOR_WLAN_PATH) || vendor_config_path=
    reference_vendor_sha=$(profile_value "$candidate_file" REFERENCE_VENDOR_WLAN_SHA256) || reference_vendor_sha=
    expected_patched_sha=$(profile_value "$candidate_file" EXPECTED_PATCHED_PAYLOAD_SHA256) || expected_patched_sha=
    expected_patched_build_id=$(profile_value "$candidate_file" EXPECTED_PATCHED_BUILD_ID) || expected_patched_build_id=
    expected_vermagic=$(profile_value "$candidate_file" EXPECTED_VERMAGIC) || expected_vermagic=
    candidate_ok=1

    unknown_keys=$(sed -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' \
        "$candidate_file" 2>/dev/null |
        cut -d= -f1 |
        grep -Ev '^(PROFILE_ID|EXPECTED_KERNEL_RELEASE|VENDOR_WLAN_PATH|REFERENCE_VENDOR_WLAN_SHA256|EXPECTED_PATCHED_PAYLOAD_SHA256|EXPECTED_PATCHED_BUILD_ID|EXPECTED_VERMAGIC)$' || true)
    [ -z "$unknown_keys" ] || candidate_ok=0

    case "$candidate_id" in
        ''|.*|*[!A-Za-z0-9._-]*) candidate_ok=0 ;;
    esac
    [ "$candidate_id" = "${candidate_dir##*/}" ] || candidate_ok=0
    [ -n "$expected_kernel" ] && [ -n "$expected_vermagic" ] || candidate_ok=0
    is_sha256 "$reference_vendor_sha" || candidate_ok=0
    is_sha256 "$expected_patched_sha" || candidate_ok=0
    is_build_id "$expected_patched_build_id" || candidate_ok=0
    case "$vendor_config_path" in
        /vendor/*|/vendor_dlkm/*|/odm/*|/odm_dlkm/*|/system_dlkm/*) ;;
        *) candidate_ok=0 ;;
    esac
    case "$vendor_config_path" in
        *..*|*[[:space:]]*) candidate_ok=0 ;;
    esac
    vendor_module=$($READLINK_BIN -f "$vendor_config_path" 2>/dev/null)
    case "$vendor_module" in
        /vendor/*|/vendor_dlkm/*|/odm/*|/odm_dlkm/*|/system_dlkm/*) ;;
        *) candidate_ok=0 ;;
    esac
    [ -r "$vendor_module" ] && [ -f "$candidate_patched" ] && \
        [ -f "$candidate_stock" ] || candidate_ok=0

    if [ "$candidate_ok" != "1" ]; then
        printf 'profile=%s mismatch configuration expected=valid actual=invalid\n' \
            "${candidate_id:-unknown}"
        return 1
    fi

    actual_vendor_sha=$($SHA256_BIN "$vendor_module" 2>/dev/null | cut -d' ' -f1)
    actual_stock_sha=$($SHA256_BIN "$candidate_stock" 2>/dev/null | cut -d' ' -f1)
    actual_patched_sha=$($SHA256_BIN "$candidate_patched" 2>/dev/null | cut -d' ' -f1)
    vendor_vermagic=$(module_vermagic "$vendor_module")
    stock_vermagic=$(module_vermagic "$candidate_stock")
    patched_vermagic=$(module_vermagic "$candidate_patched")

    is_sha256 "$actual_vendor_sha" || candidate_ok=0
    is_sha256 "$actual_stock_sha" || candidate_ok=0
    is_sha256 "$actual_patched_sha" || candidate_ok=0

    record_match kernel_release "$expected_kernel" "$running_kernel"
    record_match captured_stock_matches_vendor "$actual_vendor_sha" "$actual_stock_sha"
    record_match patched_payload_sha256 "$expected_patched_sha" "$actual_patched_sha"
    record_match vendor_vermagic "$expected_vermagic" "$vendor_vermagic"
    record_match captured_stock_vermagic "$expected_vermagic" "$stock_vermagic"
    record_match patched_vermagic "$expected_vermagic" "$patched_vermagic"
    record_reference vendor_wlan_sha256 "$reference_vendor_sha" "$actual_vendor_sha"

    [ "$candidate_ok" = "1" ]
}

if [ ! -d "$PROFILES_DIR" ]; then
    printf 'abort reason=profiles_directory_missing\n'
    disable_module
    exit 0
fi

SHA256_BIN=$(command -v sha256sum 2>/dev/null)
READLINK_BIN=$(command -v readlink 2>/dev/null)
OD_BIN=$(command -v od 2>/dev/null)
TR_BIN=$(command -v tr 2>/dev/null)
if [ -z "$SHA256_BIN" ] || [ -z "$READLINK_BIN" ] || \
   [ -z "$OD_BIN" ] || [ -z "$TR_BIN" ]; then
    printf 'abort reason=required_tool_unavailable\n'
    disable_module
    exit 0
fi
if [ -x /system/bin/modinfo ]; then
    MODINFO_BIN=/system/bin/modinfo
else
    MODINFO_BIN=$(command -v modinfo 2>/dev/null)
fi
if [ -z "$MODINFO_BIN" ]; then
    printf 'abort reason=modinfo_unavailable\n'
    disable_module
    exit 0
fi

running_kernel=$(uname -r)
matched_count=0
selected_profile=
selected_patched=
selected_stock=
selected_vendor=
selected_patched_sha=
selected_patched_build_id=
for profile_file in "$PROFILES_DIR"/*/compatibility.conf; do
    [ -f "$profile_file" ] || continue
    profile_dir=${profile_file%/*}
    if profile_matches "$profile_dir"; then
        matched_count=$((matched_count + 1))
        selected_profile=$candidate_id
        selected_patched=$candidate_patched
        selected_stock=$candidate_stock
        selected_vendor=$vendor_module
        selected_patched_sha=$expected_patched_sha
        selected_patched_build_id=$expected_patched_build_id
    fi
done

if [ "$matched_count" != "1" ]; then
    printf 'abort reason=profile_match_count count=%s kernel=%s\n' "$matched_count" "$running_kernel"
    disable_module
    exit 0
fi

printf 'selected profile=%s slot_suffix=%s\n' \
    "$selected_profile" "$(getprop ro.boot.slot_suffix)"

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

if [ "${WIFI_PMF_DRY_RUN:-0}" = "1" ]; then
    printf 'dry_run result=all_gates_passed profile=%s refcnt=%s\n' \
        "$selected_profile" "$refcnt"
    exit 0
fi

if ! printf 'pending uptime=%s profile=%s stock_refcnt=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" "$selected_profile" "$refcnt" \
    > "$PENDING_FILE" || ! sync; then
    printf 'abort reason=pending_guard_write_failed\n'
    disable_module
    exit 0
fi

if ! /system/bin/rmmod wlan; then
    printf 'abort reason=stock_rmmod_failed\n'
    if disable_module; then
        rm -f "$PENDING_FILE"
    else
        printf 'abort pending_retained=1\n'
    fi
    exit 0
fi

printf 'stock_unloaded uptime=%s profile=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" "$selected_profile"

restore_stock() {
    printf 'restore action=device_captured_stock profile=%s\n' "$selected_profile"
    if /system/bin/insmod "$selected_stock"; then
        printf 'restore result=device_captured_stock_loaded\n'
        return 0
    fi
    printf 'restore action=current_vendor_module path=%s\n' "$selected_vendor"
    if /system/bin/insmod "$selected_vendor"; then
        printf 'restore result=current_vendor_module_loaded\n'
        return 0
    fi
    printf 'restore result=all_stock_loads_failed\n'
    return 1
}

if ! /system/bin/insmod "$selected_patched"; then
    printf 'patched_load_failed profile=%s\n' "$selected_profile"
    stock_restored=0
    restore_stock && stock_restored=1
    if disable_module; then
        if [ "$stock_restored" = "1" ]; then
            rm -f "$PENDING_FILE"
        else
            printf 'patched_load_failed pending_retained=1 reason=stock_restore_failed\n'
        fi
    else
        printf 'patched_load_failed pending_retained=1\n'
    fi
    exit 0
fi

loaded_build_id=$(loaded_wlan_build_id 2>/dev/null)
if [ "$loaded_build_id" != "$selected_patched_build_id" ]; then
    printf 'patched_identity_mismatch expected_build_id=%s actual_build_id=%s\n' \
        "$selected_patched_build_id" "$loaded_build_id"
    stock_restored=0
    if /system/bin/rmmod wlan; then
        restore_stock && stock_restored=1
    else
        printf 'patched_identity_mismatch action=rmmod_failed\n'
    fi
    if disable_module; then
        if [ "$stock_restored" = "1" ]; then
            rm -f "$PENDING_FILE"
        else
            printf 'patched_identity_mismatch pending_retained=1 reason=stock_restore_failed\n'
        fi
    else
        printf 'patched_identity_mismatch pending_retained=1\n'
    fi
    exit 0
fi

printf 'patched_loaded uptime=%s profile=%s build_id=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" "$selected_profile" "$loaded_build_id"
{
    printf 'profile=%s\n' "$selected_profile"
    printf 'sha256=%s\n' "$selected_patched_sha"
    printf 'build_id=%s\n' "$selected_patched_build_id"
    printf 'uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
} > "$ACTIVE_FILE"
sync
exit 0

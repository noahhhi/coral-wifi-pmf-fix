#!/system/bin/sh

ui_print "- Installing profile-based optional-PMF qcacld fix"
ui_print "- Matching the kernel release and module vermagic"
ui_print "- Capturing the stock fallback from this device"

# Keep the v1.0 internal ID/state path so Magisk performs an in-place upgrade
# instead of running two wlan replacement modules on the next boot.
PROFILES_DIR="$MODPATH/profiles"

profile_value() {
    value_file=$1
    value_key=$2
    value_count=$(grep -c "^${value_key}=" "$value_file" 2>/dev/null)
    [ "$value_count" = "1" ] || return 1
    sed -n "s/^${value_key}=//p" "$value_file"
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

record_install_match() {
    match_key=$1
    match_expected=$2
    match_actual=$3
    if [ -z "$match_expected" ] || [ "$match_actual" != "$match_expected" ]; then
        ui_print "! profile=$candidate_id mismatch $match_key"
        candidate_ok=0
    else
        ui_print "- profile=$candidate_id match $match_key"
    fi
}

record_install_reference() {
    reference_key=$1
    reference_expected=$2
    reference_actual=$3
    if [ "$reference_actual" = "$reference_expected" ]; then
        ui_print "- profile=$candidate_id verified baseline $reference_key"
    else
        ui_print "! profile=$candidate_id differs from tested baseline $reference_key"
        ui_print "! continuing because kernel release and vermagic match"
    fi
}

profile_matches_install() {
    candidate_dir=$1
    candidate_file="$candidate_dir/compatibility.conf"
    candidate_patched="$candidate_dir/wlan.pmf.ko"
    candidate_id=$(profile_value "$candidate_file" PROFILE_ID) || candidate_id=
    expected_kernel=$(profile_value "$candidate_file" EXPECTED_KERNEL_RELEASE) || expected_kernel=
    # Other kernels in a multi-profile ZIP need no vendor or payload I/O.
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
    [ -r "$vendor_module" ] && [ -f "$candidate_patched" ] || candidate_ok=0

    if [ "$candidate_ok" != "1" ]; then
        ui_print "! profile=${candidate_id:-unknown} invalid configuration or files"
        return 1
    fi

    actual_vendor_sha=$($SHA256_BIN "$vendor_module" 2>/dev/null | cut -d' ' -f1)
    actual_patched_sha=$($SHA256_BIN "$candidate_patched" 2>/dev/null | cut -d' ' -f1)
    vendor_vermagic=$(module_vermagic "$vendor_module")
    patched_vermagic=$(module_vermagic "$candidate_patched")

    is_sha256 "$actual_vendor_sha" || candidate_ok=0
    is_sha256 "$actual_patched_sha" || candidate_ok=0

    record_install_match kernel_release "$expected_kernel" "$running_kernel"
    record_install_match patched_payload_sha256 "$expected_patched_sha" "$actual_patched_sha"
    record_install_match vendor_vermagic "$expected_vermagic" "$vendor_vermagic"
    record_install_match patched_vermagic "$expected_vermagic" "$patched_vermagic"
    record_install_reference vendor_wlan_sha256 "$reference_vendor_sha" "$actual_vendor_sha"

    [ "$candidate_ok" = "1" ]
}

[ "${BOOTMODE:-false}" = "true" ] || \
    abort "Install only from Magisk while Android is booted; recovery is unsupported"
case "$MODPATH" in
    /data/adb/modules_update/*) ;;
    *) abort "Unexpected module staging path; refusing a non-atomic install" ;;
esac
[ -d "$PROFILES_DIR" ] || abort "Profiles directory missing"
SHA256_BIN=$(command -v sha256sum 2>/dev/null)
[ -n "$SHA256_BIN" ] || abort "sha256sum is unavailable"
READLINK_BIN=$(command -v readlink 2>/dev/null)
[ -n "$READLINK_BIN" ] || abort "readlink is unavailable"
if [ -x /system/bin/modinfo ]; then
    MODINFO_BIN=/system/bin/modinfo
else
    MODINFO_BIN=$(command -v modinfo 2>/dev/null)
fi
[ -n "$MODINFO_BIN" ] || abort "modinfo is unavailable"

# Always capture a fresh fallback. This also prevents a stale copy from a
# previous update from being mistaken for the current device's vendor module.
for stale_stock in "$PROFILES_DIR"/*/wlan.stock.ko \
                   "$PROFILES_DIR"/*/.wlan.stock.tmp.*.ko; do
    [ -e "$stale_stock" ] || continue
    rm -f "$stale_stock"
done

running_kernel=$(uname -r) || abort "Unable to read kernel release"
matched_count=0
selected_profile=
selected_dir=
selected_vendor=
selected_vendor_sha=
selected_vermagic=
for profile_file in "$PROFILES_DIR"/*/compatibility.conf; do
    [ -f "$profile_file" ] || continue
    profile_dir=${profile_file%/*}
    if profile_matches_install "$profile_dir"; then
        matched_count=$((matched_count + 1))
        selected_profile=$candidate_id
        selected_dir=$candidate_dir
        selected_vendor=$vendor_module
        selected_vendor_sha=$actual_vendor_sha
        selected_vermagic=$expected_vermagic
    fi
done

[ "$matched_count" = "1" ] || \
    abort "Expected one compatible profile for $running_kernel; found $matched_count"

capture_tmp="$selected_dir/.wlan.stock.tmp.$$.ko"
captured_stock="$selected_dir/wlan.stock.ko"
rm -f "$capture_tmp" "$captured_stock"
source_sha_before=$($SHA256_BIN "$selected_vendor" 2>/dev/null | cut -d' ' -f1)
if [ -z "$source_sha_before" ] || ! is_sha256 "$source_sha_before"; then
    abort "Unable to hash vendor wlan.ko before capture"
fi
[ "$source_sha_before" = "$selected_vendor_sha" ] || \
    abort "Vendor wlan.ko changed before capture"
cp -f "$selected_vendor" "$capture_tmp" || abort "Unable to capture vendor wlan.ko"
[ -s "$capture_tmp" ] || {
    rm -f "$capture_tmp"
    abort "Captured stock wlan.ko is empty"
}
captured_sha=$($SHA256_BIN "$capture_tmp" 2>/dev/null | cut -d' ' -f1)
captured_vermagic=$(module_vermagic "$capture_tmp")
source_sha_after=$($SHA256_BIN "$selected_vendor" 2>/dev/null | cut -d' ' -f1)
is_sha256 "$captured_sha" || {
    rm -f "$capture_tmp"
    abort "Unable to hash captured stock wlan.ko"
}
is_sha256 "$source_sha_after" || {
    rm -f "$capture_tmp"
    abort "Unable to hash vendor wlan.ko after capture"
}
[ "$captured_sha" = "$source_sha_before" ] || {
    rm -f "$capture_tmp"
    abort "Captured stock wlan.ko hash mismatch"
}
[ "$captured_vermagic" = "$selected_vermagic" ] || {
    rm -f "$capture_tmp"
    abort "Captured stock wlan.ko vermagic mismatch"
}
[ "$source_sha_after" = "$source_sha_before" ] || {
    rm -f "$capture_tmp"
    abort "Vendor wlan.ko changed during capture"
}
set_perm "$capture_tmp" 0 0 0644
sync
mv -f "$capture_tmp" "$captured_stock" || abort "Unable to commit stock fallback"
sync

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/customize.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm_recursive "$MODPATH/profiles" 0 0 0755 0644

ui_print "- Selected profile: $selected_profile"
ui_print "- Captured stock wlan.ko from: $selected_vendor"
ui_print "- Captured stock SHA-256: $captured_sha"
ui_print "- Stock fallback and next-boot guard are ready"
sync

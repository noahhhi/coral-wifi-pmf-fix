#!/bin/sh

set -eu

[ "$#" -eq 1 ] || {
    printf 'usage: %s MODULE_ZIP\n' "$0" >&2
    exit 2
}

module_zip=$1
[ -f "$module_zip" ] || exit 2

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

module_build_id() {
    module_file=$1
    if command -v readelf >/dev/null 2>&1; then
        readelf -n "$module_file" 2>/dev/null |
            sed -n 's/.*Build ID:[[:space:]]*//p' | head -n 1 |
            tr 'A-F' 'a-f'
    elif command -v llvm-readelf >/dev/null 2>&1; then
        llvm-readelf -n "$module_file" 2>/dev/null |
            sed -n 's/.*Build ID:[[:space:]]*//p' | head -n 1 |
            tr 'A-F' 'a-f'
    else
        file "$module_file" 2>/dev/null |
            sed -n 's/.*BuildID\[[^]]*\]=\([0-9A-Fa-f]*\).*/\1/p' |
            head -n 1 | tr 'A-F' 'a-f'
    fi
}

module_vermagic() {
    strings -a "$1" 2>/dev/null |
        sed -n 's/^vermagic=//p' | head -n 1
}

profile_value() {
    value_file=$1
    value_key=$2
    value_count=$(grep -c "^${value_key}=" "$value_file" 2>/dev/null)
    [ "$value_count" = "1" ] || return 1
    sed -n "s/^${value_key}=//p" "$value_file"
}

verify_base=$(mktemp -d "${TMPDIR:-/tmp}/coral-pmf-verify.XXXXXX")
verify_root="$verify_base/extracted"
entry_list="$verify_base/archive-entries"
trap 'rm -rf "$verify_base"' EXIT HUP INT TERM
mkdir -p "$verify_root"

# Validate the central-directory names before extraction.  Comparing the
# reported entry count with the line-oriented listing also makes embedded
# newlines fail closed instead of turning into ambiguous path records.
unzip -tq "$module_zip" >/dev/null
unzip -Z1 "$module_zip" > "$entry_list"
reported_entry_count=$(unzip -Z -t "$module_zip" |
    awk 'NR == 1 { print $1; exit }')
listed_entry_count=$(wc -l < "$entry_list" | tr -d '[:space:]')
case "$reported_entry_count:$listed_entry_count" in
    *[!0-9:]*|:|*:)
        printf 'unable to determine archive entry count\n' >&2
        exit 1
        ;;
esac
[ "$reported_entry_count" -gt 0 ] &&
    [ "$reported_entry_count" = "$listed_entry_count" ] || {
        printf 'archive entry count/listing mismatch\n' >&2
        exit 1
    }

invalid_entry_chars=$(LC_ALL=C grep -n '[^A-Za-z0-9._/-]' \
    "$entry_list" || true)
[ -z "$invalid_entry_chars" ] || {
    printf 'archive contains an entry with unsafe characters:\n%s\n' \
        "$invalid_entry_chars" >&2
    exit 1
}

while IFS= read -r entry; do
    case "$entry" in
        ''|/*|*\\*|*:*)
            printf 'unsafe archive entry path: %s\n' "$entry" >&2
            exit 1
            ;;
    esac
    case "/$entry/" in
        */../*|*/./*|*//* )
            printf 'unsafe archive entry path: %s\n' "$entry" >&2
            exit 1
            ;;
    esac
done < "$entry_list"

duplicate_entries=$(LC_ALL=C sort "$entry_list" | uniq -d)
[ -z "$duplicate_entries" ] || {
    printf 'duplicate archive entries:\n%s\n' "$duplicate_entries" >&2
    exit 1
}

regular_entry_count=$(zipinfo -l "$module_zip" |
    awk '$1 ~ /^-/ { count++ } END { print count + 0 }')
[ "$regular_entry_count" = "$reported_entry_count" ] || {
    printf 'archive must contain regular files only\n' >&2
    exit 1
}

unzip -q "$module_zip" -d "$verify_root"

for required_file in customize.sh module.prop post-fs-data.sh service.sh uninstall.sh; do
    [ -f "$verify_root/$required_file" ] || {
        printf 'missing required file: %s\n' "$required_file" >&2
        exit 1
    }
done

unexpected_files=$(CDPATH='' cd -- "$verify_root" &&
    find . -type f -print | sed 's#^./##' |
    grep -Ev '^(customize\.sh|module\.prop|post-fs-data\.sh|service\.sh|uninstall\.sh|profiles/[A-Za-z0-9._-]+/(compatibility\.conf|wlan\.pmf\.ko))$' || true)
[ -z "$unexpected_files" ] || {
    printf 'unexpected archive files:\n%s\n' "$unexpected_files" >&2
    exit 1
}

if unzip -Z1 "$module_zip" | grep -Eq '(^|/)wlan\.stock\.ko$'; then
    printf 'release archive must not distribute wlan.stock.ko\n' >&2
    exit 1
fi

for script in customize.sh post-fs-data.sh service.sh uninstall.sh; do
    sh -n "$verify_root/$script"
done

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
grep -Fqx 'id=coral_wifi_pmf_driver_fix' "$verify_root/module.prop"
cmp -s "$script_dir/../module/template/module.prop" "$verify_root/module.prop" || {
    printf 'module metadata differs from this release\n' >&2
    exit 1
}
# These are literal source-code policy checks, not shell expressions.
# shellcheck disable=SC2016
grep -Fq '[ "${BOOTMODE:-false}" = "true" ]' "$verify_root/customize.sh"
# shellcheck disable=SC2016
grep -Fq 'cp -f "$selected_vendor" "$capture_tmp"' "$verify_root/customize.sh"
grep -Fq 'captured_stock_matches_vendor' "$verify_root/post-fs-data.sh"
grep -Fq 'loaded_wlan_build_id' "$verify_root/service.sh"
if grep -Fq '/data/adb/coral_wifi_pmf_driver_fix_state' \
    "$verify_root/customize.sh"; then
    printf 'installer must not modify shared v1.0 state before activation\n' >&2
    exit 1
fi

if grep -R -n 'EXPECTED_SLOT_SUFFIX\|EXPECTED_DEVICE\|EXPECTED_ROM_\|EXPECTED_BUILD_' \
    "$verify_root" >/dev/null 2>&1; then
    printf 'unexpected slot, device, or ROM-name/version gate\n' >&2
    exit 1
fi

profile_count=0
profile_keys_file="$verify_root/.profile-keys.verify"
: > "$profile_keys_file"
for conf in "$verify_root"/profiles/*/compatibility.conf; do
    [ -f "$conf" ] || continue
    profile_count=$((profile_count + 1))
    profile_dir=${conf%/*}
    unknown_keys=$(sed -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' "$conf" |
        cut -d= -f1 |
        grep -Ev '^(PROFILE_ID|EXPECTED_KERNEL_RELEASE|VENDOR_WLAN_PATH|REFERENCE_VENDOR_WLAN_SHA256|EXPECTED_PATCHED_PAYLOAD_SHA256|EXPECTED_PATCHED_BUILD_ID|EXPECTED_VERMAGIC)$' || true)
    [ -z "$unknown_keys" ] || exit 1
    profile_id=$(profile_value "$conf" PROFILE_ID) || exit 1
    [ "$profile_id" = "${profile_dir##*/}" ] || exit 1
    expected_kernel=$(profile_value "$conf" EXPECTED_KERNEL_RELEASE) || exit 1
    vendor_path=$(profile_value "$conf" VENDOR_WLAN_PATH) || exit 1
    reference_vendor=$(profile_value "$conf" REFERENCE_VENDOR_WLAN_SHA256) || exit 1
    expected_patched=$(profile_value "$conf" EXPECTED_PATCHED_PAYLOAD_SHA256) || exit 1
    expected_build_id=$(profile_value "$conf" EXPECTED_PATCHED_BUILD_ID) || exit 1
    expected_vermagic=$(profile_value "$conf" EXPECTED_VERMAGIC) || exit 1
    [ -n "$expected_kernel" ] && [ -n "$expected_vermagic" ] || exit 1
    case "$expected_vermagic" in
        "$expected_kernel "*) ;;
        *) exit 1 ;;
    esac
    case "$vendor_path" in
        /vendor/*|/vendor_dlkm/*|/odm/*|/odm_dlkm/*|/system_dlkm/*) ;;
        *) exit 1 ;;
    esac
    activation_key="$expected_kernel|$expected_vermagic|$vendor_path"
    ! grep -Fqx "$activation_key" "$profile_keys_file" || exit 1
    printf '%s\n' "$activation_key" >> "$profile_keys_file"
    printf '%s\n' "$reference_vendor" | grep -Eq '^[0-9a-f]{64}$'
    printf '%s\n' "$expected_patched" | grep -Eq '^[0-9a-f]{64}$'
    printf '%s\n' "$expected_build_id" | grep -Eq '^[0-9a-f]{16,128}$'
    [ "$(sha256_file "$profile_dir/wlan.pmf.ko")" = "$expected_patched" ]
    [ "$(module_build_id "$profile_dir/wlan.pmf.ko")" = "$expected_build_id" ]
    [ "$(module_vermagic "$profile_dir/wlan.pmf.ko")" = "$expected_vermagic" ]
done
[ "$profile_count" -gt 0 ] || {
    printf 'archive contains no compatibility profiles\n' >&2
    exit 1
}

printf 'PASS %s profiles=%s stock_payloads=0 sha256=%s\n' \
    "$module_zip" "$profile_count" "$(sha256_file "$module_zip")"

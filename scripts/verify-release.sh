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

expected_patched=23a99018447b0fde1f5019aebbdfe262b1c5ba3705de28e636f5696c0c8cd378
expected_stock=0138e9e4469fdd559f2c0745374ef47ccd79fe542ba36c7e2f94f7b959bf08d0

verify_root=$(mktemp -d "${TMPDIR:-/tmp}/coral-pmf-verify.XXXXXX")
trap 'rm -rf "$verify_root"' EXIT HUP INT TERM
unzip -q "$module_zip" -d "$verify_root"

expected_files='compatibility.conf
customize.sh
module.prop
payload/wlan.pmf.ko
payload/wlan.stock.ko
post-fs-data.sh
service.sh
uninstall.sh'
actual_files=$(CDPATH='' cd -- "$verify_root" &&
    LC_ALL=C find . -type f -print | sed 's#^./##' | LC_ALL=C sort)
[ "$actual_files" = "$expected_files" ] || {
    printf 'unexpected archive file list:\n%s\n' "$actual_files" >&2
    exit 1
}

for script in customize.sh post-fs-data.sh service.sh uninstall.sh; do
    sh -n "$verify_root/$script"
done

grep -q '^id=coral_wifi_pmf_driver_fix$' "$verify_root/module.prop"
grep -q '^version=1.0.0-preview1$' "$verify_root/module.prop"

if grep -R -n 'coral_mixed_hdr\|EXPECTED_SLOT_SUFFIX' \
    "$verify_root" >/dev/null 2>&1; then
    printf 'unexpected display-module dependency or slot gate\n' >&2
    exit 1
fi

actual_patched=$(sha256_file "$verify_root/payload/wlan.pmf.ko")
actual_stock=$(sha256_file "$verify_root/payload/wlan.stock.ko")
[ "$actual_patched" = "$expected_patched" ]
[ "$actual_stock" = "$expected_stock" ]
grep -q "EXPECTED_VENDOR_WLAN_SHA256=$expected_stock" \
    "$verify_root/compatibility.conf"
grep -q "EXPECTED_PATCHED_PAYLOAD_SHA256=$expected_patched" \
    "$verify_root/compatibility.conf"

unzip -tq "$module_zip" >/dev/null
printf 'PASS %s sha256=%s\n' "$module_zip" "$(sha256_file "$module_zip")"

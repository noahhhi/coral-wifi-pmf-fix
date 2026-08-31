#!/bin/sh

set -eu

usage() {
    printf 'usage: %s PATCHED_WLAN_KO STOCK_WLAN_KO OUTPUT_DIR\n' "$0" >&2
    exit 2
}

[ "$#" -eq 3 ] || usage

patched_module=$1
stock_module=$2
output_dir=$3
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
repo_dir=$(CDPATH='' cd -- "$script_dir/.." && pwd)
template_dir="$repo_dir/module/template"

[ -f "$patched_module" ] || usage
[ -f "$stock_module" ] || usage
mkdir -p "$output_dir"
output_dir=$(CDPATH='' cd -- "$output_dir" && pwd)

expected_patched=23a99018447b0fde1f5019aebbdfe262b1c5ba3705de28e636f5696c0c8cd378
expected_stock=0138e9e4469fdd559f2c0745374ef47ccd79fe542ba36c7e2f94f7b959bf08d0
zip_name=coral-wifi-pmf-fix-v1.0.0-preview1.zip

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

actual_patched=$(sha256_file "$patched_module")
actual_stock=$(sha256_file "$stock_module")

[ "$actual_patched" = "$expected_patched" ] || {
    printf 'patched payload SHA-256 mismatch\n' >&2
    exit 1
}
[ "$actual_stock" = "$expected_stock" ] || {
    printf 'stock payload SHA-256 mismatch\n' >&2
    exit 1
}

stage_root=$(mktemp -d "${TMPDIR:-/tmp}/coral-pmf-package.XXXXXX")
trap 'rm -rf "$stage_root"' EXIT HUP INT TERM
stage="$stage_root/module"
mkdir -p "$stage"
cp -R "$template_dir/." "$stage/"
rm -f "$stage/payload/README.md"
cp "$patched_module" "$stage/payload/wlan.pmf.ko"
cp "$stock_module" "$stage/payload/wlan.stock.ko"

chmod 0755 "$stage/customize.sh" \
    "$stage/post-fs-data.sh" \
    "$stage/service.sh" \
    "$stage/uninstall.sh"
chmod 0644 "$stage/module.prop" \
    "$stage/compatibility.conf" \
    "$stage/payload/wlan.pmf.ko" \
    "$stage/payload/wlan.stock.ko"

# Fixed mtimes and sorted input make the archive reproducible with Info-ZIP.
find "$stage" -exec touch -t 202608310000 {} +
rm -f "$output_dir/$zip_name"
(
    cd "$stage"
    LC_ALL=C find . -type f -print | LC_ALL=C sort |
        zip -q -X "$output_dir/$zip_name" -@
)
unzip -tq "$output_dir/$zip_name" >/dev/null
printf '%s\n' "$output_dir/$zip_name"

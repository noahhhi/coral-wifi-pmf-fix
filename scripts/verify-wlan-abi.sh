#!/bin/sh

set -eu
export LC_ALL=C

[ "$#" -eq 2 ] || {
    printf 'usage: %s STOCK_KO PATCHED_KO\n' "$0" >&2
    exit 2
}

fail() {
    printf 'WLAN ABI check failed: %s\n' "$*" >&2
    exit 1
}

work=$(mktemp -d "${TMPDIR:-/tmp}/coral-pmf-abi.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM

inspect_module() {
    case "$1" in
        /*) module=$1 ;;
        *) module=./$1 ;;
    esac
    [ -f "$module" ] || fail "missing $module"
    info="$work/$2.info"
    llvm-readelf -h -n -p .modinfo "$module" > "$info" ||
        fail "cannot read $module"
    if ! grep -Eq '^ +Class: +ELF64$' "$info" ||
       ! grep -Eq '^ +Data: +.*little endian$' "$info" ||
       ! grep -Eq '^ +Type: +REL ' "$info" ||
       ! grep -Eq '^ +Machine: +AArch64$' "$info"; then
        fail "$module is not an AArch64 relocatable object"
    fi
    [ "$(sed -n 's/^\[[^]]*\] *name=//p' "$info")" = wlan ] ||
        fail "$module is not a wlan module"
    [ "$(grep -c '^\[[^]]*\] *vermagic=' "$info")" = 1 ] ||
        fail "$module must have exactly one vermagic"
    magic=$(sed -n 's/^\[[^]]*\] *vermagic=//p' "$info")
    case "$magic" in
        *" modversions "*) ;;
        *) fail "$module lacks vermagic with modversions" ;;
    esac
    build_id=$(sed -n 's/^ *Build ID: *//p' "$info")
    case "$build_id" in
        ''|*[!0-9a-f]*) fail "$module lacks a unique GNU Build ID" ;;
    esac

    # Without an explicit output, llvm-objcopy can rewrite its input.
    versions="$work/$2.versions"
    llvm-objcopy --dump-section "__versions=$versions" "$module" "$work/copy.ko" ||
        fail "cannot extract __versions from $module"
    [ -s "$versions" ] || fail "$module has no imported symbol versions"
    bytes=$(wc -c < "$versions")
    [ "$((bytes % 64))" -eq 0 ] || fail "$module has a partial __versions entry"
}

inspect_module "$1" stock
stock_magic=$magic
stock_id=$build_id
inspect_module "$2" patched
[ "$magic" = "$stock_magic" ] || fail "vermagic differs ($stock_magic vs $magic)"
[ "$build_id" != "$stock_id" ] || fail "stock and patched GNU Build IDs are identical"
cmp -s "$work/stock.versions" "$work/patched.versions" ||
    fail 'imported symbol CRC tables differ'

if command -v sha256sum >/dev/null 2>&1; then
    digest=$(sha256sum < "$versions")
else
    digest=$(shasum -a 256 < "$versions")
fi
printf 'stock_build_id=%s\npatched_build_id=%s\nvermagic=%s\n' "$stock_id" "$build_id" "$magic"
printf 'PASS __versions entries=%s sha256=%s\n' "$((bytes / 64))" "${digest%% *}"

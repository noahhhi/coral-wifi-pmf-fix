#!/bin/sh

set -eu

[ "$#" -eq 3 ] || {
    printf 'usage: %s PATCHED_WLAN_KO EXPECTED_BUILD_ID EXPECTED_VERMAGIC\n' "$0" >&2
    exit 2
}

patched_input=$1
expected_build_id=$2
expected_vermagic=$3
[ -f "$patched_input" ] || exit 2

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
test_root=$(mktemp -d "${TMPDIR:-/tmp}/coral-pmf-test.XXXXXX")
trap 'rm -rf "$test_root"' EXIT HUP INT TERM

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

patched_sha=$(sha256_file "$patched_input")
kernel_release=${expected_vermagic%% *}

make_profile() {
    profile_id=$1
    vendor_sha=$2
    profile_dir="$test_root/$profile_id"
    mkdir -p "$profile_dir"
    cp "$patched_input" "$profile_dir/wlan.pmf.ko"
    {
        printf 'PROFILE_ID=%s\n' "$profile_id"
        printf 'EXPECTED_KERNEL_RELEASE=%s\n' "$kernel_release"
        printf 'VENDOR_WLAN_PATH=/vendor/lib/modules/wlan.ko\n'
        printf 'REFERENCE_VENDOR_WLAN_SHA256=%s\n' "$vendor_sha"
        printf 'EXPECTED_PATCHED_PAYLOAD_SHA256=%s\n' "$patched_sha"
        printf 'EXPECTED_PATCHED_BUILD_ID=%s\n' "$expected_build_id"
        printf 'EXPECTED_VERMAGIC=%s\n' "$expected_vermagic"
    } > "$profile_dir/compatibility.conf"
}

vendor_a=1111111111111111111111111111111111111111111111111111111111111111
vendor_b=2222222222222222222222222222222222222222222222222222222222222222
make_profile profile-a "$vendor_a"
make_profile profile-b "$vendor_b"
mkdir -p "$test_root/out"

archive=$(
    "$script_dir/package-module.sh" "$test_root/out" \
        "$test_root/profile-a"
)
"$script_dir/verify-release.sh" "$archive"
archive_sha=$(sha256_file "$archive")

mkdir -p "$test_root/out-repeat"
repeat_archive=$(
    "$script_dir/package-module.sh" "$test_root/out-repeat" \
        "$test_root/profile-a"
)
[ "$(sha256_file "$repeat_archive")" = "$archive_sha" ]

profile_files=$(unzip -Z1 "$archive" | grep '^profiles/' | LC_ALL=C sort)
expected_profile_files='profiles/profile-a/compatibility.conf
profiles/profile-a/wlan.pmf.ko'
[ "$profile_files" = "$expected_profile_files" ]

if "$script_dir/package-module.sh" "$test_root/out" \
    "$test_root/profile-a" "$test_root/profile-b" >/dev/null 2>&1; then
    printf 'duplicate runtime activation key unexpectedly accepted\n' >&2
    exit 1
fi

if "$script_dir/package-module.sh" "$test_root/out" \
    "$test_root/profile-a" "$test_root/profile-a" >/dev/null 2>&1; then
    printf 'duplicate profile packaging unexpectedly succeeded\n' >&2
    exit 1
fi

printf 'EXPECTED_DEVICE=forbidden-name-gate\n' \
    >> "$test_root/profile-a/compatibility.conf"
if "$script_dir/package-module.sh" "$test_root/out" \
    "$test_root/profile-a" >/dev/null 2>&1; then
    printf 'device-name gate unexpectedly accepted\n' >&2
    exit 1
fi

printf 'tampered payload\n' >> "$test_root/profile-b/wlan.pmf.ko"
if "$script_dir/package-module.sh" "$test_root/out" \
    "$test_root/profile-b" >/dev/null 2>&1; then
    printf 'tampered payload packaging unexpectedly succeeded\n' >&2
    exit 1
fi

make_profile profile-stock "$vendor_a"
printf 'forbidden bundled stock\n' > "$test_root/profile-stock/wlan.stock.ko"
if "$script_dir/package-module.sh" "$test_root/out" \
    "$test_root/profile-stock" >/dev/null 2>&1; then
    printf 'bundled stock payload unexpectedly accepted\n' >&2
    exit 1
fi

tampered_archive="$test_root/archive-with-stock.zip"
cp "$archive" "$tampered_archive"
mkdir -p "$test_root/injected/profiles/profile-a"
printf 'forbidden bundled stock\n' \
    > "$test_root/injected/profiles/profile-a/wlan.stock.ko"
(
    cd "$test_root/injected"
    zip -q "$tampered_archive" profiles/profile-a/wlan.stock.ko
)
if "$script_dir/verify-release.sh" "$tampered_archive" >/dev/null 2>&1; then
    printf 'release verifier unexpectedly accepted bundled stock\n' >&2
    exit 1
fi

path_archive="$test_root/archive-with-traversal.zip"
cp "$archive" "$path_archive"
printf 'path traversal payload\n' > "$test_root/escape"
mkdir -p "$test_root/path-base"
(
    cd "$test_root/path-base"
    zip -q "$path_archive" ../escape
)
if "$script_dir/verify-release.sh" "$path_archive" >/dev/null 2>&1; then
    printf 'release verifier unexpectedly accepted path traversal\n' >&2
    exit 1
fi

duplicate_archive="$test_root/archive-with-duplicate.zip"
cp "$archive" "$duplicate_archive"
command -v python3 >/dev/null 2>&1 || {
    printf 'python3 is required to construct the duplicate-member test fixture\n' >&2
    exit 2
}
python3 - "$duplicate_archive" <<'PY' 2>/dev/null
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1], "a") as archive:
    archive.writestr("customize.sh", b"duplicate payload\n")
PY
if "$script_dir/verify-release.sh" "$duplicate_archive" >/dev/null 2>&1; then
    printf 'release verifier unexpectedly accepted duplicate member\n' >&2
    exit 1
fi

printf 'PASS profile packaging, reproducibility, activation-key uniqueness, stock exclusion, path safety, duplicate rejection, and negative tests\n'

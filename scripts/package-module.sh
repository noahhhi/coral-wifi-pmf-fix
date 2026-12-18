#!/bin/sh

set -eu

usage() {
    printf 'usage: %s OUTPUT_DIR PROFILE_DIR [PROFILE_DIR ...]\n' "$0" >&2
    printf 'each PROFILE_DIR must contain compatibility.conf and wlan.pmf.ko only\n' >&2
    exit 2
}

[ "$#" -ge 2 ] || usage

output_dir=$1
shift
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
repo_dir=$(CDPATH='' cd -- "$script_dir/.." && pwd)
template_dir="$repo_dir/module/template"
version=$(sed -n 's/^version=//p' "$template_dir/module.prop")
case "$version" in
    ''|*[!A-Za-z0-9._-]*) printf 'invalid module version\n' >&2; exit 1 ;;
esac
zip_name="coral-wifi-pmf-fix-v$version.zip"

mkdir -p "$output_dir"
output_dir=$(CDPATH='' cd -- "$output_dir" && pwd)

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
    [ "$value_count" = "1" ] || {
        printf '%s must contain exactly one %s entry\n' \
            "$value_file" "$value_key" >&2
        exit 1
    }
    sed -n "s/^${value_key}=//p" "$value_file"
}

is_sha256() {
    printf '%s\n' "$1" | grep -Eq '^[0-9a-f]{64}$'
}

is_build_id() {
    printf '%s\n' "$1" | grep -Eq '^[0-9a-f]{16,128}$'
}

validate_profile() {
    source_dir=$1
    conf="$source_dir/compatibility.conf"
    patched="$source_dir/wlan.pmf.ko"
    [ -f "$conf" ] && [ -f "$patched" ] || usage
    [ ! -e "$source_dir/wlan.stock.ko" ] || {
        printf 'stock wlan.ko must not be supplied or distributed: %s\n' \
            "$source_dir/wlan.stock.ko" >&2
        exit 1
    }

    unknown_keys=$(sed -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' "$conf" |
        cut -d= -f1 |
        grep -Ev '^(PROFILE_ID|EXPECTED_KERNEL_RELEASE|VENDOR_WLAN_PATH|REFERENCE_VENDOR_WLAN_SHA256|EXPECTED_PATCHED_PAYLOAD_SHA256|EXPECTED_PATCHED_BUILD_ID|EXPECTED_VERMAGIC)$' || true)
    [ -z "$unknown_keys" ] || {
        printf 'unknown profile keys in %s:\n%s\n' "$conf" "$unknown_keys" >&2
        exit 1
    }

    profile_id=$(profile_value "$conf" PROFILE_ID)
    expected_kernel=$(profile_value "$conf" EXPECTED_KERNEL_RELEASE)
    vendor_path=$(profile_value "$conf" VENDOR_WLAN_PATH)
    reference_vendor=$(profile_value "$conf" REFERENCE_VENDOR_WLAN_SHA256)
    expected_patched=$(profile_value "$conf" EXPECTED_PATCHED_PAYLOAD_SHA256)
    expected_build_id=$(profile_value "$conf" EXPECTED_PATCHED_BUILD_ID)
    expected_vermagic=$(profile_value "$conf" EXPECTED_VERMAGIC)

    case "$profile_id" in
        ''|.*|*[!A-Za-z0-9._-]*)
            printf 'invalid PROFILE_ID in %s\n' "$conf" >&2
            exit 1
            ;;
    esac
    [ -n "$expected_kernel" ] && [ -n "$expected_vermagic" ] || {
        printf 'kernel release and vermagic must be non-empty in %s\n' "$conf" >&2
        exit 1
    }
    case "$expected_vermagic" in
        "$expected_kernel "*) ;;
        *)
            printf 'vermagic does not begin with kernel release in %s\n' "$conf" >&2
            exit 1
            ;;
    esac
    case "$vendor_path" in
        /vendor/*|/vendor_dlkm/*|/odm/*|/odm_dlkm/*|/system_dlkm/*) ;;
        *)
            printf 'unsupported VENDOR_WLAN_PATH in %s\n' "$conf" >&2
            exit 1
            ;;
    esac
    case "$vendor_path" in
        *..*|*[[:space:]]*)
            printf 'unsafe VENDOR_WLAN_PATH in %s\n' "$conf" >&2
            exit 1
            ;;
    esac
    is_sha256 "$reference_vendor" || {
        printf 'invalid reference vendor SHA-256 in %s\n' "$conf" >&2
        exit 1
    }
    is_sha256 "$expected_patched" || {
        printf 'invalid patched SHA-256 in %s\n' "$conf" >&2
        exit 1
    }
    is_build_id "$expected_build_id" || {
        printf 'invalid patched GNU build ID in %s\n' "$conf" >&2
        exit 1
    }
    [ "$(sha256_file "$patched")" = "$expected_patched" ] || {
        printf 'patched payload SHA-256 mismatch for %s\n' "$profile_id" >&2
        exit 1
    }
    [ "$(module_build_id "$patched")" = "$expected_build_id" ] || {
        printf 'patched payload GNU build ID mismatch for %s\n' "$profile_id" >&2
        exit 1
    }
    [ "$(module_vermagic "$patched")" = "$expected_vermagic" ] || {
        printf 'patched payload vermagic mismatch for %s\n' "$profile_id" >&2
        exit 1
    }
}

stage_root=$(mktemp -d "${TMPDIR:-/tmp}/coral-pmf-package.XXXXXX")
trap 'rm -rf "$stage_root"' EXIT HUP INT TERM
stage="$stage_root/module"
profile_keys_file="$stage_root/profile-keys"
mkdir -p "$stage"
: > "$profile_keys_file"
cp -R "$template_dir/." "$stage/"
rm -f "$stage/profiles/README.md"

for profile_dir in "$@"; do
    validate_profile "$profile_dir"
    conf="$profile_dir/compatibility.conf"
    profile_id=$(profile_value "$conf" PROFILE_ID)
    activation_key="$expected_kernel|$expected_vermagic|$vendor_path"
    if grep -Fqx "$activation_key" "$profile_keys_file"; then
        printf 'duplicate runtime activation key for profile: %s\n' \
            "$profile_id" >&2
        exit 1
    fi
    printf '%s\n' "$activation_key" >> "$profile_keys_file"
    destination="$stage/profiles/$profile_id"
    [ ! -e "$destination" ] || {
        printf 'duplicate PROFILE_ID: %s\n' "$profile_id" >&2
        exit 1
    }
    mkdir -p "$destination"
    cp "$conf" "$destination/compatibility.conf"
    cp "$profile_dir/wlan.pmf.ko" "$destination/wlan.pmf.ko"
done

chmod 0755 "$stage/customize.sh" \
    "$stage/post-fs-data.sh" \
    "$stage/service.sh" \
    "$stage/uninstall.sh"
find "$stage/profiles" -type f -exec chmod 0644 {} +
chmod 0644 "$stage/module.prop"

# Fixed mtimes and sorted input make the archive reproducible with Info-ZIP.
find "$stage" -exec touch -t 202608310000 {} +
rm -f "$output_dir/$zip_name"
(
    cd "$stage"
    LC_ALL=C find . -type f -print | LC_ALL=C sort |
        zip -q -X "$output_dir/$zip_name" -@
)
"$script_dir/verify-release.sh" "$output_dir/$zip_name" >/dev/null
printf '%s\n' "$output_dir/$zip_name"

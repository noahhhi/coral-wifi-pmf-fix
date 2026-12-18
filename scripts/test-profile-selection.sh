#!/bin/sh
# Exercise the real Android scripts against disposable files and a fake kernel.
set -eu
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
template="$script_dir/../module/template"
root=$(mktemp -d /tmp/coral-pmf-selection.XXXXXX)
trap 'rm -rf "$root"' EXIT HUP INT TERM
module="$root/modules_update/pmf"
vendor="$root/vendor/wlan.ko"
state="$root/state"
mkdir -p "$module" "$root/vendor" "$root/bin" "$root/wlan"
printf '0\n' > "$root/wlan/refcnt"

# No Android system path or module loader is used on the test host.
for script in customize.sh post-fs-data.sh; do
    sed -e "s|/data/adb/modules_update/|$root/modules_update/|g" \
        -e "s|^STATE_DIR=.*|STATE_DIR=$state|" \
        -e "s|/vendor/|$root/vendor/|g" \
        -e "s|/sys/module/wlan|$root/wlan|g" \
        -e "s|/system/bin/|$root/bin/|g" \
        "$template/$script" > "$module/$script"
done
cat > "$root/bin/modinfo" <<'MOCK'
#!/bin/sh
cat "$1"
MOCK
printf '#!/bin/sh\necho kernel-current\n' > "$root/bin/uname"
printf '#!/bin/sh\nexit 0\n' > "$root/bin/getprop"
cp "$root/bin/getprop" "$root/bin/sync"
printf '#!/bin/sh\ntouch "%s/loader-called"\nexit 1\n' "$root" > "$root/bin/rmmod"
cp "$root/bin/rmmod" "$root/bin/insmod"
chmod +x "$root/bin/"*
export PATH="$root/bin:$PATH"
export MODPATH="$module" BOOTMODE=true

fixture() {
    dir="$module/profiles/$1"
    mkdir -p "$dir"
    magic="kernel-$1 SMP preempt mod_unload modversions aarch64"
    printf 'vermagic: %s\npatched\n' "$magic" > "$dir/wlan.pmf.ko"
    sha=$(sha256sum < "$dir/wlan.pmf.ko" | cut -d' ' -f1)
    cat > "$dir/compatibility.conf" <<CONF
PROFILE_ID=$1
EXPECTED_KERNEL_RELEASE=kernel-$1
VENDOR_WLAN_PATH=$vendor
REFERENCE_VENDOR_WLAN_SHA256=$sha
EXPECTED_PATCHED_PAYLOAD_SHA256=$sha
EXPECTED_PATCHED_BUILD_ID=1234567890abcdef
EXPECTED_VERMAGIC=$magic
CONF
}
fixture previous
fixture current
printf 'vermagic: %s\nstock\n' "$magic" > "$vendor"

install_fixture() {
    sh -c '
        ui_print() { echo "$*"; }
        abort() { echo "$*"; exit 1; }
        set_perm() { :; }
        set_perm_recursive() { :; }
        . "$MODPATH/customize.sh"
    ' > "$root/install.log"
}

install_fixture
grep -q 'Selected profile: current' "$root/install.log"
cmp "$vendor" "$module/profiles/current/wlan.stock.ko"
[ ! -e "$module/profiles/previous/wlan.stock.ko" ]
WIFI_PMF_DRY_RUN=1 sh "$module/post-fs-data.sh"
grep -q 'dry_run result=all_gates_passed profile=current' "$state/last-boot.log"
[ ! -e "$module/disable" ]

# A pending boot, an unwritable guard, and a changed vendor must each stop
# before the loader, even without the dry-run flag.
touch "$state/pending"
sh "$module/post-fs-data.sh"
[ -f "$module/disable" ] && [ -f "$state/rollback-triggered" ] || exit 1
rm "$module/disable"
mkdir "$state/pending"
sh "$module/post-fs-data.sh" 2>/dev/null
grep -q 'pending_guard_write_failed' "$state/last-boot.log"
rmdir "$state/pending"
rm "$module/disable"
printf 'changed\n' >> "$vendor"
sh "$module/post-fs-data.sh"
grep -q 'mismatch captured_stock_matches_vendor' "$state/last-boot.log"
[ -f "$module/disable" ]
[ ! -e "$root/loader-called" ]

printf '#!/bin/sh\necho kernel-unknown\n' > "$root/bin/uname"
if install_fixture; then
    printf 'unexpected installation on an unknown kernel\n' >&2
    exit 1
fi
grep -q 'kernel-unknown.*found 0' "$root/install.log"
printf 'PASS profile selection, stock capture, boot guards and incompatible kernel rejection\n'

# Android 17 on Pixel 4 XL

The v1.2.0-rc2 ZIP carries two LineageOS 24.0 builds and the earlier
LineageOS 23.2 profile. Magisk selects one kernel release at installation and
saves a verified copy of the phone's current vendor driver for that profile.
Reinstall after a kernel or vendor WLAN change. If the new release is absent,
the module leaves the stock driver loaded.

## Source and build checks

| Kernel suffix | LineageOS kernel source | Stock GNU Build ID |
|---|---|---|
| `g93beaa9a9117` | [93beaa9a9117](https://github.com/LineageOS/android_kernel_google_msm-4.14/commit/93beaa9a9117be69d5ee8a430af0ceaa867de9dc) | `07c0bd43b5f084f66ae448c3bc6124b821433794` |
| `g28f9290ae067` | [28f9290ae067](https://github.com/LineageOS/android_kernel_google_msm-4.14/commit/28f9290ae067d3e7857126eb6312720dbe9c7c80) | `671ce00979293af9f5cf8c3172f0ae8465219f10` |

Both revisions have the same qcacld tree. The [existing patch](../patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff)
applies unchanged to both. Its stable Git patch ID is
`f8771d3956576297d8dea872e27b16d96fde8272`. The two Android 17 builds
use `floral_defconfig`, Android Clang `r596125` (22.0.2), arm64 and full
Clang LTO. The generated config for the December build matches the phone's
decompressed `/proc/config.gz` byte for byte. Its SHA-256 is
`255ed782f0bc940b9af27ff5edc2c68596e91250f904abc0768891a07b5f271e`.

For each Android 17 build the stock and patched `__versions` sections match
byte for byte. Each contains 398 imported symbol records, SHA-256
`4822b0b1605f4ec8e16cf2a2924819e472d675a26d285f3402b6397d7369d48b`.
The two kernel releases have **different vermagic** and must use their own
objects. The [profile files](../module/profiles) record the driver hashes,
patched GNU Build IDs and exact vermagic.

The December build's `modpost` warned that it could not generate versions
for 482 WLAN exports. The stock and patched objects have identical weak
`__crc_*` symbols, `__ksymtab_strings`, `__kcrctab` and `.rela__kcrctab`.
Those exports are separate from the 398 imports checked above.

## Device validation on 2026-12-19

Pixel 4 XL running `24.0-20261205-UNOFFICIAL-coral` (Android 17, API 37)
booted with the December profile after an in-place Magisk upgrade from a
disabled rc1. The old profile had disabled itself after the kernel changed.
Magisk captured the current vendor object and the copy still matched it
after reboot. The loaded GNU Build ID read from sysfs matched the patched
driver. The service recorded the following events, with times in seconds
since boot.

```text
stock_unloaded uptime=6.80 profile=4.14.357-openela-g93beaa9a9117-937a07d2
patched_loaded uptime=7.23 profile=4.14.357-openela-g93beaa9a9117-937a07d2 build_id=937a07d21b0576dd584edebd6d266596f2def736
boot_success pending_cleared uptime=26.80 build_id=937a07d21b0576dd584edebd6d266596f2def736
```

Android reported a validated Wi-Fi network, `wlan0` was up and
`wpa_supplicant` was running. The checks after the transfers found no
pending, rollback or disable marker.

One LAN host ran iperf3 with four TCP streams for six seconds per direction.
Receiver throughput on the phone's 5240 MHz, 80 MHz connection was as follows.

| Driver | Down to phone (Mbit/s) | Up from phone (Mbit/s) |
|---|---|---|
| Stock before restart | 561.67 | 453.51 |
| rc2 after restart | 630.66 / 622.34 / 620.56 | 670.41 / 689.60 / 673.44 |

Each fresh associated scan showed PSK and RSN capabilities `0x000c`
(`MFPC=0`, `MFPR=0`). These samples check legacy connectivity only.
The reboot and single stock sample limit comparisons. The Android 17 run
did not exercise optional or required PMF. The older Android 17 profile
received host checks only during this update.

## Rebuilding the December profile

Use a fresh checkout of the specified commit, the corresponding LineageOS 24.0
prebuilts, and a private copy of the matching vendor driver and kernel config.
Run these Bash commands from this repository with absolute paths in
`KERNEL`, `OUT`, `ANDROID_ROOT`, `STOCK_KO` and `DEVICE_CONFIG`. Use an
empty output directory. Keep stock files outside the repository.

```bash
set -euo pipefail
rev=93beaa9a9117be69d5ee8a430af0ceaa867de9dc
test "$(git -C "$KERNEL" rev-parse HEAD)" = "$rev"
test -z "$(git -C "$KERNEL" status --porcelain)"
git -C "$KERNEL" apply --index "$PWD/patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff"
git -C "$KERNEL" diff --cached --check
# Keep the base SCM suffix for this known patched checkout.
printf '%s\n' "-g${rev:0:12}" > "$KERNEL/.scmversion"
pre="$ANDROID_ROOT/prebuilts"
cc="$pre/clang/host/linux-x86/clang-r596125/bin"
bt="$pre/build-tools/linux-x86/bin"
kt="$pre/kernel-build-tools/linux-x86/bin"
export PATH="$cc:$PATH:$pre/tools-lineage/linux-x86/bin:$bt"
export BISON_PKGDATADIR="$pre/build-tools/common/bison"
args=(-C "$KERNEL" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1
      HOSTAR="$cc/llvm-ar" HOSTCC="$cc/clang" HOSTLD="$cc/ld.lld"
      HOSTCXX="$cc/clang++" LD="$cc/ld.lld" AR="$cc/llvm-ar"
      LZ4="$kt/lz4" LEX="$bt/flex" YACC="$bt/bison" M4="$bt/m4"
      PAHOLE="$kt/pahole" LIBCLANG_PATH="$cc/../lib")
"$bt/make" "${args[@]}" floral_defconfig
cmp "$OUT/.config" "$DEVICE_CONFIG"
"$bt/make" "${args[@]}" -j"${JOBS:-8}" Image.lz4 modules
llvm-strip --strip-debug -o "$OUT/wlan.pmf.ko" "$OUT/drivers/staging/qcacld-3.0/wlan.ko"
scripts/verify-wlan-abi.sh "$STOCK_KO" "$OUT/wlan.pmf.ko"
```

Only package a driver whose hash, vermagic and GNU Build ID match its
reviewed profile. A local rebuild can have a different Build ID. Check its
source and ABI before generating new metadata. To package all three profiles,
place each matching `wlan.pmf.ko` beside its `compatibility.conf`, then run
`scripts/package-module.sh dist module/profiles/*`. Run
`scripts/test-profile-selection.sh` to exercise the installer and startup
guards with simulated modules on a Linux host.

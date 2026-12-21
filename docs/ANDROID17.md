# Android 17 on Pixel 4 XL

The [mainline kernel test](LINEAGE24_KERNEL_TEST.md) covers a later boot
of the patched `ac0306ac85b1` kernel. This page documents the rc2 Magisk
profiles and their separate validation on the installed system.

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
The reboot and single stock sample limit comparisons. See the
[physical hotspot tests](#physical-windows-hotspot-tests) for the later
PMF-capable networks. The older Android 17 profile received host checks only.

## Follow-up desktop tests

The [sanitized results](evidence/android17-rc2-lab.txt) separate the Pixel
data path from two simulations. During this first run Windows reported error
5023 on its physical Wi-Fi adapter. The Pixel used the existing dual-band
network. Both associated beacons advertised PSK with `MFPC=0` and `MFPR=0`.

**Pixel 4 XL and a wired desktop.** A separate iperf3 run used four TCP
streams for ten seconds per direction. The following values are receiver
throughput in Mbit/s.

| Frequency | Down to Pixel | Up from Pixel |
|---|---|---|
| 5240 MHz | 561.96 / 581.66 / 609.46 | 561.91 / 540.31 / 569.55 |
| 2412 MHz | 98.25 / 129.11 / 130.45 | 68.23 / 61.89 / 66.39 |

All three timed Wi-Fi off/on cycles rejoined the saved network on 2412 MHz.
The first observations of association plus IPv4 took 2.3, 23.5 and 2.3 seconds.
Android validated all three connections. The phone reported zero TCP
retransmissions in the six upload runs. No download retransmit count was
available. The observed reconnect delay remains unexplained. No WLAN fatal
error, firmware restart or symbol mismatch was found in the checked logs.
The phone retained the same saved networks and reconnected on 2412 MHz.
Attempts to return to the original 5240 MHz BSSID did not stick.

**Desktop virtual radios.** Linux `mac80211_hwsim` ran hostapd and
wpa_supplicant in separate network namespaces. The same nine scenarios ran
on 2412 and 5745 MHz. All 18 yielded the expected result. Each successful
link passed five pings in each direction. For the four incompatible cases,
the client saw the test beacon but did not associate during the observation
window. The virtual links used the Linux wireless stack independently of
Pixel hardware and firmware.

| AP policy | Client | Observed on each band |
|---|---|---|
| WPA2, PMF disabled | PSK, optional | Connected without PMF |
| WPA2, PMF optional | PSK, optional | PMF and BIP active |
| WPA2, PMF optional | PSK, disabled | Connected without PMF |
| WPA2/WPA3 transition | PSK, optional | PMF and BIP active |
| WPA2/WPA3 transition | SAE, required | PMF and BIP active |
| WPA2, PMF required | PSK, optional | PMF and BIP active |
| WPA3, PMF required | SAE, required | PMF and BIP active |
| WPA2, PMF required | PSK, disabled | No association |
| WPA2, PMF disabled | PSK, required | No association |

**Driver source comparison.** A host harness compiled the PMF matching,
RSN construction and peer encryption functions from the stock and patched
qcacld trees with simulated session, cipher and PMKID inputs. Of 108 paired
cases, 24 changed as intended for an optional station and a capable AP, 60
kept the same accepted result and 24 remained incompatible. ASan and UBSan
reported no errors in these cases. These checks cover driver decisions with
synthetic PSK inputs. They do not measure radio throughput.

## Physical Windows hotspot tests

On December 19–20, 2026, the Pixel 4 XL running rc2 on `g93beaa9a9117`
connected to a Windows 11 hotspot after the desktop had restarted. The host
used its Qualcomm FastConnect 7800 and a wired upstream. The
[per-round results](evidence/android17-rc2-hotspot.csv) record the security
type reported by Android, RSN capability bits from fresh scans of the
associated BSSID and receiver throughput from four TCP streams.

The 5 GHz WPA2/WPA3 transition AP advertised PSK and SAE with `MFPC=1`,
`MFPR=0`. With Android reporting PSK, the three downloads reached
342.31 / 382.05 / 407.99 Mbit/s. The earlier sustained 25 Mbit/s symptom
did not appear in these samples. They establish connectivity and throughput
on the patched driver. A [later comparison](PMF_THROUGHPUT.md) tested both
drivers. The beacon alone cannot establish which individual management
frames were protected.

Each cell below gives the median down to the Pixel / up from the Pixel
in Mbit/s for three runs. The 5 GHz AP used 5745 MHz and 80 MHz channels.
The 2.4 GHz AP used 2462 MHz and 20 MHz channels. The duration column
applies to each direction. Different durations, signal levels and rate
adaptation limit comparisons across rows.

| Hotspot | Phone | AP PMF | Seconds | 5 GHz | 2.4 GHz |
|---|---|---|---:|---:|---:|
| WPA2/WPA3 | PSK | Optional | 10 | 382.05 / 443.38 | 85.61 / 61.35 |
| WPA3 | SAE | Required | 10 | 366.99 / 390.08 | 59.46 / 66.28 |
| WPA2 | PSK | Disabled | 6 | 229.40 / 250.18 | 101.77 / 66.27 |
| WPA2/WPA3 | SAE | Optional | 6 | 398.40 / 498.83 | 97.83 / 67.01 |

The AP advertised RSN capabilities `0x0080` in transition mode, `0x00c0`
in WPA3-only mode and `0x0000` in WPA2-only mode. The Pixel reported zero
TCP retransmissions across all 25 uploads including the follow-up. The
Windows client did not supply retransmit counts for downloads.

### Connection setup and checks

Windows did not issue a DHCP lease on the first attempt. Each temporary
Wi-Fi profile used a static IPv4 address. The first three 5 GHz transition
rounds used local traffic before upstream forwarding was available.
For internet checks, the desktop temporarily enabled forwarding on the
hotspot interface and used a NAT rule scoped to the single test IP.
The extra `M5-post` row records a separate transfer after reconnecting and
validating the network. LAN measurements do not establish WAN throughput.

We toggled Wi-Fi three times for each of the first two 5 GHz rows. Android
automatically chose the transition hotspot twice and the WPA3-only hotspot
zero times. In the other four cycles Android chose the original saved
network first. Explicitly selecting the test hotspot then succeeded in all
four. All six final associations matched the intended BSSID, security type
and RSN flags.

The [validation log](evidence/android17-rc2-hotspot-checks.txt) separates
Android's network validation from independent HTTPS checks. Some requests
failed to return HTTP 204, including on the original network. The gateway
also did not answer ICMP echo during initial checks even when the TCP
transfers worked. Internet reliability remains inconclusive.

After cleanup, the original saved network list and 5240 MHz BSSID matched
the pre-test state. The patched driver remained active. No WLAN fatal or
restart event was found in the checked kernel log.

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

# Pixel 4 XL optional-PMF Wi-Fi fix

[Interactive report](https://noahhhi.github.io/coral-wifi-pmf-fix/) · [Measurements and methods](docs/PMF_THROUGHPUT.md) · [Related devices and upstream changes](docs/PMF_RELATED_CASES.md)

On one 5 GHz transition hotspot, median download throughput on the Pixel
was **14.4 Mbit/s stock and 606.1 Mbit/s patched** in the first comparison.
The median RX MPDU/A-MPDU counter ratio changed from **1.00 to 20.73**.
The second comparison reproduced the effect in reverse driver order.

This repository documents and packages a minimal qcacld 3.0 fix for a severe
Wi-Fi throughput regression on Google Pixel 4 XL (`coral`). The v1.2.0-rc2
Magisk ZIP includes three kernel builds.

| LineageOS | Exact `uname -r` | Validation |
|---|---|---|
| 24.0 (Android 17) | `4.14.357-openela-g93beaa9a9117` | rc2 boot and physical Wi-Fi tests on coral |
| 24.0 (Android 17) | `4.14.357-openela-g28f9290ae067` | Host build and ABI checks only for rc2 |
| 23.2 | `4.14.357-openela-g9a2ea17c379a` | Previously device-tested v1.1 payload |

See the [Android 17 build and validation notes](docs/ANDROID17.md).
After a kernel or vendor driver update, reinstall a matching ZIP in Magisk
to capture the new stock driver. Enabling an old installation cannot refresh
its fallback.

On the affected device, an optional-PMF transition BSS repeatedly produced
about 25 Mbit/s. Disabling PMF on the same phone, BSSID, and LAN endpoint
restored more than 200 Mbit/s. The fix makes three existing driver decisions
use one negotiated condition: PMF is active when it is explicitly required, or
when both the station and AP advertise MFPC.

The fix preserves PMF Required and leaves roam-offload settings untouched.
The host reassociation path shares the join code. Roaming remains untested.

## LineageOS 23.2 results

| Scenario | Result (Mbit/s) |
|---|---:|
| Stock driver, optional PMF A1 | 27.03 |
| Stock driver, PMF disabled control | 216.51 |
| Stock driver, optional PMF A2 | 25.50 |
| Patched, optional PMF (`MFPC=1`, `MFPR=0`) | 240.35 / 210.36 / 259.91 |
| Patched, legacy WPA2 (`MFPC=0`, `MFPR=0`) | 192.45 / 302.86 / 290.06 |
| Patched, WPA3-SAE Required (`MFPC=1`, `MFPR=1`) | 341.361 / 401.801 / 418.404 |

The A-B-A control used one LAN endpoint. The later groups used different test
transports and are regression checks, not a cross-row radio benchmark. A
separate Fast.com run reached 710 Mbit/s after the fix; that screenshot is
illustrative and is not the causal proof.

The v1.1 candidate also passed a wired-upstream Windows WPA3-only SoftAP test.
The Magisk profile reached 484.5 / 488.0 / 487.1 Mbit/s from coral to Windows
with zero TCP retransmits. The exact `d5e735b3` LineageOS DSU reached
476.0 / 499.1 / 460.6 Mbit/s locally and passed the official three-round,
eight-stream IPv4 WAN floor at 220.994 / 293.040 / 269.815 Mbit/s. Every fresh
beacon gate reported MFPC=1/MFPR=1; see the
[sanitized Windows runtime summary](docs/evidence/windows-softap-v1.1-runtime-summary.txt).

| User-provided pre-fix Fast.com | User-provided post-fix Fast.com |
|---|---|
| ![Fast.com before fix: 27 Mbps](docs/evidence/fast-before-27mbps.png) | ![Fast.com after fix: 710 Mbps](docs/evidence/fast-after-710mbps.png) |

These are separate Fast.com sessions, not a same-endpoint controlled benchmark.
The public copies are top-cropped to omit connection details and have all
identifying/textual metadata removed; the displayed result pixels are
unchanged.

Start with the [public evidence index](docs/evidence/README.md), which links
every numeric result to its sanitized transcript or archived summary and also
connects the Fast.com screenshots, physical beacon, XDA reports, patch and
Release. See also the [maintainer report](docs/MAINTAINER_REPORT.md) and
[test matrix](docs/TEST_MATRIX.md).

## Repository contents

- `patches/`: the three-hunk qcacld diff for both kernel branches and a
  historical 23.2 review message.
- `module/template/`: fail-closed Magisk module source.
- `scripts/`: deterministic packaging and release verification.
- `docs/`: installation, rollback, evidence, XDA field reports, and Gerrit
  submission notes.

## Magisk preview module

The Magisk module retains the original ID `coral_wifi_pmf_driver_fix`
for in-place upgrades, including from v1.2.0-rc1.

There is no device-codename, ROM-name/version or Android Build-ID gate. A
profile first becomes eligible when its exact `uname -r` matches, allowing the
same kernel build to use the same payload without a marketing-device
whitelist. Before replacing the loaded driver, the module also requires the
vendor, locally captured stock and patched objects to share the profile's
vermagic; it verifies the patched payload SHA-256 and the GNU Build ID of the
module actually loaded. The reference vendor SHA-256 records the tested coral
baseline and produces a warning when it differs; it is not an activation gate.

Each profile ships only its patched `wlan.pmf.ko` and metadata. While Android is
booted, the installer copies the device's current vendor `wlan.ko` into
Magisk's private module directory and verifies the copy before committing that
local fallback. It does not publish or overwrite the stock object.

Failed profile checks stop the replacement before the stock driver is
unloaded. The module checks the live GNU Build ID after loading the patch.
On an identity mismatch it disables further attempts and tries to unload
the unexpected driver. If the patched load fails or the unexpected driver is
removed, it tries the captured stock copy and then the current vendor path.
An uncleared pending marker disables the module on the next boot.

Read [INSTALL.md](docs/INSTALL.md) and [ROLLBACK.md](docs/ROLLBACK.md) before
installing. The ZIP is tested with Magisk only; KernelSU and APatch are not
claimed.

## Upstream status

[Gerrit change 523169](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169)
was merged into `lineage-24.0` as [`aa1404d9ef7e`](https://github.com/LineageOS/android_kernel_google_msm-4.14/commit/aa1404d9ef7e276c27da819136126082379643c1).
The [mainline runtime report](docs/LINEAGE24_KERNEL_TEST.md) covers the
standalone build and a one-time boot of the patched kernel and matching
WLAN module on coral. The earlier rc2 tests used the December device
kernel. Both bases share the entire qcacld source tree.
The same three-hunk diff applies cleanly to both Android 17 kernels above and to
`LineageOS/android_kernel_google_msm-4.14` `lineage-23.2` at
`d5e735b330888123bac951d8305edc8f6828bb17`. Its target blobs are identical to
both the build-only `a8083f0f` review baseline and the device-matching
`9a2ea17c379a62b4044efee9de9a14143d9bbcfa` runtime baseline. The exact
`d5e735b3` tree now passes both a clean standalone kernel build and the
LineageOS `lineage_coral-userdebug` product `m kernel` build. A complete product
build and a four-partition `system`/`product`/`system_ext`/`vendor` DSU archive
also pass build, AVB-parse and archive-integrity checks with the same packaged
kernel/module identities. The resulting kernel/module pair was then booted on
coral as a single-boot DSU with root adbd. Its vendor module hash, vermagic and
loaded GNU Build ID matched; WPA3-SAE Required, local throughput, three
reconnects, 2.4 GHz cross-band coverage and the official IPv4 WAN regression
floor passed. Those DSU results belong to the historical 23.2 baseline.

The source change is only three qcacld conditions and is not inherently tied
to `coral`. Maintainers of other devices using a sufficiently similar qcacld
3.0 tree can review, adapt and compile the source patch for their own kernel.
The prebuilt Magisk payload remains a coral-tested binary for the named kernel
release and must not be described as a universal binary merely because the
source change is portable.

## License and binaries

Original upstream files retain their copyright and license notices. The small
repository-authored scripts retain the [ISC license](LICENSES/Project-ISC.txt). Independently owned original documentation prose is also offered under [MITNC-1.0](LICENSE), without withdrawing any existing ISC permissions. Release
`wlan.ko` objects retain the licenses of the corresponding kernel/qcacld source;
see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

# Pixel 4 XL optional-PMF Wi-Fi fix

This repository documents and packages a minimal qcacld 3.0 fix for a severe
Wi-Fi throughput regression on Google Pixel 4 XL (`coral`) running LineageOS
23.2.

On the affected device, an optional-PMF transition BSS repeatedly produced
about 25 Mbit/s. Disabling PMF on the same phone, BSSID, and LAN endpoint
restored more than 200 Mbit/s. The fix makes three existing driver decisions
use one negotiated condition: PMF is active when it is explicitly required, or
when both the station and AP advertise MFPC.

The change does **not** disable PMF, weaken PMF Required, contain an SSID
workaround, or alter roaming/RSO state.

## Results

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

- `patches/`: minimal LineageOS 23.2 diff and Gerrit commit-message draft.
- `module/template/`: fail-closed Magisk module source.
- `scripts/`: deterministic packaging and release verification.
- `docs/`: installation, rollback, evidence, XDA field reports, and Gerrit
  submission notes.

## Magisk preview module

The Release asset is a technical preview for the exact tested kernel/module
identity. It checks all of the following at every boot before replacing the
loaded driver:

- device is `coral`;
- kernel release exactly matches the tested build;
- `/vendor/lib/modules/wlan.ko` has the tested SHA-256;
- patched and stock fallback payloads have the published SHA-256 values;
- patched module vermagic exactly matches.

A mismatch disables the module without unloading Wi-Fi. A failed patched
module load immediately attempts the included stock payload and then the vendor
module. A pending marker disables the module on the next boot if Android never
completed the preceding boot validation.

Read [INSTALL.md](docs/INSTALL.md) and [ROLLBACK.md](docs/ROLLBACK.md) before
installing. The ZIP is tested with Magisk only; KernelSU and APatch are not
claimed.

## Upstream status

The three-hunk diff applies cleanly to
`LineageOS/android_kernel_google_msm-4.14` `lineage-23.2` at
`d5e735b330888123bac951d8305edc8f6828bb17`. Its target blobs are identical to
the built and device-tested baseline. The exact `d5e735b3` tree has not yet
been rebuilt and booted, so the Gerrit material remains a review candidate.

No Gerrit upload is performed by this repository. See
[GERRIT_SUBMISSION.md](docs/GERRIT_SUBMISSION.md).

## Scope

This project is intentionally independent from the experimental mixed HDR/SDR
display work on the same phone. Display framework, SurfaceFlinger, HWC,
kernel/DTBO and panel changes have different failure modes and release gates;
they are not bundled here.

## License and binaries

Original upstream files retain their copyright and license notices. The small
repository-authored scripts and documentation are ISC licensed. Release
`wlan.ko` objects retain the licenses of the corresponding kernel/qcacld source;
see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

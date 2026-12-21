# Maintainer report

[Evidence index](evidence/README.md) | [Test matrix](TEST_MATRIX.md) |
[XDA field reports](XDA_FIELD_REPORTS.md)

## Summary

The [follow-up Android 17 experiment](PMF_THROUGHPUT.md) compared both
drivers on the same 5 GHz hotspot. The slow state coincided with an RX
MPDU/A-MPDU counter ratio near one, while the patched driver reached
about 21. [Firmware logs](PMF_THROUGHPUT.md#block-ack-on-the-pixel-4-xl)
confirm 87 failed Block Ack negotiations across two stock optional runs.

Pixel 4 XL (`coral`) on LineageOS 23.2 could associate normally at an
866 Mbit/s PHY rate yet repeatedly fall into an approximately 25 Mbit/s data
path when the AP advertised optional Protected Management Frames (PMF).

A same-device, same-BSSID, same-LAN-endpoint A-B-A test measured:

- PMF on: 27.03 Mbit/s;
- PMF disabled: 216.51 Mbit/s;
- PMF restored: 25.50 Mbit/s.

The privacy-sanitized [A-B-A measurement excerpt](evidence/controlled-a-b-a.txt)
preserves the payload, elapsed-time, byte-rate and latency fields behind these
rounded values.

The minimal qcacld patch makes management encryption, BIP group-management
cipher encoding and RSN IE length use the same negotiated PMF condition. It
preserves explicit Required behavior and activates optional PMF only when both
the station and AP advertise MFPC.

For LineageOS 24.0, see the [physical Windows hotspot tests](ANDROID17.md#physical-windows-hotspot-tests).
The December `93beaa9a9117` runtime kernel and the `ac0306ac85b1` submission
base share the same qcacld tree. Those earlier Android 17 results measure the patched
driver only. The stock A-B-A control above belongs to LineageOS 23.2.

## Root cause

The legacy qcacld 3.0 path sets `MFPEnabled` when cfg80211 requests PMF
Required. Under optional PMF, the station RSN IE can still advertise MFPC while
`MFPEnabled` remains false. Three association/peer-state decisions continued to
key off the required-only boolean, leaving supplicant/AP negotiation and
driver/firmware state inconsistent.

The Pixel firmware reported failed Block Ack negotiation and aggregation
collapsed in the slow state. Both recovered with the patch. The firmware
records establish the local outcome. Only the separate WCN3990 report
has an over-the-air trace of unprotected ADDBA requests.

## Patch

The patch changes two files and three conditions:

1. `MgmtEncryptionType` is selected when PMF is explicitly enabled, or when
   station and AP are both MFPC.
2. BIP group-management cipher is appended when station and AP are both MFPC.
3. The RSN IE length uses exactly the same BIP condition.

The patch does not:

- disable PMF or clear MFPR;
- special-case an SSID, BSSID or application;
- modify `connectedProfile.MFPEnabled`;
- change self RSN capabilities sent to roam offload;
- claim optional-PMF roaming/RSO validation.

Although the tested device is coral, these three conditions are ordinary
qcacld 3.0 source logic rather than a coral device overlay or SSID workaround.
Maintainers of other devices with sufficiently similar qcacld trees can adapt
and compile the source change for their own kernel. That source-level scope is
separate from the binary compatibility of the coral-tested Magisk payload.

## Why both peers are required

An earlier [Google qcacld change](https://android.googlesource.com/kernel/msm-modules/qcacld/+/f8bf11125abeb93e7aaadb5f06f16482fea9fe1f)
used station MFPC alone to select peer management encryption. Lineage later
[reverted it on redbull](https://review.lineageos.org/c/401142) after a
WPA2-PSK throughput regression. Its specific cause is unconfirmed. On this legacy
coral path, the later AP-capability clearing branch cannot correct the optional
case because it is itself conditioned on required-only `MFPEnabled`.

Requiring the station/AP MFPC intersection retains optional-PMF support without
entering the PMF path on a legacy AP that does not advertise MFPC. Modern
Qualcomm connection-manager code independently follows the same intersection
model before encoding BIP and RSN length.

## LineageOS 23.2 device validation

| Scenario | Beacon state | Transport | Results (Mbit/s) |
|---|---|---|---:|
| Stock A1 | optional PMF | same-LAN control | 27.03 |
| Stock B | PMF disabled | same-LAN control | 216.51 |
| Stock A2 | optional PMF restored | same-LAN control | 25.50 |
| Patched optional | `MFPC=1, MFPR=0` | 8-stream WAN | 240.35 / 210.36 / 259.91 |
| Patched legacy | `MFPC=0, MFPR=0` | 64 MiB single-stream LAN | 192.45 / 302.86 / 290.06 |
| Patched Required | `MFPC=1, MFPR=1` | 64 MiB single-stream LAN | 341.361 / 401.801 / 418.404 |

The physical Required test used a fresh associated beacon that reported
`MFP-required MFP-capable (0x00cc)`, WPA3-SAE, 5 GHz, 80 MHz and a link rate up
to 866 Mbit/s. The associated BSSID and MFPR state remained stable; no new WLAN
critical log was observed.

The central [evidence index](evidence/README.md) links each row to its beacon,
sanitized local transcript or explicitly labelled archived summary.

Rows with different transports must not be compared as radio benchmarks. The
causal evidence is the same-endpoint A-B-A plus the disappearance of the fixed
bad state after the patch. The physical MFPR=1 test closes the Required-mode
regression boundary.

## LineageOS 23.2 build and source history

- Device-matching runtime source baseline:
  `9a2ea17c379a62b4044efee9de9a14143d9bbcfa` plus the same three functional
  hunks. This is the source lineage of the object loaded and
  throughput-tested on coral.
- Review-build baseline:
  `a8083f0fd30e62c1a765826cd973b73c093b8601`. Its `wlan.ko` build succeeded,
  but that object was not loaded on a device.
- Historical LineageOS 23.2 candidate baseline:
  `d5e735b330888123bac951d8305edc8f6828bb17`.
- Both target blobs are byte-identical across those baselines.
- Stable patch-id: `f8771d3956576297d8dea872e27b16d96fde8272`.
- Functional diff checkpatch: 0 errors, 0 warnings; inherited qcacld CamelCase
  checks only.
- The exact `d5e735b3` tree passes a clean standalone kernel build and the
  LineageOS `lineage_coral-userdebug` product `m kernel` path. A complete
  product build and a four-partition `system`/`product`/`system_ext`/`vendor`
  DSU archive also pass build, AVB-parse and ZIP-integrity checks. The product
  kernel SHA-256 is
  `e11ce655811b1b666db87dcddfd5b12ea42d6937e4f99937a2f1b2b227cbf2f1`;
  its packaged vendor `wlan.ko` SHA-256 is
  `3ef337a397d538c962b4743e72c1697f7e258e83f8b1618b98ae71708aa1b1d2`
  with GNU Build ID `070f865e98cf31175505db8e486e615ab0a0a3d7`.
- The matching `boot-debug.img` embeds that exact product kernel. Its SHA-256
  is `f802094ed048e0b248c2feabe41e7a9cc65c6e5b5a8300e86a55bc570a9f19e2`;
  the four-partition DSU ZIP SHA-256 is
  `5395e5f91feb9c336a528e935ee1803942c20e162478a0ab12d4812b6f74ab27`.
- That exact `d5e735b3` kernel/module pair was booted on coral as a single-boot
  DSU with root adbd. Runtime checks matched the packaged vendor-module hash,
  vermagic and GNU Build ID above.
- On a Windows WPA3-only 5 GHz SoftAP with a fresh physical
  `MFPC=1, MFPR=1` beacon, four-stream coral-to-Windows TCP measured
  `475.973 / 499.109 / 460.620 Mbit/s` with zero retransmits. The unchanged
  official 3-round x 8-stream WAN regression test measured
  `220.994 / 293.040 / 269.815 Mbit/s` and passed its floor, BSSID/MFPR/path,
  thermal and WLAN-critical-log gates.
- Three Wi-Fi off/on reconnect cycles all reassociated in 4 seconds and passed
  a fresh MFPR gate. A 2.4 GHz WPA3-only cross-band check overlapped the
  restored formal-system A/B control and showed no sustained DSU regression.
  See the
  [sanitized Windows runtime summary](evidence/windows-softap-v1.1-runtime-summary.txt).

The `9a2ea17c` Magisk payload and the `d5e735b3` DSU are separate runtime
baselines. The former exercised the in-place module upgrade. The latter
covered the source build, boot identity and Wi-Fi behavior for that revision.

## Historical v1.1 module preview

The v1.1 GitHub Release packages the device-tested `9a2ea17c` object.
The public support scope remains Pixel 4 XL (`coral`), but
v1.1 does not gate on codename, ROM name/version or Android Build ID. A profile
is eligible on the same exact `uname -r`; activation then requires vendor,
captured-stock and patched vermagic to agree, the patched payload hash to match,
and the loaded module GNU Build ID to match. The reference vendor hash records
the verified coral baseline and is a warning rather than a blocker.

The v1.1 ZIP distributes only the patched object. During booted-Android Magisk
installation it captures and verifies the device's current vendor object in
the private module directory. If patched loading fails, early boot tries that
device-local stock copy and then the current vendor path. The next-boot pending
guard remains. v1.1 retains the v1.0 internal ID for an in-place upgrade; the
v1.0 Release and its original artifacts remain immutable history.

The module is a hobbyist preview, not the desired long-term fix. Upstreaming the
source patch and rebuilding the normal LineageOS kernel is the maintainable
solution. The prebuilt payload has only been loaded and throughput-tested on
coral with its named kernel release and is not presented as a universal binary.

## Field reports

Independent XDA posts report severe asymmetric Wi-Fi throughput persisting
into official LineageOS 23 and AP-specific association failures. The thread
contains no PMF/RSN capture, so these reports establish affected-user symptoms,
not the PMF root cause. See [XDA_FIELD_REPORTS.md](XDA_FIELD_REPORTS.md).

## Requested review

Please review the MFPC checks in the shared join and reassociation path.
The patch leaves the roam-offload configuration and stored profile flags
untouched. Host roaming and firmware offload still need separate testing.

# Maintainer report

[Evidence index](evidence/README.md) | [Test matrix](TEST_MATRIX.md) |
[XDA field reports](XDA_FIELD_REPORTS.md)

## Summary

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

## Root cause

The legacy qcacld 3.0 path sets `MFPEnabled` when cfg80211 requests PMF
Required. Under optional PMF, the station RSN IE can still advertise MFPC while
`MFPEnabled` remains false. Three association/peer-state decisions continued to
key off the required-only boolean, leaving supplicant/AP negotiation and
driver/firmware state inconsistent.

PMF itself does not rate-limit ordinary data frames. The observed throughput
floor was a consequence of inconsistent association and peer state.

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

## Why both peers are required

An earlier Google qcacld change used station MFPC alone. Lineage later reverted
that change on redbull after a WPA2-PSK throughput regression. On this legacy
coral path, the later AP-capability clearing branch cannot correct the optional
case because it is itself conditioned on required-only `MFPEnabled`.

Requiring the station/AP MFPC intersection retains optional-PMF support without
entering the PMF path on a legacy AP that does not advertise MFPC. Modern
Qualcomm connection-manager code independently follows the same intersection
model before encoding BIP and RSN length.

## Device validation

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

## Build and source status

- Device-tested kernel source baseline:
  `a8083f0fd30e62c1a765826cd973b73c093b8601`.
- Current LineageOS 23.2 candidate baseline:
  `d5e735b330888123bac951d8305edc8f6828bb17`.
- Both target blobs are byte-identical between those baselines.
- Stable patch-id: `f8771d3956576297d8dea872e27b16d96fde8272`.
- Functional diff checkpatch: 0 errors, 0 warnings; inherited qcacld CamelCase
  checks only.
- The exact `d5e735b3` full tree has not yet been rebuilt or booted.

This distinction is intentional: clean application to unchanged target blobs
supports review, but it is not represented as a complete build/boot result for
the newer repository head.

## Module preview

The GitHub Release packages the already device-tested object, not an untested
`d5e735b3` rebuild. It activates only when the device, kernel release, exact
vendor module hash, payload hashes and vermagic match. It includes the exact
stock object, immediate same-boot fallback and a next-boot pending guard.

The module is a hobbyist preview, not the desired long-term fix. Upstreaming the
source patch and rebuilding the normal LineageOS kernel is the maintainable
solution.

## Field reports

Independent XDA posts report severe asymmetric Wi-Fi throughput persisting
into official LineageOS 23 and AP-specific association failures. The thread
contains no PMF/RSN capture, so these reports establish affected-user symptoms,
not the PMF root cause. See [XDA_FIELD_REPORTS.md](XDA_FIELD_REPORTS.md).

## Requested review

Please review whether all optional-PMF association paths that consume these
fields now share one negotiated condition, and whether a separate follow-up is
needed for roaming/RSO. The initial change deliberately leaves roaming state
untouched because it lacks an equivalent controlled test matrix.

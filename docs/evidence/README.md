# Public evidence index

This is the canonical evidence landing page for the Pixel 4 XL (`coral`)
optional-PMF throughput fix. It connects the user-visible Wi-Fi result, the
controlled local tests, the physical PMF Required gate, independent field
reports, the root-cause analysis and the release artifacts.

## Firmware follow-up

[Pixel 4 XL firmware messages](pmf-ba-trace.txt) and
[five fresh associations](pmf-ba-events.csv) show Block Ack negotiation
failures with optional PMF on the stock driver. See
[the event definitions and controls](../PMF_THROUGHPUT.md#block-ack-on-the-pixel-4-xl).
These are separate from the 48 transfers below.

## Evidence boundary

The [Android 17 driver comparison](../PMF_THROUGHPUT.md) uses one phone,
one kernel and one Windows hotspot. Its [per-transfer data](pmf-usb-crossover.csv)
include throughput and firmware counter deltas. See the
[patch notes and results](https://noahhhi.github.io/coral-wifi-pmf-fix/optional-pmf.html) and
[related work](../PMF_RELATED_CASES.md).

Within the earlier LineageOS 23.2 tests, the stock A-B-A sequence used the same
phone, BSSID, LAN endpoint, payload and single-stream transport while
the phone’s PMF policy was changed on/off/on. The WAN, legacy-LAN, Required-LAN and
Fast.com rows use different transports or sessions. They are regression or
corroboration evidence and must not be ranked against one another as radio
benchmarks.

## Evidence map

For Android 17, see the [mainline kernel boot](../LINEAGE24_KERNEL_TEST.md),
[per-round rates](lineage24-kernel-hotspot.csv) and
[reconnect and network checks](lineage24-kernel-hotspot-checks.txt).
For rc2 on the December device kernel, see the
[physical hotspot tests](../ANDROID17.md#physical-windows-hotspot-tests)
and [rc2 measurements](android17-rc2-hotspot.csv). The earlier
[desktop test report](../ANDROID17.md#follow-up-desktop-tests) and
[lab results](android17-rc2-lab.txt) cover the non-PMF network and simulations.
The table below covers LineageOS 23.2 work.

| Question | Path and result (Mbit/s) | What it establishes | Primary evidence |
|---|---|---|---|
| Does optional PMF trigger the stock failure? | Same-LAN A-B-A: `27.03 -> 216.51 -> 25.50` | Reversible, same-endpoint causal control | [Sanitized measurement excerpt](controlled-a-b-a.txt), [CSV](throughput-results.csv), [matrix](../TEST_MATRIX.md#controlled-results) |
| Is the fixed optional-PMF path still stuck near 25? | Eight-stream WAN: `240.35 / 210.36 / 259.91` | The fixed floor is absent; not a Wi-Fi ceiling test | [Archived report summary](patched-optional-pmf-wan-summary.txt), [matrix](../TEST_MATRIX.md#controlled-results) |
| Did the patch regress a non-MFPC WPA2 AP? | 64 MiB single-stream LAN: `192.45 / 302.86 / 290.06` | No legacy false-branch regression was observed | [Sanitized measurement excerpt](legacy-mfpc0-local-throughput.txt), [CSV](throughput-results.csv) |
| Does real PMF Required still work? | 64 MiB single-stream LAN: `341.361 / 401.801 / 418.404` | Physical `MFPC=1, MFPR=1` association and data-path pass | [Fresh beacon excerpt](mfpr1-beacon.txt), [sanitized measurement excerpt](mfpr1-local-throughput.txt) |
| Does v1.1 work on a Windows WPA3-only SoftAP? | Magisk: `484.494 / 488.001 / 487.149`; exact DSU: `475.973 / 499.109 / 460.620` | Physical MFPR1, zero-retransmit local TCP and exact source-head runtime pass | [Sanitized Windows runtime summary](windows-softap-v1.1-runtime-summary.txt), [matrix](../TEST_MATRIX.md#controlled-results) |
| Does the tested SoftAP provide IPv6? | Windows native hotspot failed; the audited macOS project HostAP passed matched IPv4/IPv6 exact-byte matrices through a bounded ULA/NAT66 extension | Dual stack is validated only for that project path; general native or long-idle support remains unclaimed | [Sanitized IPv6 follow-up](ipv6-softap-followup-summary.txt) |
| Is the impact visible in an ordinary browser test? | Fast.com: `27` before and `710` after | User-visible illustration only; separate sessions | [Screenshots and limits](#fastcom-illustration) |
| Did other LineageOS users report related symptoms? | Roughly `10-13` down while peers reached much higher rates, plus AP-specific failures | Independent field symptoms, not PMF causation | [XDA review with counterevidence](../XDA_FIELD_REPORTS.md) |
| What changed in the driver? | Three conditions in two qcacld files | Reviewable root-cause repair | [Maintainer report](../MAINTAINER_REPORT.md), [minimal diff](../../patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff) |
| How is it proposed and packaged? | [Gerrit 523169](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169) and Magisk preview | Review and hobbyist validation path | [Gerrit notes](../GERRIT_SUBMISSION.md), [commit-message draft](../../patches/GERRIT_COMMIT_MESSAGE.txt), [v1.1 Release](https://github.com/noahhhi/coral-wifi-pmf-fix/releases/tag/v1.1.0-preview1) |

## Controlled Wi-Fi and local-script evidence

The machine-readable [`throughput-results.csv`](throughput-results.csv)
contains the original controlled throughput series. The human-readable
[`TEST_MATRIX.md`](../TEST_MATRIX.md) records the interpretation rules and the
physical Required gate.

The three local measurement excerpts are privacy-sanitized derivatives of the
archived raw captures. They retain payload sizes, elapsed time, byte rate,
calculated Mbit/s and verdict, while removing network and device identifiers:

- [stock optional-PMF same-endpoint A-B-A](controlled-a-b-a.txt);
- [patched legacy WPA2 (`MFPC=0, MFPR=0`) local test](legacy-mfpc0-local-throughput.txt);
- [patched physical Required (`MFPC=1, MFPR=1`) local test](mfpr1-local-throughput.txt).

Every local single-stream rate is calculated as:

```text
Mbit/s = speed_Bps * 8 / 1,000,000
```

The patched optional-PMF WAN artifact retained only round-level results. Its
[public file](patched-optional-pmf-wan-summary.txt) is therefore labelled an
archived summary, not a raw per-stream transcript.

The [Windows SoftAP runtime summary](windows-softap-v1.1-runtime-summary.txt)
adds privacy-sanitized v1.1 results for both the packaged Magisk profile and
the exact current-source LineageOS DSU. It includes 5 GHz bidirectional TCP,
the official DSU WAN regression floor, repeated reconnect gates and 2.4 GHz
cross-band checks. Network credentials and endpoint identifiers are omitted.

The later [IPv6 SoftAP follow-up](ipv6-softap-followup-summary.txt) preserves the
Windows native-hotspot failure, then records a physical dual-stack pass on the
audited macOS project HostAP. The latter required project-scoped ULA/NAT66,
per-interface XNU router mode, unicast RA and exact-client temporary NDP because
the private HostAP did not deliver IPv6 multicast. It passed matched exact-byte
IPv4/IPv6 matrices and a short screen-off trial, but it is deliberately not
presented as native, arbitrary-client or long-idle support. This is a host-path
finding, not a change to the PMF patch.

## Physical PMF Required gate

The Required regression did not start until a fresh scan of the currently
associated BSS advertised both capability bits. The sanitized beacon excerpt
is [`mfpr1-beacon.txt`](mfpr1-beacon.txt):

```text
MFP-required MFP-capable (0x00cc)
```

The association used WPA3-SAE, 5 GHz, 80 MHz 802.11ac, reached an observed
866 Mbit/s negotiated link rate, kept the BSSID and MFPR state stable across
all three local runs, and produced no new WLAN crash/fatal/SSR/heartbeat event.

## Fast.com illustration

| User-provided pre-fix session | User-provided post-fix session |
|---|---|
| [![Pre-fix Fast.com result: 27 Mbps](fast-before-27mbps.png)](fast-before-27mbps.png) | [![Post-fix Fast.com result: 710 Mbps](fast-after-710mbps.png)](fast-after-710mbps.png) |

The screenshots show 27 and 710 Mbit/s. They are separate Fast.com sessions,
not a controlled same-endpoint benchmark, and are not used by themselves to
prove PMF causation.

For privacy, each public image is a deterministic top crop of the user-provided
1440x3040 PNG to 1440x1740. This removes the lower browser/client section,
including the pre-fix session's public client address. All identifying and
textual metadata, including build string, timestamp and image UUID, was
removed. No pixels inside the retained region were retouched or generated.

Public image SHA-256:

```text
f3345680db1a0d356b9d35c79c75f376b5f9afe5c58d358d28906708520b16a1  fast-before-27mbps.png
838f9522ef836af8093b1244b4a6aa0ea94539f2abf10aae3e796f25694aea3f  fast-after-710mbps.png
```

## XDA field evidence

The strongest independent sequence in the reviewed Pixel 4 XL thread is:

- [post #146](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90400436): roughly 13 Mbit/s down and 35 Mbit/s up on LineageOS 22.2;
- [post #194](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90434046): asks whether the issue was fixed in LineageOS 23;
- [post #196](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90434061): roughly 10/30 Mbit/s after updating to official LineageOS 23 while other devices reached roughly 600/600 Mbit/s.

The [full XDA review](../XDA_FIELD_REPORTS.md) also links AP-specific
association reports, the project author's own report, and contrary reports
from unaffected users. No reviewed post contains PMF/MFPC/MFPR or beacon
evidence, so they only corroborate the existence of similar field symptoms.

## Review and release chain

- [Maintainer-facing root-cause and validation report](../MAINTAINER_REPORT.md)
- [Complete test matrix and interpretation rules](../TEST_MATRIX.md)
- [Minimal LineageOS qcacld patch](../../patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff)
- [Historical 23.2 Gerrit message](../../patches/GERRIT_COMMIT_MESSAGE.txt)
- [LineageOS 24.0 build and Gerrit submission notes](../GERRIT_SUBMISSION.md)
- [v1.1 Preview Release](https://github.com/noahhhi/coral-wifi-pmf-fix/releases/tag/v1.1.0-preview1)
- [Immutable v1.0 Preview Release](https://github.com/noahhhi/coral-wifi-pmf-fix/releases/tag/v1.0.0-preview1)
- [Release checksums](../../SHA256SUMS) and [verification script](../../scripts/verify-release.sh)
- [Evidence-file checksums](SHA256SUMS)

## Evidence hierarchy

1. Same-endpoint A-B-A establishes the optional-PMF-dependent stock failure.
2. Driver-state review identifies the inconsistent optional-PMF condition.
3. Patched optional and legacy tests cover the intended and false branches.
4. A fresh physical `MFPR=1` beacon plus local throughput closes the Required
   regression boundary.
5. Fast.com and XDA reports illustrate user-visible impact and field symptoms;
   neither independently proves PMF causation.

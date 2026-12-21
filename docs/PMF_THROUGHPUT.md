# Why optional PMF slowed Wi-Fi on a Pixel 4 XL

[Patch notes and results](https://noahhhi.github.io/coral-wifi-pmf-fix/optional-pmf.html) · [48-transfer comparison](evidence/pmf-usb-crossover.csv) · [Related cases and upstream code](PMF_RELATED_CASES.md) · [Merged fix](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169/3)

**The slowdown tracked a loss of frame aggregation.** With optional PMF on
the same 5 GHz hotspot, the stock driver's receive counters showed about
one MPDU per A-MPDU. With the patch, they showed about 21. The TX ratio
rose from 1.00 to 10.57 and 7.62 in the two comparisons. The median
reported receive link rate was 866.7 Mbit/s throughout.

## Block Ack on the Pixel 4 XL

**The stock driver failed Block Ack setup with optional PMF.** Across
two runs, the firmware logged 87 ADDBA request sends and 87 failed
negotiations. Both patched runs and the stock PMF-off control each
recorded a successful negotiation and a successful response send.

[Filtered firmware log](evidence/pmf-ba-trace.txt) · [Five recording windows](evidence/pmf-ba-events.csv)

| Driver | AP PMF | Requests sent | BA success | BA failure | Responses sent | Down / up (Mbps) |
|---|---|---:|---:|---:|---:|---:|
| patched | optional | 1 | 1 | 0 | 1 | 632.2 / 575.7 |
| stock | optional | 44 | 0 | 44 | 0 | 16.1 / 40.1 |
| stock | off | 1 | 1 | 0 | 1 | 628.2 / 592.9 |
| stock | optional | 43 | 0 | 43 | 0 | 17.2 / 44.0 |
| patched | optional | 1 | 1 | 0 | 1 | 634.1 / 565.9 |

These five fresh associations are separate from the 48 transfers below.
Each 31-second recording started just before connecting to the test AP.
The Pixel used PSK on the same Windows hotspot, BSSID and 5745 MHz
channel at 80 MHz. For each window we ran one four-stream TCP download
and one upload, nominally seven seconds each. Optional uses a WPA2/WPA3
transition AP. The off control uses WPA2 only. The two optional pairs
reverse the driver order.

We read the phone's [firmware log channel](https://github.com/LineageOS/android_kernel_google_msm-4.14/blob/93beaa9a9117be69d5ee8a430af0ceaa867de9dc/drivers/staging/qca-wifi-host-cmn/utils/fwlog/dbglog_host.c#L1929-L1931)
over USB on qcacld-3.0 `5.2.03.9H`, Wi-Fi firmware `3.2.0.9.554.1`.
A local filter counted type-7 messages using the phone’s
`/vendor/firmware/Data.msc` dictionary (version 839549482, SHA-256
`06d3f26cef1f04faf724d23774e8685878f9171a6f7857899f152184ffd283a2`).
IDs 4978, 4979, 4980 and 4994 denote request send success, negotiation
success, negotiation failure and response send success, respectively.
The filter counted device-wide messages for the full recording window,
including association and background traffic. It reported no parse errors
or receive overruns. We checked the associated BSSID during each transfer.
These counts describe local firmware activity. They do not establish
delivery to the peer.

For uplink, the Pixel initiates setup. The firmware logged successful
request sends followed by failed negotiations. For downlink, the AP
initiates setup. The two stock optional windows had no response-send
successes and an RX ratio near one. ID 4971 was absent in all five windows.

The Pixel evidence establishes the local BA outcome. The
[WCN3990 capture](PMF_RELATED_CASES.md#wcn3990-with-ath10k) shows the
on-air protection bit and AP behavior on a different device.

## What changed on the phone

The [earlier stock test](evidence/controlled-a-b-a.txt) used LineageOS 23.2
and a 32 MiB single-stream HTTP download. Switching the phone's PMF policy
from optional to off and back gave 27.03, 216.51 and 25.50 Mbit/s.
This prompted a second experiment with the original and patched drivers
on the same Android 17 installation. The two experiments used different
networks and transports. The 25 Mbit/s figure describes the first setup.

On 22 December 2026 (UTC+8), the Pixel 4 XL ran a patched → stock → patched
sequence. Each table row summarizes three transfers in each direction.
Rates are receiver medians in Mbit/s. RX ratios use download rounds, TX
ratios use upload rounds. Compare drivers within each AP mode.

| Order | Driver | Access point | Client | Download | Upload | RX ratio | TX ratio |
|---:|---|---|---|---:|---:|---:|---:|
| 1 | patched-1 | optional | PSK | 606.10 | 590.73 | 20.73 | 10.57 |
| 2 | stock-1 | optional | PSK | 14.38 | 43.21 | 1.00 | 1.00 |
| 3 | stock-off | off | PSK | 590.64 | 591.02 | 22.70 | 10.72 |
| 4 | stock-required | required | SAE | 536.39 | 588.72 | 21.63 | 10.63 |
| 5 | stock-2 | optional | PSK | 15.26 | 43.23 | 1.00 | 1.00 |
| 6 | patched-2 | optional | PSK | 554.30 | 543.08 | 21.64 | 7.62 |
| 7 | patched-off | off | PSK | 563.91 | 546.39 | 22.01 | 7.75 |
| 8 | patched-required | required | SAE | 582.72 | 538.79 | 24.15 | 7.41 |

The first two rows and the second optional pair each kept the Windows
hotspot running across the driver change. Between pairs, the stock driver
was tested on the two control modes, then returned to optional PMF. The
second pair reverses the driver order. All phases used the same observed
BSSID, channel and width. Changing hotspot mode also changes the AKMs or
authentication options. The controls provide context rather than an
isolated test of a single PMF bit.

## What the counters tell us

On the first stock download the driver counted 13,125 received MPDUs and
13,127 received A-MPDUs. The first patched download recorded 112,773 and
4,942. An A-MPDU can carry many individual MPDUs in one transmission,
sharing the cost of contention, the preamble and acknowledgement. When
that batching disappears, more airtime goes into overhead. A high
negotiated PHY rate alone cannot predict application throughput.

The ratio is the change in the MPDU counter divided by the change in the
A-MPDU counter over one transfer, summed across all four traffic classes
before division. The table reports the median of the three unrounded ratios. These
are firmware counters exposed by [the driver's link statistics API](https://github.com/LineageOS/android_kernel_google_msm-4.14/blob/ac0306ac85b102ec1cfea5d43d7cba8c6a9ebb0a/drivers/staging/qcacld-3.0/core/hdd/src/wlan_hdd_stats.c#L335-L356).
They include background traffic and can differ slightly in accounting,
so a ratio close to one supports very little multi-frame aggregation.
Exact frame counts per transmission require a radio capture.

## Why PMF matters

1. Both peers can advertise PMF capability (MFPC) without requiring
   protection (MFPR). The old driver [sets MFPEnabled for a required request](https://github.com/LineageOS/android_kernel_google_msm-4.14/blob/ac0306ac85b102ec1cfea5d43d7cba8c6a9ebb0a/drivers/staging/qcacld-3.0/core/hdd/src/wlan_hdd_cfg80211.c#L19513-L19515).
2. That condition could leave the management cipher unset and the
   [firmware PMF flag clear](https://github.com/LineageOS/android_kernel_google_msm-4.14/blob/ac0306ac85b102ec1cfea5d43d7cba8c6a9ebb0a/drivers/staging/qcacld-3.0/core/wma/src/wma_mgmt.c#L1404-L1405).
   The [patch](../patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff)
   checks both peers for optional PMF and updates the management cipher,
   the group management suite in the RSN element and its length together.
3. PMF protects [Block Ack setup action frames](https://github.com/LineageOS/android_kernel_google_msm-4.14/blob/ac0306ac85b102ec1cfea5d43d7cba8c6a9ebb0a/drivers/staging/qcacld-3.0/core/mac/src/pe/lim/lim_utils.c#L7135-L7157).
   The follow-up firmware logs confirm negotiation failures in the slow
   state. The experiment changed the three patch conditions together
   and did not measure the protection bit on the air.

## Reproduction and limits

- Pixel 4 XL, LineageOS 24.0, kernel `4.14.357-openela-g93beaa9a9117`,
  qcacld-3.0 `5.2.03.9H`. The phone used the matching v1.2.0-rc2
  driver and the vendor module on the same installed kernel. The
  [separate test of the Gerrit kernel](LINEAGE24_KERNEL_TEST.md)
  describes the upstream build. Both kernel bases share qcacld tree
  `0091cb670a7d4f1029d4379bbf16ee829e34152d`.
- Checked live WLAN GNU Build IDs before and after every transfer.
  Stock `07c0bd43b5f084f66ae448c3bc6124b821433794`,
  patched `937a07d21b0576dd584edebd6d266596f2def736`.
  The module was disabled for one boot, then restored and verified.
- Windows 11, Qualcomm FastConnect 7800, 5745 MHz, 80 MHz.
  Windows ran the iperf3 client and the phone ran a one-shot server.
  Four TCP streams, nominal ten seconds each direction, download first.
  A temporary profile with a static local IPv4 address avoided DHCP
  dependence. USB carried control traffic. No internet speed claim.
- Verified the associated BSS, advertised RSN capabilities and Android
  security type. AP modes were WPA2 PSK (0x0000), WPA2/WPA3 transition
  with the phone using PSK (0x0080) and WPA3 SAE (0x00c0). These fields
  do not establish per-frame protection. During an extra diagnostic,
  the supplicant's reply was unavailable. No change to a saved personal
  network or to SELinux was needed.
- Each transfer sampled the link about once a second. The CSV records
  medians of reported PHY rates and RSSI per transfer. It preserves
  actual sender/receiver durations, post-transfer cached scan ages and
  thermal readings. Station retries are local TX counters, not AP
  downlink retries. Blank TCP retransmit values mean the sender did
  not provide them. The last patched optional upload recorded 277 TCP
  retransmissions at 494.878 Mbit/s. All three runs are included.
- This is one phone and one hotspot. The short runs do not establish
  general performance gains, parity in the other modes, roaming behavior
  or a precise upper bound. On another phone, check the actual driver
  path before making a prediction.
- Codex (gpt-6.3-astra) assisted with test orchestration, analysis and
  reporting. The measurements came from the physical phone, Windows,
  iperf3 and the driver counters.

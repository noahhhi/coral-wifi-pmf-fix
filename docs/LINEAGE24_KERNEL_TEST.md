# Pixel 4 XL mainline kernel test

On 2026-12-20 the Pixel 4 XL (`coral`) booted the patched `lineage-24.0`
kernel and loaded the matching qcacld driver. This was an end-to-end
check of the submitted source on one phone. The
[earlier rc2 tests](ANDROID17.md#physical-windows-hotspot-tests) used the
December device kernel.

## What ran

| Check | Observed value |
|---|---|
| LineageOS kernel parent | `ac0306ac85b102ec1cfea5d43d7cba8c6a9ebb0a` |
| Patched Git tree | `bf3f7627f3c9eaa1eb5bb52640f0be3b6933bc5b` |
| Android userspace and vendor | `24.0-20261205-UNOFFICIAL-coral` |
| Running kernel | `4.14.357-openela-gac0306ac85b1-dirty` |
| Kernel GNU Build ID | `a95d7a5702bdf4d14a3afbf31479afa81aa39376` |
| Loaded WLAN GNU Build ID | `b2183abb8ddab62a395e4407cbb9d5aabe6578bf` |
| Stripped test driver SHA-256 | `139e20b672e0caa9989420b9e070d7cda0d9751ebbc85acb9847e6545b9413df` |

The [standalone build](GERRIT_SUBMISSION.md#mainline-build-check) used
Android Clang r596125, arm64 `floral_defconfig` and full LTO. The staged
patch accounts for the `-dirty` suffix. The Git tree from the exported
patch matched the build tree. Before boot, all 2,555 symbol-version records
from the 27 installed vendor modules matched the candidate's
`Module.symvers`. The 398 WLAN import records were byte-identical.

A temporary boot image kept the active Magisk ramdisk, DTB and boot
arguments. Only the kernel payload changed. Fastboot loaded the image into
memory without writing either boot slot. A one-boot Magisk script restored
the normal rc2 script before checking the running kernel ID and configuration,
the stock and test driver hashes and the stock module's zero reference count.
It then unloaded the vendor WLAN module, inserted the stripped candidate and
checked its live GNU Build ID. Android completed boot with SELinux enforcing,
`wlan0` and the supplicant present. The service recorded boot success
at 25.75 seconds and cleared the boot guard at 25.76 seconds.

## Why the capability checks matter

Under optional PMF, both peers can advertise management frame protection
capability (MFPC) even though the cfg80211 request does not require PMF.
The driver previously used the required-only flag when selecting peer
management encryption and writing the group management cipher suite.
The patch checks both peers' MFPC bits. It uses the same condition for
writing the suite and counting its length in the RSN element. With no
cached PMKID, the element needs two bytes for a zero PMKID count plus four
for the suite. With an existing PMKID count it needs four extra bytes.
The explicit Required path and the fallback for APs without MFPC remain.

The [stock on/off/on control](evidence/controlled-a-b-a.txt) is historical
LineageOS 23.2 evidence. This run tests the patched 24.0 path. It does not
measure a stock-to-patched speedup or isolate the firmware mechanism.

## Physical Wi-Fi measurements

A Windows 11 desktop with a Qualcomm FastConnect 7800 and wired upstream
provided temporary mobile hotspots. Each test used an isolated saved profile
with static IPv4 to avoid the earlier hotspot DHCP issue. A temporary NAT
rule covered one test IP. The desktop ran an iperf3 client against a one-shot
server bound to the phone's Wi-Fi address. Each direction used four parallel
TCP streams. The values below are medians of three receiver measurements
in Mbit/s. Down denotes desktop to phone. Signal level, rate adaptation and
run lengths varied, so the rows do not rank authentication protocols.

For every series, the test read the current BSSID and Android security type,
confirmed the connected BSS in a fresh scan and decoded RSN capability bits
7 (MFPC) and 6 (MFPR). It rechecked the Android association after each
transfer and repeated the scan after each download/upload pair.
The AP policy and selected AKM do not prove protection of individual frames.

| AP setting | Client | AP PMF | Seconds per direction | 5 GHz down / up | 2.4 GHz down / up |
|---|---|---|---:|---:|---:|
| WPA2/WPA3 | PSK | optional | 10 | 400.58 / 503.01 | 55.17 / 56.66 |
| WPA3 | SAE | required | 10 | 416.56 / 519.39 | 93.55 / 64.27 |
| WPA2 | PSK | off | 6 | 410.45 / 537.02 | 83.99 / 64.35 |
| WPA2/WPA3 | SAE | optional | 6 | 422.47 / 518.86 | 61.59 / 56.98 |

The first 5 GHz transition PSK series reached 416.51 / 400.58 / 314.59
Mbit/s down. A repeat with a new temporary profile (M5R) reached
427.13 / 423.11 / 437.74 Mbit/s down and 495.28 / 518.42 / 507.58 Mbit/s up.
The earlier sustained 25 Mbit/s symptom did not appear in these
measurements. The 27 measured uploads, including the repeat, recorded
0 TCP retransmissions. Windows supplied no retransmission count for
downloads. See the [per-round measurements](evidence/lineage24-kernel-hotspot.csv).

## Reconnection and internet checks

In nine completed Wi-Fi off/on cycles, the phone initially chose the
test hotspot 4 times and the existing saved network 5 times. The test
explicitly selected the hotspot in the latter cases. At each rejoin check,
the association matched the intended security and BSSID. During the first
5 GHz PSK series, Android switched back to the original network after the
third association and before the final internet check. The supplicant
reported a locally generated disconnect, reason 3. This is recorded in the
[network checks](evidence/lineage24-kernel-hotspot-checks.txt).

One repeat took 22.8 seconds to reach association with an IPv4 address.
The other eight initial selections took 1.2 to 2.7 seconds.

The repeated PSK series and WPA3-only series added a two-second TCP
download immediately after each rejoin. All six transferred data
(134.27–311.82 Mbit/s). A USB transport switch interrupted an
earlier WPA3 reconnect sequence. Those partial results are excluded from
the nine-cycle count. All three WPA3 reconnects were then rerun.

Android reported a validated network at 24 of 27 post-round checks.
The desktop did not respond to the gateway ping. Independent IPv4 HTTPS
checks also intermittently failed to return 204, including when Android
marked Wi-Fi validated. These observations limit internet claims. The
tests cover local data transfer. WAN performance, host roaming and
firmware roam offload remain untested.

## Return to the installed system

No matching WLAN fatal, subsystem restart, unknown-symbol or version
mismatch messages were found in the checked kernel log. The test
hotspot, temporary profiles, NAT rule and helper were removed. The
original Magisk scripts and all 11 module files matched the backup.
A normal reboot returned to the original boot slot, kernel and rc2
driver. Both live Build IDs matched the pre-test state. Android validated
the original 5 GHz connection and the HTTPS control returned 204.
The boot partition and vendor driver hashes were unchanged. The saved
network list matched when compared in the same pre-unlock state.

## AI assistance

OpenAI Codex (`gpt-6.3-astra`) assisted with source review, build and
boot orchestration, test scripts, analysis and reporting. The measurements
came from the physical phone, its kernel and Android diagnostics, and
iperf3. The separate 108-case source checks used simulated inputs.

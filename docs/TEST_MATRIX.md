# Test matrix

[Evidence index](evidence/README.md) | [Maintainer report](MAINTAINER_REPORT.md)

For LineageOS 24.0, see the [kernel and driver boot test](LINEAGE24_KERNEL_TEST.md)
and the [Android 17 Magisk validation record](ANDROID17.md).
The measurements below are from LineageOS 23.2.

For the subsequent comparison of both drivers across three 5 GHz AP
modes, see [the crossover report](PMF_THROUGHPUT.md).

## Interpretation rules

- Mbit/s values are application-layer throughput, not PHY rates.
- Compare the stock A-B-A rows directly; they use the same phone, BSSID and LAN
  endpoint.
- Do not use the WAN and LAN rows as a cross-row radio ranking.
- Fast.com screenshots are user-visible corroboration only.
- A PMF Required result is accepted only when a fresh associated beacon
  advertises both MFPC and MFPR.

## Controlled results

| ID | Driver | Security | MFPC | MFPR | Endpoint | Runs (Mbit/s) | Result | Evidence |
|---|---|---|---:|---:|---|---:|---|---|
| A1 | stock | transition BSS, PMF on | 1 | 0 | same LAN | 27.03 | bad state reproduced | [A-B-A excerpt](evidence/controlled-a-b-a.txt) |
| B | stock | temporary PMF off | 0 | 0 | same LAN | 216.51 | control recovered | [A-B-A excerpt](evidence/controlled-a-b-a.txt) |
| A2 | stock | transition BSS, PMF restored | 1 | 0 | same LAN | 25.50 | bad state reproduced | [A-B-A excerpt](evidence/controlled-a-b-a.txt) |
| P1 | patched | transition BSS | 1 | 0 | 8-stream WAN | 240.35 / 210.36 / 259.91 | fixed floor absent | [Archived summary](evidence/patched-optional-pmf-wan-summary.txt) |
| P2 | patched | legacy WPA2 | 0 | 0 | 64 MiB LAN | 192.45 / 302.86 / 290.06 | no legacy regression observed | [Local excerpt](evidence/legacy-mfpc0-local-throughput.txt) |
| P3 | patched | WPA3-SAE Required | 1 | 1 | 64 MiB LAN | 341.361 / 401.801 / 418.404 | physical Required pass | [Beacon](evidence/mfpr1-beacon.txt), [local excerpt](evidence/mfpr1-local-throughput.txt) |
| P4 | v1.1 Magisk profile | Windows WPA3-only SoftAP, 5 GHz | 1 | 1 | four-stream LAN, coral to Windows | 484.494 / 488.001 / 487.149 | 0 TCP retransmits; fresh gate pass | [Windows runtime summary](evidence/windows-softap-v1.1-runtime-summary.txt) |
| P5 | exact `d5e735b3` DSU | Windows WPA3-only SoftAP, 5 GHz | 1 | 1 | four-stream LAN, coral to Windows | 475.973 / 499.109 / 460.620 | exact kernel/module runtime pass | [Windows runtime summary](evidence/windows-softap-v1.1-runtime-summary.txt) |
| P6 | exact `d5e735b3` DSU | Windows WPA3-only SoftAP, 5 GHz | 1 | 1 | 3 rounds x 8-stream IPv4 WAN | 220.994 / 293.040 / 269.815 | official regression floor pass | [Windows runtime summary](evidence/windows-softap-v1.1-runtime-summary.txt) |
| P7 | v1.1 Magisk profile | macOS project HostAP, 5 GHz | 1 | 1 | matched 3-source IPv4/IPv6 WAN | IPv4: 7.310 / 5.312 / 5.389; IPv6: 6.916 / 6.189 / 6.751 | 18/18 exact-byte streams; bounded custom dual-stack path | [IPv6 follow-up](evidence/ipv6-softap-followup-summary.txt) |

## Physical MFPR=1 gate

- Associated beacon: `MFP-required MFP-capable (0x00cc)`.
- Station security: WPA3-SAE.
- Radio: 5 GHz, 80 MHz, 802.11ac.
- Maximum observed negotiated rate: 866 Mbit/s.
- BSSID and MFPR remained stable across all three runs.
- New WLAN crash/fatal/SSR/heartbeat events: 0.

The public beacon excerpt is intentionally sanitized in
[`evidence/mfpr1-beacon.txt`](evidence/mfpr1-beacon.txt).

## LineageOS 23.2 build and runtime checks

- Exact `d5e735b3` standalone kernel build: pass.
- `lineage_coral-userdebug` product `m kernel`: pass.
- Complete product build and four-partition DSU packaging: pass.
- AVB parsing for `system`, `product`, `system_ext` and `vendor`: pass.
- `boot-debug.img` embeds the exact product kernel: pass.
- Single-boot DSU device boot with root adbd: pass.
- Exact runtime vendor `wlan.ko` hash, vermagic and loaded Build ID: pass.
- Physical 5 GHz WPA3-SAE Required association and fresh MFPR gate: pass.
- Local bidirectional TCP, official WAN floor, three reconnect cycles and
  2.4 GHz cross-band regression checks: pass.

## Fast.com screenshots

The user supplied separate pre-fix and post-fix screenshots showing 27 and
710 Mbit/s. They were captured in different sessions and are not used as the
controlled A-B-A endpoint. Public copies are top-cropped to omit network/client
details and have all metadata removed.

## Still outside scope

- Optional-PMF roaming and roam-offload transitions.
- Other Pixel models, kernels or vendor module identities.
- KernelSU/APatch packaging.
- Native general-purpose IPv6 SoftAP support remains unvalidated. Windows
  Mobile Hotspot still provided no usable IPv6 client path. The audited macOS
  project HostAP passed a bounded ULA/NAT66, unicast-RA and exact-client NDP
  path, but arbitrary clients, multicast delivery and long-idle operation are
  not claimed. See the [sanitized follow-up](evidence/ipv6-softap-followup-summary.txt).
- Multi-client airtime and injected management-frame robustness testing.

# Test matrix

[Evidence index](evidence/README.md) | [Maintainer report](MAINTAINER_REPORT.md)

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

## Physical MFPR=1 gate

- Associated beacon: `MFP-required MFP-capable (0x00cc)`.
- Station security: WPA3-SAE.
- Radio: 5 GHz, 80 MHz, 802.11ac.
- Maximum observed negotiated rate: 866 Mbit/s.
- BSSID and MFPR remained stable across all three runs.
- New WLAN crash/fatal/SSR/heartbeat events: 0.

The public beacon excerpt is intentionally sanitized in
[`evidence/mfpr1-beacon.txt`](evidence/mfpr1-beacon.txt).

## Fast.com screenshots

The user supplied separate pre-fix and post-fix screenshots showing 27 and
710 Mbit/s. They were captured in different sessions and are not used as the
controlled A-B-A endpoint. Public copies are top-cropped to omit network/client
details and have all metadata removed.

## Still outside scope

- Optional-PMF roaming and roam-offload transitions.
- Other Pixel models, kernels or vendor module identities.
- KernelSU/APatch packaging.
- A complete rebuild and boot of the exact `d5e735b3` repository head.

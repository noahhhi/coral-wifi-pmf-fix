# Public evidence

## Fast.com illustration

| User-provided pre-fix session | User-provided post-fix session |
|---|---|
| ![Pre-fix Fast.com result: 27 Mbps](fast-before-27mbps.png) | ![Post-fix Fast.com result: 710 Mbps](fast-after-710mbps.png) |

The screenshots show 27 and 710 Mbit/s. They are separate Fast.com sessions,
not a controlled same-endpoint benchmark, and are not used by themselves to
prove PMF causation.

For privacy, each public image is a deterministic top crop of the user-provided
1440x3040 PNG to 1440x1740. This removes the lower browser/client section,
including the pre-fix session's public client address. All metadata, including
build string, timestamp and image UUID, was removed. No pixels inside the
retained region were retouched or generated.

Public image SHA-256:

```text
f3345680db1a0d356b9d35c79c75f376b5f9afe5c58d358d28906708520b16a1  fast-before-27mbps.png
838f9522ef836af8093b1244b4a6aa0ea94539f2abf10aae3e796f25694aea3f  fast-after-710mbps.png
```

## Controlled numeric data

[`throughput-results.csv`](throughput-results.csv) contains the public test
matrix. The critical causal sequence is stock optional-PMF on/off/on on the
same phone, BSSID and LAN endpoint: 27.03 / 216.51 / 25.50 Mbit/s.

The physical Required regression used a fresh associated beacon containing the
sanitized capability excerpt in
[`mfpr1-beacon.txt`](mfpr1-beacon.txt), followed by three local single-stream
runs at 341.361 / 401.801 / 418.404 Mbit/s.

## Evidence hierarchy

1. Same-endpoint A-B-A establishes the PMF-dependent bad state.
2. Driver-state review identifies the inconsistent optional-PMF condition.
3. Patched optional and legacy tests check the intended and false branches.
4. A physical MFPR=1 beacon plus throughput closes Required-mode regression.
5. Fast.com and XDA reports illustrate user-visible impact only.

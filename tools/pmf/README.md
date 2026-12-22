# Optional PMF backports for qcacld-3.0

[Pixel 4 XL report](https://noahhhi.github.io/coral-wifi-pmf-fix/optional-pmf.html) · [27 candidate kernel branches](../../docs/scope/data/priority.csv) · [Six source groups](../../docs/scope/data/six-groups.csv)

Run these commands from this directory with Python 3.8+ and Git. The scanner works offline with kernel trees, module trees and standalone qcacld-3.0 source.

```sh
python3 pmf_scope.py /path/to/kernel
python3 pmf_scope.py --csv /path/to/kernel /path/to/modules > results.csv
python3 apply_pmf.py /path/to/kernel
```

The last command runs `git apply --check`. To edit a matching checkout, run `python3 apply_pmf.py --apply /path/to/kernel` and inspect the diff. The helper never commits, pushes or flashes a device.

## What to check

- **PRIORITY** matches the legacy peer cipher check and both RSN edits. Confirm the selected driver, final kernel config, WLAN profile and loaded module. The helper requires a recognized seven-file signature and an in-tree Makefile selecting qcacld-3.0. A missing final config still needs verification.
- **CHECK_BUILD** includes conditional paths. Inspect `WLAN_CONV_CRYPTO_IE_SUPPORT` in the actual build. Pixel 4a 5G, Pixel 5 and Pixel 5a need separate review. Neither patch fits their tree.
- **VDEV_BOTH**, **CM_VDEV** and **CORAL_RULE** skip this backport. Other results require checking the source by hand.

The scanner matches C snippets without evaluating preprocessor branches. Its signature is the first 16 hex digits of SHA-256 over seven concatenated Git blob IDs in the order defined by `_FINGERPRINT_KEYS`. The version header is separate. The two [patches](patches/) implement the [merged Pixel logic](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169) with different context.

## Suggested review process

1. Find a tester who can reproduce [issue 8865](https://gitlab.com/LineageOS/issues/android/-/issues/8865) on OnePlus 6T or Xperia XZ3. For Mi MIX 2, coordinate with the author of [511996](https://review.lineageos.org/c/LineageOS/android_kernel_xiaomi_msm8998/+/511996/1). Test the two approaches in separate builds.
2. Compare the original and patched driver on the same firmware and AP. Check boot, association and reconnect with PMF off, optional and required. Include a WPA2 AP without PMF. Record the device, build, driver, firmware, negotiated PMF, median download and upload rates, and Block Ack or aggregation counters.
3. Submit one change per shared kernel branch with the actual results. Ask other maintainers to verify their own builds. If a regression appears, pause that group and isolate the change.

Run `python3 -m unittest` for the offline tests. Patch application and reversal were checked on 27 source snapshots. [Function tests](../../docs/scope/data/host-tests.csv) cover six groups with mocked dependencies. The hardware measurements in this project are from Pixel 4 XL.

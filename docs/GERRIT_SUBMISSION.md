# LineageOS Gerrit review guide

The submission target for Pixel 4 XL (`coral`) is
[`LineageOS/android_kernel_google_msm-4.14`](https://github.com/LineageOS/android_kernel_google_msm-4.14)
on `lineage-24.0`. The December 20 review base is
[`ac0306ac85b1`](https://github.com/LineageOS/android_kernel_google_msm-4.14/commit/ac0306ac85b102ec1cfea5d43d7cba8c6a9ebb0a).
The [device entry](https://github.com/LineageOS/lineage_wiki/blob/main/_data/devices/coral.yml)
lists the kernel and branch.

[Change 523169](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169) was merged on `lineage-24.0` as [patch set 3](https://github.com/LineageOS/android_kernel_google_msm-4.14/commit/aa1404d9ef7e276c27da819136126082379643c1).
The [follow-up driver comparison](PMF_THROUGHPUT.md) measured throughput and aggregation on the installed December kernel.
[Patch Set 2](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169/2) added the live device test results and AI attribution.
Its source tree is identical to the one tested. The
[review comment](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169#message-1290f2f2888b4b79d11148a63496df5eecd781c0)
explains the checks, reconnect observations and limits.

## Patch scope

The [three-hunk diff](../patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff)
retains its original filename. It applies byte for byte to this 24.0 base.
Its stable Git patch ID is `f8771d3956576297d8dea872e27b16d96fde8272`.
The kernel change contains only `csr_api_roam.c` and `csr_util.c`. Keep the
Magisk scripts, binaries, screenshots and measurement files in this project.

An [earlier Google change](https://android.googlesource.com/kernel/msm-modules/qcacld/+/f8bf11125abeb93e7aaadb5f06f16482fea9fe1f)
used the station's MFPC flag to select peer management encryption.
[LineageOS reverted the change on redbull](https://review.lineageos.org/c/401142)
after a WPA2 regression. This patch checks AP capability too. The cause
of the redbull regression remains unconfirmed.

## Mainline build check

The two modified files were staged on the unmodified 24.0 base. A standalone
arm64 build with Android Clang r596125, `floral_defconfig` and full LTO
completed `Image.lz4` and `modules`. The compiled tree was
`bf3f7627f3c9eaa1eb5bb52640f0be3b6933bc5b`. The exported patch recreated that
tree from its base. The kernel reports `4.14.357-openela-gac0306ac85b1-dirty`
because the build used staged edits. No SCM version override was used.

| Output | SHA-256 |
|---|---|
| `.config` | `0b20672bfb7374a1440ab9b15e226e086e231717535c75262b30e9de0df73430` |
| `Image.lz4` | `8b8ea20048c3219c3729a565c676323259ea7732c00b8a118a60105823e9cde9` |
| Unstripped `wlan.ko` | `5e93f1ff1472ffb1ad0769f6c5f6afab4c7125abe5d3a7f0be9576542ae25150` |

The kernel's `checkpatch.pl` reported zero errors, zero warnings and four
checks on the functional diff, all for existing CamelCase names. The build
retained Kconfig and host-tool warnings. The 482 WLAN export warnings match
the December build. The import CRC table also matches, but kernel releases
differ. A [one-time boot](LINEAGE24_KERNEL_TEST.md) exercised the patched
kernel and its own WLAN driver. Neither artifact is included in the rc2 ZIP.

## Evidence for review

- [Mainline boot and physical Wi-Fi tests](LINEAGE24_KERNEL_TEST.md) on
  `ac0306ac85b1` plus the patch, including the live kernel and WLAN Build IDs,
  test methods, limitations and AI assistance disclosure.

- [Stock control on LineageOS 23.2](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a6c42e87e701fd77b8009fe111cc486e2d4cabbf/docs/evidence/controlled-a-b-a.txt).
  The same endpoint measured 27.03, 216.51 and 25.50 Mbit/s as optional
  PMF was enabled, disabled and restored.
- [Earlier Android 17 rc2 runs](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a6c42e87e701fd77b8009fe111cc486e2d4cabbf/docs/ANDROID17.md#physical-windows-hotspot-tests)
  and [per-round measurements](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a6c42e87e701fd77b8009fe111cc486e2d4cabbf/docs/evidence/android17-rc2-hotspot.csv).
  The phone ran `93beaa9a9117` plus the patch. That revision and the Gerrit
  base share the same qcacld tree, `0091cb670a7d4f1029d4379bbf16ee829e34152d`.
  Those earlier runs did not include a stock control on that hotspot.
- [Lab fixtures](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a6c42e87e701fd77b8009fe111cc486e2d4cabbf/docs/evidence/android17-rc2-lab.txt).
  On the 24.0 base the same 108 paired host cases produced 24 intended
  changes, 60 unchanged accepts and 24 unchanged rejects. This uses stubbed
  PSK inputs. The physical tests cover PSK and SAE on both bands.

The shared host join code can run during reassociation. Roaming and
firmware offload still need separate testing. No throughput claim extends
to another device or kernel.

## Patch sets and review

Follow the [LineageOS submission guide](https://github.com/LineageOS/lineage_wiki/blob/main/pages/how-tos/submitting_to_gerrit.md).
The contributor must accept the applicable agreement and use a registered
Gerrit email. The [older 23.2 message](../patches/GERRIT_COMMIT_MESSAGE.txt)
records the earlier DSU work. Keep one Change-Id for successive patch sets
of the same review. The coral maintainers listed by the wiki use the
Gerrit accounts [mikeioannina](https://review.lineageos.org/accounts/mikeioannina)
and [njohnson](https://review.lineageos.org/accounts/njohnson).
See the [LineageOS attribution guidance](https://github.com/LineageOS/charter/blob/9ee719ec4a84fb72cbc04725e55c0da833fe6db6/ai-coding-assistants.md#attribution).

# Related PMF throughput reports and driver changes

The [Pixel 4 XL tests](PMF_THROUGHPUT.md) reproduced a loss of aggregation
under optional PMF and recovery after the driver fix. On WCN3990, an
over-the-air trace shows an unprotected ADDBA request going unanswered.
The [comparison](https://noahhhi.github.io/coral-wifi-pmf-fix/optional-pmf.html#addba)
pairs that trace with the [Pixel firmware logs](evidence/pmf-ba-trace.txt)
and the Mi MIX 2 observations. The Pixel logged 87 failed Block Ack
negotiations across two stock optional-PMF windows and none in either
patched window.

All rates below are in Mbit/s from the wireless client's perspective.
Compare results within each test.

## WCN3990 with ath10k

The [ath10k patch report](https://www.mail-archive.com/ath10k@lists.infradead.org/msg18135.html)
describes a comma four (SDM845, firmware `WLAN.HL.2.0.c10-00459`).
mac80211 negotiated PMF, but the firmware file omitted a capability bit
that ath10k checked before setting the peer PMF flag. On both 2.4 and
5 GHz the station sent unprotected Add Block Ack (ADDBA) requests. The
access point (AP) did not answer and no agreement formed. With the flag
set, the author observed protected requests and Block Ack traffic.

In a [5 GHz WPA3 iperf3 test](https://www.mail-archive.com/ath10k@lists.infradead.org/msg18217.html)
the author kept the kernel unchanged and toggled only the `mfp-support`
bit in `firmware-5.bin`.

| Direction | Bit absent | Bit present |
|---|---:|---:|
| Download | 21.6–21.7 | 242.5–243.7 |
| Upload | 22.6–31.6 | 273.8–287.7 |

The [QCM2290 follow-up](https://lkml.iu.edu/2611.1/19777.html) quotes those
comma four numbers and separately reports an improvement without figures.

The [transmitter initiates Block Ack for a traffic ID](https://docs.kernel.org/driver-api/80211/mac80211-advanced.html#tx-a-mpdu-aggregation).
The captured requests came from the station, so they describe **uplink**
setup. For a Pixel **download**, the relevant evidence would be the AP's
request and the phone's response, or the AP's transmit session state for
the affected traffic ID.

## Xiaomi Mi MIX 2 with qcacld-3.0

[LineageOS proposal 511996, patch set 1](https://review.lineageos.org/c/LineageOS/android_kernel_xiaomi_msm8998/+/511996/1)
sets `MFPEnabled` when the supplicant advertises PMF capability (MFPC).
The author tested `chiron` with a TP-Link XB432v and four iperf3 streams.

| Network | Download, before → after | Upload, before → after |
|---|---:|---:|
| 5 GHz WPA2/WPA3 transition, optional PMF | 36 → 590 | 59 → 633 |
| 5 GHz WPA2/WPA3 transition, SAE | 35 → 571 | 45 → 621 |
| 2.4 GHz WPA2/WPA3 transition, SAE | 16 → 88 | 30 → 97 |
| 5 GHz WPA3-SAE only | 525 → 581 | 636 → 639 |
| 5 GHz PMF disabled on the phone | 563 → 555 | 580 → 650 |

In the slow state, received frames arrived singly about 170 µs apart,
suggesting a loss of A-MPDU aggregation. The author suspected a failure
to handle protected ADDBA frames. The report includes no capture of that
exchange. A separate 5 GHz WPA2-only AP without MFPC showed no change.

## Other Android reports

- The [Pixel 4 XL field reports](XDA_FIELD_REPORTS.md) include asymmetric
  speeds and unaffected users. The posts contain no PMF measurements.
- [LineageOS issue 8865](https://gitlab.com/LineageOS/issues/android/-/issues/8865)
  covers a Sony Xperia XZ3 and OnePlus 6T on two routers. The reporter
  saw 25–50 Mbit/s on 5 GHz mixed WPA2/WPA3 with optional PMF and over
  200 on both WPA2 without PMF and WPA3 with required PMF. The summary
  gives no directional breakdown. Authentication mode also changed.
- The [unofficial Xperia XZ1 Compact (`lilac`) release notes](https://github.com/sunplex07/lineageos-lilac-releases/releases/tag/lineage-23.2-20261206-r2)
  report a transition-mode speed fix. A [related qcacld change](https://github.com/mirvora/android_kernel_sony_lilac/commit/150d35905cddf9f34b505d49385c4417c04b78a3)
  checks AP capability for optional PMF, adjusts the RSN element and
  also changes `csr_get_mc_mgmt_cipher()`. Neither source gives measured
  rates or a capture.

## WPA2 and PMF regressions on redbull

[Google's qcacld change](https://android.googlesource.com/kernel/msm-modules/qcacld/+/f8bf11125abeb93e7aaadb5f06f16482fea9fe1f)
checked both peers' MFPC bits when writing and sizing the group management
cipher suite. For peer cipher selection, station MFPC alone could suffice.
The subsequent AP check only ran when `MFPEnabled` was already true.

- [Issue 7584](https://gitlab.com/LineageOS/issues/android/-/issues/7584)
  reported about 25 Mbit/s both ways on `redfin`. LineageOS
  [reverted the change](https://review.lineageos.org/c/LineageOS/android_kernel_google_redbull/+/401142)
  on `lineage-21`, citing a WPA2-PSK regression.
- After the revert, [issue 7721](https://gitlab.com/LineageOS/issues/android/-/issues/7721)
  reported about 30 Mbit/s both ways on `bramble` with 5 GHz mixed mode
  or WPA2 with optional or required PMF. The reporter later clarified that
  WPA3-only worked. WPA2 without PMF also worked.
- The [proposal to reapply the change](https://review.lineageos.org/c/LineageOS/android_kernel_google_redbull/+/412447)
  on `lineage-22.1` was abandoned after a [reviewer reported another slowdown](https://review.lineageos.org/c/LineageOS/android_kernel_google_redbull/+/412447/comment/c3c786ae_8b9bcb2e/)
  on WPA2-PSK without PMF.

The
[coral patch](../patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff)
checks both peers for optional PMF at all three decisions and keeps the
explicit Required path. It leaves the profile flags unchanged.

### Pixel 5 (redfin) on LineageOS 23 and 24

[Issue 9480](https://gitlab.com/LineageOS/issues/android/-/issues/9480) reports
15–20 Mbps in both directions on 5 GHz with WPA2/WPA3 mixed mode. Open,
WPA2-only and WPA3-only networks worked normally. The report identifies
[kernel ca38b8545c8b](https://github.com/LineageOS/android_kernel_google_redbull/commit/ca38b8545c8bebe59a1229cd72e42d0b30c56378).
Its CSR cipher selection, RSN builder and LIM JOIN files are byte-identical
to those in [the LineageOS 24.0 snapshot](https://github.com/LineageOS/android_kernel_google_redbull/tree/ae74f4e0a70ef0d84d3b5f0cf130b06d1bc596c7/drivers/staging/qcacld-3.0).
Both use qcacld-3.0 5.2.05.22K.

I [compiled nine qcacld objects](scope/data/redbull-build.txt) using the LineageOS 24.0
[redbull_defconfig](https://github.com/LineageOS/android_kernel_google_redbull/blob/ae74f4e0a70ef0d84d3b5f0cf130b06d1bc596c7/arch/arm64/configs/redbull_defconfig#L541)
and AOSP Clang r547379. Kbuild enabled `WLAN_FEATURE_11W` and
`WLAN_CONV_CRYPTO_SUPPORTED` and left `WLAN_CONV_CRYPTO_IE_SUPPORT`
undefined. The preprocessed JOIN code selected the legacy branch.

- The default [CSR path](https://github.com/LineageOS/android_kernel_google_redbull/blob/ae74f4e0a70ef0d84d3b5f0cf130b06d1bc596c7/drivers/staging/qcacld-3.0/core/sme/src/csr/csr_api_roam.c#L15429-L15443)
  selects no management cipher when the request leaves PMF optional.
- The alternate [vdev path](https://github.com/LineageOS/android_kernel_google_redbull/blob/ae74f4e0a70ef0d84d3b5f0cf130b06d1bc596c7/drivers/staging/qcacld-3.0/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1185-L1222)
  still requires both MFPC and MFPR.

In a [host test](scope/data/redbull-join.csv), I compiled the extracted
CSR and LIM functions with Clang and mocked driver dependencies, including
a valid management cipher. I ran both settings of
`WLAN_CONV_CRYPTO_IE_SUPPORT` with a fresh session. With both peers at
`0x80` and a non-required request, both paths left `limRmfEnabled=0`.
The required control at `0xc0` set it to 1. The stock Pixel 5 driver matches the faulty
path. Its backport needs separate context from the coral patch.

## Qualcomm source history

[CR 2612342](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/commit/2d0aebada0f535d64fd7a1d45270ed3f0e640c92)
addressed reconnect failures by allowing the join path to enable protection
without the PMF Required bit.
[CR 2677988](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/commit/1e668c3ba6d5930afb1746ce0c20e7a9ef63dd50)
addressed association rejections by checking both peers' capabilities
before advertising PMF. Both changes use virtual device (vdev) crypto
state. Neither reports a throughput test or directly patches coral's
legacy cipher selection.

Two later CodeLinaro tags retain the legacy `MFPEnabled` check for peer
cipher selection, group management cipher encoding and RSN element length.

| Driver | Qualcomm tag | Source |
|---|---|---|
| [5.2.03.33D](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/0142ff53b46db4eefee9304fd9b1743defc40a6c/core/mac/inc/qwlan_version.h#L38) | `LA.UM.8.1.r1-17800-sm8150.0` | [Peer cipher](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/0142ff53b46db4eefee9304fd9b1743defc40a6c/core/sme/src/csr/csr_api_roam.c#L16606-16615) · [RSN element](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/0142ff53b46db4eefee9304fd9b1743defc40a6c/core/sme/src/csr/csr_util.c#L4229-4261) |
| [5.2.03.33S](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/400330f54e7577e3592d21a56dd04c1b6e0fab05/core/mac/inc/qwlan_version.h#L38) | `LA.UM.9.1.c11-56900-SMxxx0.QSSI13.0` | [Peer cipher](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/400330f54e7577e3592d21a56dd04c1b6e0fab05/core/sme/src/csr/csr_api_roam.c#L16643-16652) · [RSN element](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/400330f54e7577e3592d21a56dd04c1b6e0fab05/core/sme/src/csr/csr_util.c#L4230-4262) |

### Motorola nio

Motorola’s early [Edge S source](https://github.com/MotorolaMobilityLLC/vendor-qcom-opensource-wlan-qcacld-3.0/blob/d60c6fd87dda3dcf915bd46d938c219f2cbc3442/core/sme/src/csr/csr_util.c#L2908-L2934)
(`5.2.022.4U`) checks both peers. The [g100 snapshot](https://github.com/MotorolaMobilityLLC/vendor-qcom-opensource-wlan-qcacld-3.0/blob/62024ef07ce70b05b6a05df0e475f0c56dd9cd5b/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1436-L1438)
(`5.2.022.6P`), [LineageOS 18.1](https://github.com/LineageOS/android_kernel_motorola_sm8250/blob/8cb94177737980ee10df73d145a4e2b7f6c21c9f/drivers/staging/qcacld-3.0/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1437-L1439)
(`5.2.022.7R`) and [LineageOS 24.0](https://github.com/LineageOS/android_kernel_motorola_sm8250/blob/51bedf5f3ced41940462c10ac087024e314f6f58/drivers/staging/qcacld-3.0/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1161-L1191)
(`5.2.022.12B`) also use the vdev path. These are source checks.
No nio device was tested.

## Other SoCs

All four tags below still set `MFPEnabled` from a Required request. The
join path determines whether that flag matters for optional PMF.

- **SDM845 and SDM710** check `MFPEnabled` for the peer cipher and for
  writing and sizing the group management cipher suite. The join handler
  derives `limRmfEnabled` from `MgmtEncryptionType`, as on coral.
- **Lahaina (SM8350)** builds the RSN element using both peers' MFPC bits
  to set vdev state. The join handler checks that state and a management
  cipher without requiring MFPR. This matches the
  [SM8350 review](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169/comment/d9089752_779a0003/)
  finding that a backport would span several changes.

| Driver | Qualcomm tag | Source |
|---|---|---|
| [5.2.03.31L](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/6dea46ea91648ea934715fcf5e788d4640d6881c/core/mac/inc/qwlan_version.h#L38) | `LA.UM.8.3.r1-08800-sdm845.0` | [Connect](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/6dea46ea91648ea934715fcf5e788d4640d6881c/core/hdd/src/wlan_hdd_cfg80211.c#L21140) · [RSN](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/6dea46ea91648ea934715fcf5e788d4640d6881c/core/sme/src/csr/csr_util.c#L4229-4261) · [Peer cipher](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/6dea46ea91648ea934715fcf5e788d4640d6881c/core/sme/src/csr/csr_api_roam.c#L16806-16815) · [Join](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/6dea46ea91648ea934715fcf5e788d4640d6881c/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1433-1439) |
| [5.2.03.33L](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/a4b76ec50dfd579da59410f21e6c1816442874dd/core/mac/inc/qwlan_version.h#L38) | `LA.UM.8.8.r1-09500-SDM710.0` | [Connect](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/a4b76ec50dfd579da59410f21e6c1816442874dd/core/hdd/src/wlan_hdd_cfg80211.c#L21143) · [RSN](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/a4b76ec50dfd579da59410f21e6c1816442874dd/core/sme/src/csr/csr_util.c#L4229-4261) · [Peer cipher](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/a4b76ec50dfd579da59410f21e6c1816442874dd/core/sme/src/csr/csr_api_roam.c#L16606-16615) · [Join](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/a4b76ec50dfd579da59410f21e6c1816442874dd/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1433-1439) |
| [2.0.8.7B](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/2397e8326a9d73beef00d41480938312cc880dd1/core/mac/inc/qwlan_version.h#L38) | `LA.UM.9.14.r1-12600-LAHAINA.0` | [Connect](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/2397e8326a9d73beef00d41480938312cc880dd1/core/hdd/src/wlan_hdd_cfg80211.c#L20342) · [RSN](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/2397e8326a9d73beef00d41480938312cc880dd1/core/sme/src/csr/csr_util.c#L2882-2895) · [vdev check](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/2397e8326a9d73beef00d41480938312cc880dd1/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1145-1157) · [Join](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/2397e8326a9d73beef00d41480938312cc880dd1/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1413-1414) |
| [2.0.8.35G](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/9deb3ed0ef3bae73a7a5d323955bbb2bd06a5362/core/mac/inc/qwlan_version.h#L38) | `LA.UM.9.14.r1-26700-LAHAINA.QSSI16.0` | [Connect](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/9deb3ed0ef3bae73a7a5d323955bbb2bd06a5362/core/hdd/src/wlan_hdd_cfg80211.c#L21625) · [RSN](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/9deb3ed0ef3bae73a7a5d323955bbb2bd06a5362/core/sme/src/csr/csr_util.c#L2612-2624) · [vdev check](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/9deb3ed0ef3bae73a7a5d323955bbb2bd06a5362/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1178-1190) · [Join](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/blob/9deb3ed0ef3bae73a7a5d323955bbb2bd06a5362/core/mac/src/pe/lim/lim_process_sme_req_messages.c#L1586-1587) |

This sample covers the linked source revisions only. Check which path the
target kernel uses and test its own build with PMF disabled, optional and
required.

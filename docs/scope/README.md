# Optional PMF source index

[Search devices, kernels and Qualcomm tags](https://noahhhi.github.io/coral-wifi-pmf-fix/scope/) · [Read the Pixel 4 XL report](https://noahhhi.github.io/coral-wifi-pmf-fix/optional-pmf.html) · [Run the checks locally](../../tools/pmf/)

Snapshot of 22 December 2026. The tables cover 380 LineageOS build targets and 7,456 Qualcomm tags. Several tags can refer to the same source commit. A legacy match identifies a candidate for device testing.

| Question | Source tables |
|---|---|
| Which device uses this kernel? | [380 targets](data/lineage-devices.csv) · [134 kernel branches](data/lineage-branches.csv) |
| Which branches should be tested first? | [27 candidates](data/priority.csv) · [Six code groups](data/six-groups.csv) · [Build configuration evidence](data/build-evidence.csv) |
| Which driver revision did Qualcomm ship? | [Ranges](data/qualcomm-families.csv) · [Versions](data/qualcomm-versions.csv) · [LA.UM lines](data/la-um.csv) |
| What changed upstream? | [Release markers](data/milestones.csv) · [Tags](data/qualcomm-tags.csv) · [Distinct commits](data/qualcomm-commits.csv) |
| What was tested? | [Pixel firmware runs](data/pixel-runs.csv) · [Host function checks](data/host-tests.csv) · [Pixel 5 JOIN checks](data/redbull-join.csv) |

Sources include the [LineageOS build list](https://github.com/LineageOS/hudson/blob/f4a0b510fdd526ce0e251a1783d68b7b67a4108c/lineage-build-targets), [device metadata](https://github.com/LineageOS/lineage_wiki/tree/ad1e73eba4c7d32e6ebb58215acf375069549f78/_data/devices) and [Qualcomm's qcacld-3.0 tags](https://git.codelinaro.org/clo/la/platform/vendor/qcom-opensource/wlan/qcacld-3.0/-/tags). The branch table links to the checked revisions. The version string alone cannot identify a backport.

29 branches initially matched. Two were excluded after checking build settings. Google marlin selects qcacld-2.0 and the sampled LG MSM8996 build selects Broadcom. Four more branches covering nine targets need separate review. The Pixel 5 build selects the legacy check. See the [build and host checks](../PMF_RELATED_CASES.md#pixel-5-redfin-on-lineageos-23-and-24). The scanner and patch process are documented [here](../../tools/pmf/).

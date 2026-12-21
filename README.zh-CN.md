# Pixel 4 XL 可选 PMF 掉速修复

[英文修复说明](https://noahhhi.github.io/coral-wifi-pmf-fix/optional-pmf.html) · [Diff +5 −6](https://noahhhi.github.io/coral-wifi-pmf-fix/diff.html) · [已合入 LineageOS 24.0](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169) · [English](README.md)

可选 PMF 下，即使双方都声明 MFPC，旧驱动仍可能漏设 `MgmtEncryptionType`。
修复在 `csr_set_mgmt_enc_type()` 检查双方能力，`csr_construct_rsn_ie()` 写入 BIP 套件和计算长度时也使用同一条件。

```diff
- if (profile->MFPEnabled)
+ if (profile->MFPEnabled ||
+     (profile->MFPCapable && csr_is_mfpc_capable(&ies->RSN)))
```

首组 5 GHz 对照中，下载中位数从原版 **14.4 Mbps** 恢复至 **606.1 Mbps**。
接收 MPDU 与 A-MPDU 计数增量比从 1.00 升至 20.73。
[实测数据](docs/PMF_THROUGHPUT.md) · [同类案例](docs/PMF_RELATED_CASES.md)

Magisk 包 `v1.2.0-rc2` 支持以下三个内核，安装前请核对 `uname -r`。

| LineageOS | 内核版本 | 验证范围 |
|---|---|---|
| 24.0（Android 17） | `4.14.357-openela-g93beaa9a9117` | rc2 已在 coral 上启动并完成实体热点测试 |
| 24.0（Android 17） | `4.14.357-openela-g28f9290ae067` | rc2 仅完成主机编译与 ABI 检查 |
| 23.2 | `4.14.357-openela-g9a2ea17c379a` | 沿用 v1.1 已实测的驱动 |

新版沿用模块 ID `coral_wifi_pmf_driver_fix`，可从 rc1 原位升级。
系统更新更换内核或原厂 WLAN 驱动后，请在 Android 启动完成后通过 Magisk
重新安装匹配的 ZIP，确保重新保存原厂回退副本。只打开旧模块的开关无法更新副本。
详见 [Android 17 构建和验证记录](docs/ANDROID17.md)。

<details>
<summary>早期测试与历史版本</summary>

在 `g93beaa9a9117` 上，Pixel 4 XL 已通过 Windows 实体热点的双频测试，
覆盖 WPA2、WPA3 和过渡模式下的 PSK、SAE。5 GHz 过渡热点广播可选 PMF，
手机使用 PSK 时三轮局域网下行中位数为 382.05 Mbit/s，上行为 443.38 Mbit/s。
部分外网连通性检查超时。详见[每轮测速数据](docs/evidence/android17-rc2-hotspot.csv)
和[重连及联网记录](docs/evidence/android17-rc2-hotspot-checks.txt)。

## LineageOS 23.2 历史测试

已复现的问题是：同一手机、BSSID 和局域网端点下，optional PMF
开/关/开的三段吞吐为 `27.03 / 216.51 / 25.50 Mbit/s`。修复只统一
三个驱动判定：PMF 明确 required，或 station 与 AP 同时发布
MFPC 时，使用一致的管理帧加密、BIP 和 RSN IE 长度状态。

修复保留 PMF Required 行为，不改动漫游卸载配置。主机发起的重新关联
也会经过这段代码，漫游场景仍待实测。

实机回归包括：

- optional PMF (`MFPC=1, MFPR=0`): `240.35 / 210.36 / 259.91 Mbit/s`；
- 传统 WPA2 (`MFPC=0, MFPR=0`): `192.45 / 302.86 / 290.06 Mbit/s`；
- WPA3-SAE Required (`MFPC=1, MFPR=1`):
  `341.361 / 401.801 / 418.404 Mbit/s`。

Fast.com 修复后截图显示 710 Mbit/s，但它只是直观补充，不代替同
端点 A-B-A 和物理 `MFPR=1` beacon 的因果证据。

v1.1 候选版还通过了 Windows 有线上游、WPA3-only SoftAP 实机验证。
Magisk profile 从 coral 到 Windows 的三轮四流 TCP 为
`484.5 / 488.0 / 487.1 Mbit/s`，全部 0 重传；精确 `d5e735b3`
LineageOS DSU 的局域网为 `476.0 / 499.1 / 460.6 Mbit/s`，官方
3 轮 x 8 流 IPv4 公网回归线为
`220.994 / 293.040 / 269.815 Mbit/s`。每次新鲜信标闸门均为
`MFPC=1, MFPR=1`。

[公开证据总索引](docs/evidence/README.md) 已把 Fast.com 截图、同端点
A-B-A、脱敏本地脚本输出、物理 `MFPR=1` beacon、XDA 反馈、反例、源码
补丁和 Release 逐项互链。不同传输协议的结果不会被当作横向性能排名。

</details>

## 安装与兼容性

模块面向 Pixel 4 XL (`coral`)，自 v1.1 起不再用机型代号、
ROM 名称/版本或 Android Build ID 作为安装闸门。某个 profile 的精确
`uname -r` 一致后，同一内核版本就可以继续安装和使用该载荷；
真正替换驱动前还会确认 vendor、手机本地捕获的 stock 和补丁载荷
的 vermagic 一致，核对补丁载荷哈希，并在加载后核对 GNU Build ID。
reference vendor SHA-256 只记录已验证的 coral 基线，不同时只警告，
不阻止安装或加载。

每套配置只分发已打补丁的 `wlan.pmf.ko` 和对应参数，不携带原厂
`wlan.stock.ko`。必须在 Android 已启动时由 Magisk 安装；安装器会从
当前手机只读 vendor 路径捕获、校验并保存 stock 回退副本，不会
写入 vendor 分区。补丁载荷加载失败时，会先尝试手机本地捕获的
stock，再尝试当前 vendor 对象。

安装前请阅读
[INSTALL.md](docs/INSTALL.md) 和 [ROLLBACK.md](docs/ROLLBACK.md)。

源码修复只有 qcacld 3.0 的三处条件修改；其他使用相似 qcacld
树的机型维护者可以自行审核、适配并为本机内核编译。这种源码
可迁移性不代表 coral 预编译 `wlan.ko` 是通用二进制文件。

[LineageOS Gerrit 523169](https://review.lineageos.org/c/LineageOS/android_kernel_google_msm-4.14/+/523169) 已合入主线。补丁以 `lineage-24.0`
的 `ac0306ac85b1` 为基线。已在 Pixel 4 XL 临时启动编译出的内核，
加载同一次构建的 WLAN 驱动，并通过系统读取两者的 Build ID。
详见[主线内核实测记录](docs/LINEAGE24_KERNEL_TEST.md)。
原来的 rc2 模块适配 `93beaa9a9117` 等三个内核，测试用的主线驱动不在 ZIP 中。

历史 LineageOS 23.2 基线 `d5e735b3` 已通过独立内核、LineageOS 产品 `m kernel`、
完整产品构建和四分区 DSU 的构建/AVB/压缩包完整性检查。
该新内核/`wlan.ko` 组合和 DSU 已在 coral 上以 single-boot
方式完成实机启动；内核、vendor WLAN 哈希/vermagic、加载 Build ID、
WPA3-SAE Required、局域网、三次重连、2.4 GHz 和严格公网闸门均通过。

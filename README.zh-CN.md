# Pixel 4 XL optional-PMF Wi-Fi 修复

这是 Google Pixel 4 XL (`coral`) 在 LineageOS 23.2 上的 qcacld 3.0
optional-PMF 最小修复与 Magisk 预览模块。

已复现的问题是：同一手机、BSSID 和局域网端点下，optional PMF
开/关/开的三段吞吐为 `27.03 / 216.51 / 25.50 Mbit/s`。修复只统一
三个驱动判定：PMF 明确 required，或 station 与 AP 同时发布
MFPC 时，使用一致的管理帧加密、BIP 和 RSN IE 长度状态。

修复不会关闭 PMF，不会削弱 PMF Required，不包含 SSID 白名单，
也不改动漫游/RSO 状态。

实机回归包括：

- optional PMF (`MFPC=1, MFPR=0`): `240.35 / 210.36 / 259.91 Mbit/s`；
- 传统 WPA2 (`MFPC=0, MFPR=0`): `192.45 / 302.86 / 290.06 Mbit/s`；
- WPA3-SAE Required (`MFPC=1, MFPR=1`):
  `341.361 / 401.801 / 418.404 Mbit/s`。

Fast.com 修复后截图显示 710 Mbit/s，但它只是直观补充，不代替同
端点 A-B-A 和物理 `MFPR=1` beacon 的因果证据。

[公开证据总索引](docs/evidence/README.md) 已把 Fast.com 截图、同端点
A-B-A、脱敏本地脚本输出、物理 `MFPR=1` beacon、XDA 反馈、反例、源码
补丁和 Release 逐项互链。不同传输协议的结果不会被当作横向性能排名。

公开模块是 Magisk 技术预览版，会严格校验设备、内核 release、原厂
`wlan.ko` 哈希、载荷哈希和 vermagic；任一不匹配都会 fail closed。
安装前请阅读 [INSTALL.md](docs/INSTALL.md) 和
[ROLLBACK.md](docs/ROLLBACK.md)。

HDR/SDR 混合显示改造不会合并到本仓库或同一 Release：它涉及
framework、SurfaceFlinger、HWC、内核/DTBO 与面板标定，风险和兼容
门槛与 Wi-Fi 驱动修复完全不同。

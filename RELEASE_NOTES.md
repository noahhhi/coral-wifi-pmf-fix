# v1.2.0-rc2

The Pixel 4 XL Magisk candidate adds LineageOS 24.0 / Android 17 kernels
`4.14.357-openela-g93beaa9a9117` and `4.14.357-openela-g28f9290ae067`.
It retains LineageOS 23.2 kernel `4.14.357-openela-g9a2ea17c379a`.
Each profile uses the same three qcacld changes.

- **December Android 17** (`g93beaa9a9117`) passed the rc2 boot checks and
  eight physical hotspot combinations across 2.4 and 5 GHz. On the 5 GHz
  WPA2/WPA3 transition hotspot with PSK and optional PMF, median LAN throughput
  was 382.05 Mbit/s down and 443.38 Mbit/s up.
- **Earlier Android 17** (`g28f9290ae067`) passed host build and ABI checks
  only for rc2. The **LineageOS 23.2** driver retains its v1.1 device coverage.
- Some independent HTTPS checks timed out, including on the original
  network. Four of six Wi-Fi toggles selected the original saved network
  first. Explicitly selecting the test hotspot then succeeded each time.
  See the [Android 17 test report](docs/ANDROID17.md) and
  [per-round data](docs/evidence/android17-rc2-hotspot.csv).

Install the ZIP in booted Android to replace an earlier preview or rc1.
Magisk captures the current vendor driver for rollback. After a kernel
change, reinstall a compatible ZIP even if the old installation still appears
in Magisk. Verify the ZIP against `SHA256SUMS` and keep a working recovery
path. See [installation](docs/INSTALL.md) and [rollback](docs/ROLLBACK.md).

# Historical release v1.1.0-preview1

Technical preview of the Pixel 4 XL (`coral`) LineageOS 23.2 optional-PMF
qcacld fix.

## What is fixed

The old driver used required-only `MFPEnabled` state in three places even when
supplicant and the AP had negotiated optional PMF. The patch uses a consistent
condition for peer management encryption, BIP group-management cipher encoding
and RSN IE length.

## Validation

- Same-LAN stock-driver optional-PMF on/off/on:
  `27.03 / 216.51 / 25.50 Mbit/s`.
- Patched optional PMF: `240.35 / 210.36 / 259.91 Mbit/s`.
- Patched legacy non-MFPC WPA2: `192.45 / 302.86 / 290.06 Mbit/s`.
- Patched physical WPA3-SAE PMF Required:
  `341.361 / 401.801 / 418.404 Mbit/s`.
- Fresh associated beacon reported `MFP-required MFP-capable (0x00cc)`.
- Observed 802.11ac link rate reached 866 Mbit/s; a separate Fast.com run
  reached 710 Mbit/s.
- Windows WPA3-only SoftAP, Magisk profile, four-stream 5 GHz TCP:
  `484.5 / 488.0 / 487.1 Mbit/s` with zero retransmits.
- Exact `d5e735b3` LineageOS DSU, four-stream 5 GHz TCP:
  `476.0 / 499.1 / 460.6 Mbit/s` with zero retransmits.
- Exact DSU official IPv4 WAN regression floor, 3 rounds x 8 streams:
  `220.994 / 293.040 / 269.815 Mbit/s`; stable BSSID/MFPR/network path,
  Thermal Status 0 and no new WLAN critical line.
- Exact DSU Wi-Fi reconnect plus fresh MFPR gate: 3/3; Magisk and DSU 2.4 GHz
  WPA3-SAE Required gates also passed.

Different rows use different transports; see the test matrix before comparing
them.

The [public evidence index](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/v1.1.0-preview1/docs/evidence/README.md)
hyperlinks each numeric result to its sanitized measurement excerpt or
explicitly labelled archived summary, and also connects the Fast.com
screenshots, physical beacon, XDA field reports and counterevidence. See the
[test matrix](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/v1.1.0-preview1/docs/TEST_MATRIX.md)
for the interpretation rules.

The privacy-sanitized
[Windows runtime summary](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/v1.1.0-preview1/docs/evidence/windows-softap-v1.1-runtime-summary.txt)
records the v1.1 Magisk and exact-DSU results without network credentials or
client identifiers.

## Compatibility

The ZIP is Magisk-only and intended for Pixel 4 XL (`coral`). Its prebuilt
payload has been tested only on coral with the kernel release named by the
included profile; it is not a universal qcacld binary.

v1.1 has no device-codename, ROM-name/version or Android Build-ID gate. A
profile can be selected when exact `uname -r` matches, so the same kernel build
can install and use the payload without a marketing-device whitelist. Hard
activation checks still require the vendor, captured-stock and patched objects
to share the expected vermagic, the patched object to match its published
SHA-256, and the loaded module to match its expected GNU Build ID. The
reference vendor SHA-256 identifies the tested coral baseline and generates a
warning when different; it does not block installation or loading.

## Stock fallback and upgrade

The v1.1 ZIP distributes only the patched `wlan.pmf.ko`. It does not contain a
stock module. Install it from Magisk while Android is booted: the installer
copies the current vendor `wlan.ko` into Magisk's private module directory,
verifies the source and copy, and atomically commits that device-local fallback
without writing the vendor partition.

If patched loading fails, early boot first tries the captured stock object and
then the current vendor path. The pending-boot guard remains in place. v1.1
also retains the v1.0 internal module ID, so it upgrades v1.0 in place instead
of leaving two Wi-Fi replacement modules active. The v1.0 Release and assets
remain immutable historical material.

## Source portability

The functional fix is a three-hunk qcacld 3.0 source change. Maintainers of
other devices with sufficiently similar qcacld trees can review, adapt and
compile it for their own kernel. Source-level portability does not make this
coral-tested prebuilt `wlan.ko` portable to arbitrary devices.

Do not force the prebuilt payload past its hard compatibility gates. KernelSU,
APatch and recovery-mode installation are not claimed. Read the install and
rollback documents first.

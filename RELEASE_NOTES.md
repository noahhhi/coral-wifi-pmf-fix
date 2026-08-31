# v1.0.0-preview1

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

Different rows use different transports; see the test matrix before comparing
them.

The [public evidence index](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a25817e6cb4b6138db5028868dce72be8a9b680c/docs/evidence/README.md)
hyperlinks each numeric result to its sanitized measurement excerpt or
explicitly labelled archived summary, and also connects the Fast.com
screenshots, physical beacon, XDA field reports and counterevidence. See the
[test matrix](https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a25817e6cb4b6138db5028868dce72be8a9b680c/docs/TEST_MATRIX.md)
for the interpretation rules.

## Compatibility

The ZIP is Magisk-only and intentionally fail-closed. It will activate only on
`coral` with the exact tested kernel release, vendor `wlan.ko` SHA-256 and
payload/vermagic identity. It does not claim compatibility with arbitrary
LineageOS builds, KernelSU or APatch.

Do not flash this ZIP to another device or force it past the compatibility
gate. Read the install and rollback documents first.

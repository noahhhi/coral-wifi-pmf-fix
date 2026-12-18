# Changelog

## v1.2.0-rc2 - 2026-12-19

- Add Android 17 profiles for `g93beaa9a9117` and `g28f9290ae067` alongside
  the original `g9a2ea17c379a` payload. All use the existing qcacld patch.
- Skip unrelated kernel releases before reading driver files. Keep the
  module ID and capture a fresh stock fallback on upgrade.
- Stop before unloading stock if the pending marker cannot be persisted.
- Add host tests for profile selection and rollback, plus a stock vs patched
  ELF and symbol CRC check. See [Android 17 validation](docs/ANDROID17.md).

## v1.1.0-preview1 - 2026-08-31

- Keep the Pixel 4 XL (`coral`) release scope while removing device-codename,
  ROM-name/version and Android Build-ID gates.
- Allow a profile to be selected by exact `uname -r`; retain hard vermagic,
  patched-payload hash and loaded GNU Build-ID checks. Treat the reference
  vendor hash as a tested-baseline warning instead of a load blocker.
- Stop distributing `wlan.stock.ko`. Capture and verify the current vendor
  object locally during booted-Android Magisk installation.
- Add device-captured-stock and current-vendor same-boot fallback plus the
  existing next-boot pending guard.
- Preserve the v1.0 internal module ID for a safe in-place upgrade.
- Clarify that other qcacld devices may adapt and compile the three-hunk source
  patch, while the coral-tested prebuilt payload is not a universal binary.
- Rebuild the exact `d5e735b3` LineageOS candidate through the standalone
  kernel, `lineage_coral-userdebug` product kernel and complete product paths;
  package and statically verify a matching four-partition DSU.
- Boot that exact kernel/module pair as a single-boot DSU on coral; verify its
  hash/vermagic/loaded-Build-ID gates, physical MFPR1 association, local
  bidirectional throughput, three reconnects, 2.4 GHz coverage and the
  official three-round IPv4 WAN regression floor.
- Retain v1.0.0-preview1 and its original artifacts as immutable history.

## v1.0.0-preview1 - 2026-08-31

- Publish the three-hunk optional-PMF qcacld fix.
- Publish a Magisk-only, fail-closed module for the exact tested
  kernel/vendor-module identity.
- Include stock fallback, same-boot recovery and next-boot pending guard.
- Document optional, legacy non-MFPC and physical PMF Required tests.
- Document independent XDA field symptoms without presenting them as PMF
  causation.

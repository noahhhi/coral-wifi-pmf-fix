# Security policy

## Supported artifact

Only the newest GitHub Release is supported. The prebuilt preview payload is
tested and supported on Pixel 4 XL (`coral`) with the kernel release named by
its profile. The immutable v1.0 Release remains available as historical
material but is not the supported artifact.

## Reporting

Open a GitHub issue for non-sensitive compatibility or rollback problems. Do
not attach Wi-Fi passwords, full supplicant configuration, unredacted BSSID or
SSID inventories, device serials, private IP topology, or account data.

For a sensitive issue, use GitHub's private vulnerability reporting feature if
it is enabled for the repository.

## Safety model

The installer has no device-codename, ROM-name/version or Android Build-ID gate. An
exact `uname -r` match allows the same kernel build to select a profile. Hard
activation gates still require compatible vendor, captured-stock and patched
vermagic, the expected patched payload hash, and the expected loaded GNU Build
ID. The reference vendor hash records the verified coral baseline and is a
warning rather than a blocker.

The Release ZIP does not distribute a stock driver. Its booted-Android
installer copies and verifies the current vendor object inside Magisk's private
module directory before changing module state. If patched loading fails, the
module tries that device-local copy and then the current vendor path. It also
disables itself after a boot whose pending marker was not cleared.

These safeguards reduce risk but cannot make an out-of-tree kernel module a
universal binary. Keep a known-good Magisk recovery method before installation.

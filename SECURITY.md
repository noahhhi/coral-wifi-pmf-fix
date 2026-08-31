# Security policy

## Supported artifact

Only the newest GitHub Release is supported. Preview releases are deliberately
restricted to the exact device/kernel/vendor-module identity encoded in the
module.

## Reporting

Open a GitHub issue for non-sensitive compatibility or rollback problems. Do
not attach Wi-Fi passwords, full supplicant configuration, unredacted BSSID or
SSID inventories, device serials, private IP topology, or account data.

For a sensitive issue, use GitHub's private vulnerability reporting feature if
it is enabled for the repository.

## Safety model

The module fails closed on an identity mismatch, includes the exact stock
driver as a fallback, and disables itself after a boot whose pending marker was
not cleared. These safeguards reduce risk but cannot make an out-of-tree kernel
module universally compatible. Keep a known-good Magisk recovery method before
installation.

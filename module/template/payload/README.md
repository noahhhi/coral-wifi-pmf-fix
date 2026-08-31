# Payload directory

The repository does not track kernel-module binaries. The release packaging
script requires the exact patched and stock objects as explicit inputs,
verifies their SHA-256 values, and stages them as `wlan.pmf.ko` and
`wlan.stock.ko` in the Magisk ZIP.

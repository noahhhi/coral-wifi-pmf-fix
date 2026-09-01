# Install the Magisk preview

## Read first

This ZIP replaces a loaded kernel Wi-Fi module during early boot. A wrong
kernel-module ABI can prevent Wi-Fi from starting and may affect boot. The
prebuilt payload is tested on Pixel 4 XL (`coral`) with the kernel release
named by its profile; it is not a universal qcacld binary.

The v1.1 installer has no device-codename, ROM-name/version or Android
Build-ID gate. It can select a profile on the same exact `uname -r`, but it
does not rely on that string alone: vendor, captured-stock and patched
vermagic must agree, the patched payload SHA-256 must match the profile, and
the loaded payload's GNU Build ID must match. The reference vendor SHA-256 is
the verified coral baseline and is reported as a warning when different; it
does not block installation or loading.

Before installation:

- use the preview only on Pixel 4 XL unless you have independently established
  that the profile's prebuilt payload is binary-compatible;
- keep a working ADB/root or Magisk safe-mode recovery path;
- verify the downloaded ZIP against the Release `SHA256SUMS`;
- do not modify the ZIP to bypass its hard compatibility checks;
- do not install it alongside another module that replaces `wlan.ko`.

Only Magisk is tested. KernelSU and APatch are outside this release. Install
only from Magisk while Android is fully booted; recovery installation is
deliberately unsupported because the installer must safely capture the current
vendor module.

## Install or upgrade

1. Download `coral-wifi-pmf-fix-v1.1.0-preview1.zip` and `SHA256SUMS` from the
   matching GitHub Release.
2. Verify the checksum locally.
3. In the booted Android system, open Magisk and choose
   **Modules > Install from storage**, then select the ZIP.
4. Read the installer output. It must select exactly one profile, report the
   current vendor path and confirm that the device-local stock fallback was
   captured.
5. Perform a normal Android restart. Do not power off merely for this module.
6. Wait for Android to report boot completion, then inspect:

   ```sh
   su -c 'cat /data/adb/coral_wifi_pmf_driver_fix_state/last-boot.log'
   su -c 'cat /data/adb/coral_wifi_pmf_driver_fix_state/active'
   su -c 'cat /data/adb/coral_wifi_pmf_driver_fix_state/boot-success'
   ```

The log must show the hard compatibility matches, `patched_loaded` and
`boot_success pending_cleared`. A reference vendor hash difference may appear
as a warning and is not a failure. A hard-gate mismatch leaves the vendor
driver loaded and either aborts the staged install or creates the module's
`disable` marker before replacement.

The ZIP never contains `wlan.stock.ko`. During installation, the module copies
the current read-only vendor object to its private Magisk directory, verifies
the source and copy, and atomically commits the copy as its fallback. It does
not modify the system or vendor partition.

v1.1 deliberately retains the v1.0 internal ID
`coral_wifi_pmf_driver_fix`. Installing it over v1.0 is an in-place Magisk
upgrade; do not install a renamed duplicate beside it. The immutable v1.0
Release remains available only as historical material.

## Validate

Record the associated BSSID's actual MFPC/MFPR state, band/channel width, RSSI,
PHY rate and a same-LAN throughput endpoint. Do not infer PMF Required from a
router UI label alone; confirm a fresh beacon advertises MFPR.

Never put Wi-Fi credentials in an issue, command transcript or test artifact.

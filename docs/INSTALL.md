# Install the Magisk preview

## Read first

This ZIP replaces a loaded kernel Wi-Fi module during early boot. A wrong
kernel-module ABI can prevent Wi-Fi from starting and may affect boot. The
module is therefore restricted to one exact tested identity and is not a
general Pixel 4 XL binary.

Before installation:

- confirm the device is Pixel 4 XL (`coral`);
- keep a working ADB/root or Magisk safe-mode recovery path;
- verify the downloaded ZIP against the Release `SHA256SUMS`;
- do not modify the ZIP to bypass its compatibility checks;
- do not install it alongside another module that replaces `wlan.ko`.

Only Magisk is tested. KernelSU and APatch are outside this release.

## Install

1. Download `coral-wifi-pmf-fix-v1.0.0-preview1.zip` and `SHA256SUMS` from the
   matching GitHub Release.
2. Verify the checksum locally.
3. In Magisk, choose **Modules > Install from storage** and select the ZIP.
4. Read the installer output. The actual binary gates run again at early boot.
5. Leave Wi-Fi enabled for the first boot validation, then perform a normal
   Android restart. Do not power off merely for this module.
6. After Android is fully booted, inspect:

   ```sh
   su -c 'cat /data/adb/coral_wifi_pmf_driver_fix_state/last-boot.log'
   su -c 'cat /data/adb/coral_wifi_pmf_driver_fix_state/active'
   su -c 'cat /data/adb/coral_wifi_pmf_driver_fix_state/boot-success'
   ```

The log must show all compatibility matches, `patched_loaded` and
`boot_success pending_cleared`. A compatibility mismatch creates the module's
`disable` marker and leaves the stock Wi-Fi driver loaded.

## Validate

Record the associated BSSID's actual MFPC/MFPR state, band/channel width, RSSI,
PHY rate and a same-LAN throughput endpoint. Do not infer PMF Required from a
router UI label alone; confirm a fresh beacon advertises MFPR.

Never put Wi-Fi credentials in an issue, command transcript or test artifact.

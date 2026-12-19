# Rollback

## Normal rollback

1. In Magisk, disable or remove **Pixel 4 XL Optional PMF Driver Fix**.
2. Perform a normal Android restart.
3. Confirm the vendor `wlan.ko` loaded and Wi-Fi works.

Removing the module also deletes its state directory. No system or vendor
partition is modified. All versions use the same internal ID and state path,
so the procedure is identical after an in-place upgrade.

## If Android boots but the UI is unavailable

When ADB and root are available, create the exact module disable marker:

```sh
adb shell su -c 'touch /data/adb/modules/coral_wifi_pmf_driver_fix/disable'
adb reboot
```

Use a normal Android restart. Do not enter an unrelated boot slot or erase
data.

## Automatic safeguards

- A hard profile mismatch disables the module before unloading the vendor
  Wi-Fi driver. A reference vendor SHA-256 difference is a warning, not a hard
  mismatch.
- The Release ZIP does not contain a stock driver. The booted-Android installer
  captures the current vendor object into the private Magisk module directory,
  verifies it and uses that device-local copy for first fallback.
- If patched `insmod` fails after the vendor object is unloaded, the script
  tries the captured stock object, then the current vendor path.
- If the loaded GNU Build ID differs, the script attempts to unload the
  unexpected object before restoring stock. If removal or recovery fails,
  it retains the pending marker and attempts to disable the module. Restart
  normally with the module disabled to return to the vendor driver.
- Before replacement, the module writes a pending marker. The service clears it
  only after Android reports boot complete and the loaded `wlan` GNU Build ID
  matches the profile. `wlan0` must exist; when Android's Wi-Fi setting is on,
  the supplicant must also be running.
- If the pending marker survives into the next boot, the module disables itself
  before another replacement attempt.

These are recovery aids, not a substitute for an external Magisk recovery
path.

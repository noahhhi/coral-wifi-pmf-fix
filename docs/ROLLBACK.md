# Rollback

## Normal rollback

1. In Magisk, disable or remove **Pixel 4 XL Optional PMF Driver Fix**.
2. Perform a normal Android restart.
3. Confirm the stock vendor `wlan.ko` loaded and Wi-Fi works.

Removing the module also deletes its state directory. No system or vendor
partition is modified.

## If Android boots but the UI is unavailable

When ADB and root are available, create the exact module disable marker:

```sh
adb shell su -c 'touch /data/adb/modules/coral_wifi_pmf_driver_fix/disable'
adb reboot
```

Use a normal Android restart. Do not enter an unrelated boot slot or erase
data.

## Automatic safeguards

- A compatibility mismatch disables the module before unloading stock Wi-Fi.
- If patched `insmod` fails after stock unload, the script tries the included
  exact stock object, then `/vendor/lib/modules/wlan.ko`.
- Before replacement, the module writes a pending marker. The service clears it
  only after Android reports boot complete and the Wi-Fi stack is present. If
  the marker survives into the next boot, the module disables itself before
  another replacement attempt.

These are recovery aids, not a substitute for an external Magisk recovery
path.

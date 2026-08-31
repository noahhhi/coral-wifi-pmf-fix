#!/system/bin/sh

ui_print "- Installing coral optional-PMF qcacld fix"
ui_print "- Preview: exact kernel and stock wlan.ko identity only"
ui_print "- Includes stock wlan.ko fallback and next-boot guard"
ui_print "- Unrelated display/HDR modules are neither required nor modified"

STATE_DIR=/data/adb/coral_wifi_pmf_driver_fix_state
mkdir -p "$STATE_DIR"
rm -f "$MODPATH/disable" "$MODPATH/remove"
rm -f "$STATE_DIR/pending" \
      "$STATE_DIR/active" \
      "$STATE_DIR/boot-success" \
      "$STATE_DIR/rollback-triggered" \
      "$STATE_DIR/last-boot.log"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/customize.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/payload/wlan.pmf.ko" 0 0 0644
set_perm "$MODPATH/payload/wlan.stock.ko" 0 0 0644

# Contributing

Keep changes minimal and testable. A useful report includes device codename,
ROM/build, kernel release, SHA-256 of `/vendor/lib/modules/wlan.ko`, actual
MFPC/MFPR from the associated beacon, band/channel width, RSSI/PHY rate,
same-LAN throughput and relevant redacted WLAN errors.

Never publish Wi-Fi passwords, full supplicant configuration, device serials,
public/private client addresses, or unredacted SSID/BSSID inventories.

Source changes should be separate commits from module packaging or
documentation. Do not expand the first patch into roaming/RSO without a
specific reproduction and regression matrix.

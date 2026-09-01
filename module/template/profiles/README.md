# Runtime profiles

Release archives replace this file with one or more profile directories. Each
profile contains only `compatibility.conf` and the patched `wlan.pmf.ko`.
During installation, the module selects exactly one compatible profile and
copies that device's current vendor module into the selected directory as
`wlan.stock.ko`. Release archives never distribute a stock module binary.

Device codenames, ROM names/versions and Android Build IDs are deliberately not
gates. A profile becomes eligible on an exact `uname -r` match; the installer
then requires vendor and patched vermagic to match and validates the patched
payload hash before capturing stock. A reference vendor SHA-256 records the
verified baseline and may warn when the live vendor object differs, but does
not reject an otherwise compatible module.

At boot, the module activates a payload only when exactly one profile passes
the hard checks: exact kernel release, vendor/captured/patched vermagic,
captured-stock integrity, patched payload hash and patched GNU Build ID. Zero
or multiple matches disable the module without unloading the vendor driver.
The public payload is tested on coral; this profile mechanism does not turn it
into a universal binary.

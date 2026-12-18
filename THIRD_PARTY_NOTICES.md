# Third-party notices

The patch modifies source in LineageOS's
`android_kernel_google_msm-4.14/drivers/staging/qcacld-3.0` tree. Original
copyright and license headers remain authoritative.

Each v1.2.0-rc2 profile distributes a patched `wlan.pmf.ko` built from the
open kernel/qcacld source with the three-hunk patch in this repository.
The ZIP excludes `wlan.stock.ko`. The Android 17 source revisions are
`93beaa9a9117be69d5ee8a430af0ceaa867de9dc` and
`28f9290ae067d3e7857126eb6312720dbe9c7c80`.

During installation on a booted device, Magisk locally copies the current
vendor `wlan.ko` into its private module directory for rollback. That copy is
not part of this repository or Release, is not uploaded by the installer, and
retains the notices and license of the user's installed kernel build.

The immutable v1.0.0-preview1 historical Release used its originally
documented bundled-stock design. It is not retroactively repackaged as v1.1 and
is no longer the supported artifact.

The distributed patched object reports the upstream module license and is for
use with the corresponding open-source kernel. Base source:

`https://github.com/LineageOS/android_kernel_google_msm-4.14`

Upstream candidate baseline:

`d5e735b330888123bac951d8305edc8f6828bb17`

Device-matching runtime source baseline noted in the maintainer report:

`9a2ea17c379a62b4044efee9de9a14143d9bbcfa`

Build-only review baseline (the resulting object was not loaded on a device):

`a8083f0fd30e62c1a765826cd973b73c093b8601`

Repository-authored documentation and packaging scripts are provided under the
ISC license in `LICENSE`. That license does not replace upstream notices or
relicense third-party source/object code.

# Third-party notices

The patch modifies source in LineageOS's
`android_kernel_google_msm-4.14/drivers/staging/qcacld-3.0` tree. Original
copyright and license headers remain authoritative.

The Release ZIP contains two `wlan.ko` objects:

- the stock module from the exact tested LineageOS build, used only as a
  recovery fallback;
- a module built from the same open kernel/qcacld source with the three-hunk
  patch in this repository.

The objects report the upstream module license and are distributed for use with
the corresponding open-source kernel. Base source:

`https://github.com/LineageOS/android_kernel_google_msm-4.14`

Upstream candidate baseline:

`d5e735b330888123bac951d8305edc8f6828bb17`

Device-tested source baseline noted in the maintainer report:

`a8083f0fd30e62c1a765826cd973b73c093b8601`

Repository-authored documentation and packaging scripts are provided under the
ISC license in `LICENSE`. That license does not replace upstream notices or
relicense third-party source/object code.

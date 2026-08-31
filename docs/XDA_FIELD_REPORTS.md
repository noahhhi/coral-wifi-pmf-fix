# XDA field reports

[Evidence index](evidence/README.md) | [Maintainer report](MAINTAINER_REPORT.md)

The referenced Pixel 4 XL LineageOS thread was reviewed across all 14 pages
(274 posts available at review time). These reports are intentionally separated
from the controlled PMF evidence.

## Strongest independent symptom chain

- [Post #146](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90400436)
  reports roughly 13 Mbit/s down and 35 Mbit/s up on LineageOS 22.2.
- [Post #194](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90434046)
  asks whether the issue was fixed in LineageOS 23.
- [Post #196](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90434061)
  reports roughly 10/30 Mbit/s after updating to official LineageOS 23 while
  other devices on the same network reached roughly 600/600 Mbit/s.

## AP-specific association symptoms

- [Post #103](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-89897977)
  reports that the phone could join a Pixel hotspot but not the home Wi-Fi even
  after stock/reflash attempts.
- [Post #274](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90688451)
  reports failure to join the home 5 GHz network on the latest build despite a
  correct password.

## Project author's report

- [Post #234](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90541036)
  reports 27 Mbit/s down and 230 Mbit/s up on a nominal 1 Gbit/s network. This
  is the project author's own report and is not counted as independent
  confirmation.

## Counterevidence

The problem was not universal:

- [Post #195](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90434057)
  reports good local maintainer-side speed.
- [Post #147](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90400567)
  reports about 200 Mbit/s on an unofficial LineageOS 23 build.
- [Post #201](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90436133)
  reports a first result around 75 Mbit/s followed by about 203 Mbit/s, near the
  user's stock-ROM result.
- [Post #235](https://xdaforums.com/t/official-lineageos-23-for-the-google-pixel-4-xl.4649865/post-90541075)
  reports about 220 Mbit/s and around 460 Mbit/s at another time.

## Evidentiary limit

No reviewed post mentions PMF, MFPC, MFPR, 802.11w, RSN capabilities, a beacon
capture or BIP. The correct upstream wording is therefore:

> Independent users reported severe asymmetric throughput and home-AP-specific
> association failures. These are supporting field symptoms only; the PMF root
> cause comes from controlled A-B-A testing, driver-state review and a physical
> MFPR=1 regression test.

Wi-Fi calling, cellular data, audio and generic VPN posts were excluded.

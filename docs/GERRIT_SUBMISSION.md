# LineageOS Gerrit submission notes

[Evidence index](evidence/README.md) | [Maintainer report](MAINTAINER_REPORT.md)

## Images

LineageOS Gerrit does not provide a useful inline-image or image-attachment
workflow for this change. Gerrit's review UI documentation says comments use
CommonMark except that inline images and direct HTML remain plain text:

<https://review.lineageos.org/Documentation/user-review-ui.html#inline-comments>

Keep numeric, reproducible results in the commit message's `Test:` lines. Put
screenshots in this public repository and link to the evidence page from a
top-level Gerrit comment. Do not add PNG files to the qcacld kernel change.

Recommended commit-pinned evidence link:

<https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a25817e6cb4b6138db5028868dce72be8a9b680c/docs/evidence/README.md>

For the final review comment, prefer a link pinned to the repository's 40-hex
commit rather than a moving branch.

## Commit metadata

LineageOS's submission guide asks for a concise title, wrapped body and the
appropriate device maintainer as reviewer:

<https://lineageos.github.io/lineage_wiki/how-to/submitting-patches/>

The prepared title is 50 characters and the body is wrapped to 80 columns:

`qcacld-3.0: negotiate optional PMF from both peers`

Use [`patches/GERRIT_COMMIT_MESSAGE.txt`](../patches/GERRIT_COMMIT_MESSAGE.txt)
as the draft. Before upload:

1. Create the commit with the submitter's real Gerrit/CLA identity.
2. Add the submitter's own `Signed-off-by` only after personally accepting the
   DCO; do not copy a placeholder signature.
3. Install Gerrit's `commit-msg` hook or deliberately retain the reviewed
   Change-Id.
4. Rebuild and boot the exact current `lineage-23.2` baseline.
5. Add the Pixel 4 XL maintainer as reviewer.

No Gerrit upload has been performed by this project.

## Suggested top-level Gerrit comment

```text
Public reproduction, test matrix, physical MFPR=1 evidence and the
privacy-sanitized Fast.com screenshots are available here:

https://github.com/noahhhi/coral-wifi-pmf-fix/blob/a25817e6cb4b6138db5028868dce72be8a9b680c/docs/evidence/README.md

The screenshots are illustrative. The causal evidence is the same-endpoint
optional-PMF A-B-A and the physical MFPR=1 regression test in the commit's
Test: lines. XDA reports are summarized separately as field symptoms and do
not establish PMF causation.
```

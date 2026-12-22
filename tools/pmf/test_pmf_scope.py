"""Offline checks for the most consequential PMF triage decisions."""

import tempfile
import unittest
from pathlib import Path

import pmf_scope as pmf


class DriverPaths(unittest.TestCase):
    def test_legacy_decisions(self):
        signals = {
            "fw": "peer-flag",
            "lim": "legacy",
            "peer_none": 1,
            "required_only": 1,
            "assoc_reads_mfpc": 1,
            "peer": "required",
            "bip": "required-and-both",
        }
        for expected, changed in [
            ("PRIORITY", {}),
            ("CHECK_OVERRIDE", {"assoc_sets_enabled": 1}),
            ("CHECK_OVERRIDE", {"peer": "station"}),
            ("EARLY_FILTER", {"early_filter": 1}),
            ("CHECK_BUILD", {"rsn_dual": 1}),
            ("CORAL_RULE", {"peer": "both", "bip": "both"}),
            ("REVIEW", {"peer": "both"}),
            ("REVIEW", {"explicit_optional": 1}),
            ("REVIEW", {"fw": "other"}),
        ]:
            with self.subTest(changed=changed):
                self.assertEqual(pmf.classify({**signals, **changed}), expected)

    def test_active_join_outweighs_unused_csr(self):
        stale = {"fw": "pmf-param", "peer": "required", "bip": "required-and-both"}
        for expected, active in [
            ("VDEV_BOTH", {"lim": "vdev-mfpc", "vdev_caps": "both"}),
            ("VDEV_INTERSECTION", {"lim": "vdev-mfpc", "vdev_caps": "whole-rsn-and"}),
            ("CM_VDEV", {"lim": "cm-mfpc", "cm_connect": 1, "cm_builder": 1}),
            ("CHECK_BUILD", {"lim": "dual"}),
            ("CHECK_MFPR", {"lim": "vdev-mfpr"}),
            ("REVIEW", {}),
        ]:
            with self.subTest(active=active):
                self.assertEqual(pmf.classify({**stale, **active}), expected)

    def test_disabled_and_enabled_examples(self):
        snippet = """/* MFPEnabled = something_else;
                      */
        profile->MFPEnabled = (req->mfp == NL80211_MFP_REQUIRED);
        // NL80211_EXT_FEATURE_MFP_OPTIONAL
        """
        facts = pmf.inspect("cfg", snippet)
        self.assertEqual(facts["required_only"], 1)
        self.assertEqual(facts["hdd_line"], 3)
        self.assertEqual(facts["explicit_optional"], 0)

    def test_matching_guard_for_bip_write_and_length(self):
        guard = "if (RSNCapabilities.MFPCapable && pProfile->MFPCapable) {"
        write = guard + " pGroupMgmtCipherSuite = ptr; }\n"
        length = """if (0 == pPMK->cPMKIDs)
            pRSNIe->IeHeader.Length += sizeof(uint16_t);
        pRSNIe->IeHeader.Length += CSR_WPA_OUI_SIZE;
        }"""
        paired = pmf.inspect("rsn", write + guard + length)
        self.assertEqual(paired["bip"], "both")
        self.assertEqual((paired["bip_line"], paired["length_line"]), (1, 4))
        partial = pmf.inspect("rsn", write + "if (pProfile->MFPEnabled) {" + length)
        self.assertEqual(partial["bip"], "unknown")

    def test_inactive_copy_is_not_a_patch_candidate(self):
        with tempfile.TemporaryDirectory() as base:
            root = Path(base) / "drivers/staging/qcacld-3.0"
            root.mkdir(parents=True)
            mk = root.parent / "Makefile"
            for version, expected in [("2.0", "MAKE_SELECTS_2"), ("3.0", "CONFIG_OFF")]:
                mk.write_text(f"obj-$(CONFIG_QCA_CLD_WLAN) += qcacld-{version}/\n")
                (Path(base) / ".config").write_text(
                    "# CONFIG_QCA_CLD_WLAN is not set\n"
                )
                hint = pmf.build_hint(root)
                self.assertEqual(hint, expected)
                row = {
                    "status": "PRIORITY",
                    "build_hint": hint,
                    "signature": "c59b60cdd6b40e72",
                }
                self.assertEqual(pmf.patch_context(row), "")

    def test_partial_source_cannot_supply_a_patch_signature(self):
        with tempfile.TemporaryDirectory() as base:
            root = Path(base)
            path = root / pmf.FILES["version"]
            path.parent.mkdir(parents=True)
            path.write_text('#define QWLAN_VERSIONSTR "5.2.03.31L"\n')
            result = pmf.analyze(root, {})
            self.assertEqual(result["version"], "5.2.03.31L")
            self.assertEqual(result["status"], "REVIEW")
            self.assertEqual(result["signature"], "")


if __name__ == "__main__":
    unittest.main()

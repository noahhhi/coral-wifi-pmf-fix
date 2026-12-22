#!/usr/bin/env python3
"""Classify known qcacld-3.0 optional-PMF STA paths in local source trees.

Read-only. No devices, network access, patch application or dependencies.
This is a source triage tool. It does not select the built module or test Wi-Fi.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import re
import sys
from pathlib import Path

FILES = {
    "version": "core/mac/inc/qwlan_version.h",
    "cfg": "core/hdd/src/wlan_hdd_cfg80211.c",
    "assoc": "core/hdd/src/wlan_hdd_assoc.c",
    "legacy": "core/sme/src/csr/csr_api_roam.c",
    "rsn": "core/sme/src/csr/csr_util.c",
    "join": "core/mac/src/pe/lim/lim_process_sme_req_messages.c",
    "wma": "core/wma/src/wma_mgmt.c",
    "kbuild": "Kbuild",
}

ROOTS = (
    "",
    "drivers/staging/qcacld-3.0",
    "drivers/net/wireless/qcacld-3.0",
    "qcom/opensource/wlan/qcacld-3.0",
    "vendor/qcom/opensource/wlan/qcacld-3.0",
    "qcacld-3.0",
)

# Tracked keys hashed into the tree signature (intentionally omits qwlan_version.h).
_FINGERPRINT_KEYS = ("cfg", "assoc", "legacy", "rsn", "join", "wma", "kbuild")

_INACTIVE_BUILD_HINTS = frozenset({"CONFIG_OFF", "MAKE_SELECTS_2"})

_KNOWN_PATCHES = {
    "c59b60cdd6b40e72": "legacy-5.2.03.diff",
    "88c5dcd4b2dda694": "legacy-5.2.03.diff",
    "bd22d89ed4309aef": "legacy-5.2.03.diff",
    "a2bbf0f49de468af": "coral.diff",
    "f491fee04fa073bc": "coral.diff",
    "fc613b0d3a3f1a19": "coral.diff",
}

# Shared C symbols referenced across multiple files.
_CRYPTO_IE_MACRO = "WLAN_CONV_CRYPTO_IE_SUPPORT"
_MFP_REQUIRED = "WLAN_CRYPTO_RSN_CAP_MFP_REQUIRED"
_MFP_ENABLED = "WLAN_CRYPTO_RSN_CAP_MFP_ENABLED"
_BUILD_RSNIE = "wlan_crypto_build_rsnie"

_RE_C_COMMENT = re.compile(r"/\*.*?\*/|//[^\n]*", re.DOTALL)


def _compact(code: str) -> str:
    """Drop all whitespace so C snippets match across formatting styles."""
    return "".join(code.split())


def _snippets(*codes: str) -> tuple[str, ...]:
    return tuple(_compact(code) for code in codes)


class _CSource:
    """Comment-stripped C file with line lookup and whitespace-insensitive matching.

    Check compile-time branches against the actual build configuration.
    """

    __slots__ = ("compact", "text")

    def __init__(self, raw: str) -> None:
        # Preserve line numbers by replacing each comment with its newline count.
        self.text = _RE_C_COMMENT.sub(lambda m: "\n" * m[0].count("\n"), raw)
        self.compact = _compact(self.text)

    def has(self, *snippets: str) -> bool:
        return all(snippet in self.compact for snippet in snippets)

    def has_any(self, *snippets: str) -> bool:
        return any(snippet in self.compact for snippet in snippets)

    def line(self, pattern: re.Pattern[str]) -> int:
        match = pattern.search(self.text)
        return self.text.count("\n", 0, match.start()) + 1 if match else 0

    def function_body(self, name: str) -> str:
        header = rf"\b{re.escape(name)}\s*\([^;{{}}]*\)\s*\{{"
        match = re.search(header, self.text)
        if not match:
            return ""
        end = self.text.find("\n}", match.end())
        return _compact(self.text[match.end() : end]) if end > 0 else ""


# -- core/mac/inc/qwlan_version.h ---------------------------------------------

_RE_VERSION = re.compile(r'^\s*#\s*define\s+QWLAN_VERSIONSTR\s+"([^"]+)"', re.MULTILINE)


def _inspect_version(text: str) -> dict[str, object]:
    match = _RE_VERSION.search(text)
    return {"version": match.group(1) if match else "?"}


# -- Kbuild -------------------------------------------------------------------


def _inspect_kbuild(text: str) -> dict[str, object]:
    has_macro = any(
        _CRYPTO_IE_MACRO in line
        for line in text.splitlines()
        if not line.lstrip().startswith("#")
    )
    return {"macro_in_kbuild": int(has_macro)}


# -- core/hdd/src/wlan_hdd_cfg80211.c -----------------------------------------

_RE_CFG_MFP_ASSIGN = re.compile(r"MFPEnabled=(?!=)([^;]{1,150});")
_RE_CFG_HDD_LINE = re.compile(r"MFPEnabled\s*=\s*\(?req->mfp\s*==")
_CFG_MFP_REQUIRED_RHS = _compact("req->mfp == NL80211_MFP_REQUIRED")


def _inspect_cfg(src: _CSource) -> dict[str, object]:
    assignments = _RE_CFG_MFP_ASSIGN.findall(src.compact)
    required_only = bool(assignments) and all(
        rhs.strip("()") == _CFG_MFP_REQUIRED_RHS for rhs in assignments
    )
    return {
        "required_only": int(required_only),
        "hdd_line": src.line(_RE_CFG_HDD_LINE),
        "explicit_optional": int(src.has("NL80211_EXT_FEATURE_MFP_OPTIONAL")),
        "cm_connect": int(src.has("wlan_hdd_cm_connect(")),
    }


# -- core/hdd/src/wlan_hdd_assoc.c --------------------------------------------

_RE_ASSOC_MFP_ASSIGN = re.compile(r"MFPEnabled=(?!=)([^;]{1,120});")
_FALSY_C_LITERALS = frozenset({"0", "false", "FALSE"})
_ASSOC_MFPC_READS = _snippets(
    "MFPCapable = RSNMfpCapable;",
    "MFPCapable = mfp_capable;",
)


def _inspect_assoc(src: _CSource) -> dict[str, object]:
    assignments = _RE_ASSOC_MFP_ASSIGN.findall(src.compact)
    return {
        "assoc_sets_enabled": int(
            any(rhs not in _FALSY_C_LITERALS for rhs in assignments)
        ),
        "assoc_reads_mfpc": int(src.has_any(*_ASSOC_MFPC_READS)),
    }


# -- core/sme/src/csr/csr_api_roam.c ------------------------------------------

_LEGACY_JOIN_ASSIGN = _compact("csr_join_req->MgmtEncryptionType =")
_LEGACY_JOIN_NONE = _compact("csr_join_req->MgmtEncryptionType = eSIR_ED_NONE;")
_RE_LEGACY_PEER_LINE = re.compile(r"csr_join_req->MgmtEncryptionType\s*=")


def _join_enc_if(condition: str) -> str:
    return _compact(f"if ({condition}) csr_join_req->MgmtEncryptionType =")


# Check the two accepted spellings of the legacy profile pointer.
_LEGACY_PEER_RULES = (
    (
        "both",
        _join_enc_if(
            "profile->MFPEnabled || "
            "(profile->MFPCapable && csr_is_mfpc_capable(&ies->RSN))"
        ),
    ),
    ("required", _join_enc_if("profile->MFPEnabled")),
    ("required", _join_enc_if("pProfile->MFPEnabled")),
    ("station", _join_enc_if("profile->MFPEnabled || profile->MFPCapable")),
)


def _inspect_legacy(src: _CSource) -> dict[str, object]:
    peer = next(
        (label for label, pattern in _LEGACY_PEER_RULES if src.has(pattern)),
        "other" if src.has(_LEGACY_JOIN_ASSIGN) else "absent",
    )
    return {
        "peer": peer,
        "peer_line": src.line(_RE_LEGACY_PEER_LINE),
        "peer_none": int(src.has(_LEGACY_JOIN_NONE)),
    }


# -- core/sme/src/csr/csr_util.c ----------------------------------------------

_RSN_BIP_WRITE = _compact("pGroupMgmtCipherSuite =")
_RSN_BIP_LENGTH = _compact("pRSNIe->IeHeader.Length += CSR_WPA_OUI_SIZE;")
_RSN_BOTH_MFPC = "RSNCapabilities.MFPCapable && pProfile->MFPCapable"

_RE_RSN_BIP_LINE = re.compile(r"pGroupMgmtCipherSuite\s*=")
_RE_RSN_LENGTH_LINE = re.compile(r"IeHeader.Length\s*\+=\s*CSR_WPA_OUI_SIZE")
_RE_RSN_CAPS_LINE = re.compile(
    r"if\s*\(rsn_cap\s*&\s*WLAN_CRYPTO_RSN_CAP_MFP_ENABLED"
    r"|rsn_cap\s*&=\s*\(uint16_t\)wlan_crypto_get_param"
)


def _bip_gate(condition: str) -> tuple[str, str]:
    """Return both the cipher-write and IE-length gate snippets for a condition."""
    return (
        _compact(f"if ({condition}) {{ pGroupMgmtCipherSuite ="),
        _compact(
            f"if ({condition}) {{"
            "  if (0 == pPMK->cPMKIDs)"
            "    pRSNIe->IeHeader.Length += sizeof(uint16_t);"
            "  pRSNIe->IeHeader.Length += CSR_WPA_OUI_SIZE;"
        ),
    )


_RSN_BIP_RULES = (
    ("required-and-both", _bip_gate(f"pProfile->MFPEnabled && ({_RSN_BOTH_MFPC})")),
    ("both", _bip_gate(_RSN_BOTH_MFPC)),
    ("required", _bip_gate("pProfile->MFPEnabled")),
)

_RSN_VDEV_RULES = (
    (
        "both",
        _snippets(
            f"if (rsn_cap & {_MFP_ENABLED} && pProfile->MFPCapable)",
            f"self_rsn_cap |= {_MFP_ENABLED}",
            f"self_rsn_cap &= ~{_MFP_ENABLED}",
            "wlan_crypto_set_vdev_param(vdev, WLAN_CRYPTO_PARAM_RSN_CAP, self_rsn_cap)",
            _BUILD_RSNIE,
        ),
    ),
    (
        "whole-rsn-and",
        _snippets(
            "rsn_cap &= (uint16_t)"
            "wlan_crypto_get_param(vdev, WLAN_CRYPTO_PARAM_RSN_CAP)",
            "wlan_crypto_set_vdev_param(vdev, WLAN_CRYPTO_PARAM_RSN_CAP, rsn_cap)",
        ),
    ),
)

_RSN_EARLY_FILTER = _snippets(
    "!(*pFilterMFPEnabled) && *pFilterMFPCapable",
    "apProfileMFPCapable == 1",
)


def _inspect_rsn(src: _CSource) -> dict[str, object]:
    bip = next(
        (label for label, snippets in _RSN_BIP_RULES if src.has(*snippets)),
        "unknown" if src.has_any(_RSN_BIP_WRITE, _RSN_BIP_LENGTH) else "absent",
    )
    vdev_caps = next(
        (label for label, snippets in _RSN_VDEV_RULES if src.has(*snippets)),
        "other",
    )
    return {
        "bip": bip,
        "bip_line": src.line(_RE_RSN_BIP_LINE),
        "length_line": src.line(_RE_RSN_LENGTH_LINE),
        "vdev_caps": vdev_caps,
        "caps_line": src.line(_RE_RSN_CAPS_LINE),
        "rsn_dual": int(src.has(_CRYPTO_IE_MACRO, _RSN_BIP_WRITE)),
        "early_filter": int(src.has(*_RSN_EARLY_FILTER)),
    }


# -- core/mac/src/pe/lim/lim_process_sme_req_messages.c -----------------------

_JOIN_RMF_ASSIGN = _compact("session->limRmfEnabled = lim_get_vdev_rmf_capable(")
_JOIN_MFPC_HELPER = _snippets(
    _MFP_ENABLED,
    "wlan_crypto_vdev_has_mgmtcipher(",
    "WLAN_CRYPTO_CIPHER_AES_CMAC",
)
_JOIN_DUAL = _snippets(_CRYPTO_IE_MACRO, "csr_join_req->MgmtEncryptionType")
_JOIN_LEGACY = _snippets(
    "sme_join_req->MgmtEncryptionType",
    "session->limRmfEnabled = 1",
    "session->limRmfEnabled = 0",
)
_RE_JOIN_LINE = re.compile(
    r"(?:sme_join_req->MgmtEncryptionType"
    r"|lim_(?:get_vdev_rmf_capable|set_rmf_enabled)\(mac_ctx,\s*session)"
)


def _classify_lim_join(src: _CSource) -> str:
    # Anchor the decision on the consumer in LIM. Old CSR writers remain
    # in use in some trees even though LIM ignores their value.
    old_fn = src.function_body("__lim_process_sme_join_req")
    cm_fn = src.function_body("lim_fill_pe_session")
    uses_old = _JOIN_RMF_ASSIGN in old_fn
    uses_cm = _JOIN_RMF_ASSIGN in cm_fn

    if uses_old or uses_cm:
        helper = src.function_body("lim_get_vdev_rmf_capable")
        if _MFP_REQUIRED not in helper and all(p in helper for p in _JOIN_MFPC_HELPER):
            return "cm-mfpc" if uses_cm else "vdev-mfpc"
        return "other"

    if "lim_set_rmf_enabled(" in old_fn:
        if src.has(*_JOIN_DUAL):
            return "dual"
        if _MFP_REQUIRED in src.function_body("lim_set_rmf_enabled"):
            return "vdev-mfpr"
        return "other"

    return "legacy" if all(p in old_fn for p in _JOIN_LEGACY) else "other"


def _inspect_join(src: _CSource) -> dict[str, object]:
    return {
        "lim": _classify_lim_join(src),
        "join_line": src.line(_RE_JOIN_LINE),
        "cm_builder": int(src.has(_BUILD_RSNIE)),
    }


# -- core/wma/src/wma_mgmt.c --------------------------------------------------

_WMA_FW_RULES = (
    ("peer-flag", _compact("if (params->rmfEnabled) cmd->peer_flags |= WMI_PEER_PMF;")),
    ("pmf-param", _compact("if (params->rmfEnabled) cmd->is_pmf_enabled = 1;")),
)


def _inspect_wma(src: _CSource) -> dict[str, object]:
    fw = next((label for label, snippet in _WMA_FW_RULES if src.has(snippet)), "other")
    return {"fw": fw}


# -- Public inspection, classification & tree analysis ------------------------

_RAW_INSPECTORS = {"version": _inspect_version, "kbuild": _inspect_kbuild}
_C_INSPECTORS = {
    "cfg": _inspect_cfg,
    "assoc": _inspect_assoc,
    "legacy": _inspect_legacy,
    "rsn": _inspect_rsn,
    "join": _inspect_join,
    "wma": _inspect_wma,
}


def inspect(key: str, text: str) -> dict[str, object]:
    """Extract affirmative evidence for a small set of known upstream patterns."""
    raw_inspector = _RAW_INSPECTORS.get(key)
    if raw_inspector:
        return raw_inspector(text)
    c_inspector = _C_INSPECTORS.get(key)
    if c_inspector:
        return c_inspector(_CSource(text))
    return {}


_VDEV_MFPC_STATUS = {
    "both": "VDEV_BOTH",
    "whole-rsn-and": "VDEV_INTERSECTION",
}


def classify(f: dict[str, object]) -> str:
    """Classify a driver tree from extracted source features."""
    lim = f.get("lim")
    if not lim or f.get("fw") in (None, "other"):
        return "REVIEW"

    # Connection Manager / vdev-backed RMF paths.
    if lim == "cm-mfpc" and f.get("cm_connect") and f.get("cm_builder"):
        return "CM_VDEV"
    if f.get("rsn_dual") or lim == "dual":
        return "CHECK_BUILD"
    if lim == "vdev-mfpc":
        return _VDEV_MFPC_STATUS.get(f.get("vdev_caps"), "REVIEW")
    if lim == "vdev-mfpr":
        return "CHECK_MFPR"

    # Legacy CSR-driven join paths.
    if lim != "legacy" or not f.get("peer_none"):
        return "REVIEW"
    if f.get("early_filter"):
        return "EARLY_FILTER"

    peer = f.get("peer")
    bip = f.get("bip")
    assoc_override = bool(f.get("assoc_sets_enabled"))

    if peer == "both" and bip == "both" and not assoc_override:
        return "CORAL_RULE"
    if peer == "station" or assoc_override:
        return "CHECK_OVERRIDE"
    if (
        peer == "required"
        and bip == "required-and-both"
        and f.get("required_only")
        and not f.get("explicit_optional")
        and f.get("assoc_reads_mfpc")
    ):
        return "PRIORITY"
    return "REVIEW"


def fingerprint(oids: dict[str, str]) -> str:
    """Return a 16-hex-char SHA-256 prefix over the tracked file blob OIDs."""
    if any(not oids.get(key) for key in _FINGERPRINT_KEYS):
        return ""
    joined = "".join(oids[key] for key in _FINGERPRINT_KEYS)
    return hashlib.sha256(joined.encode()).hexdigest()[:16]


def analyze(
    root: Path, cache: dict[tuple[str, str], dict[str, object]] | None = None
) -> dict[str, object]:
    """Inspect all present tracked files under a qcacld-3.0 root and classify it."""
    root = Path(root)
    if cache is None:
        cache = {}
    features: dict[str, object] = {}
    oids: dict[str, str] = {}
    for key, rel_path in FILES.items():
        path = root / rel_path
        if not path.is_file():
            continue
        raw = path.read_bytes()
        oid = hashlib.sha1(f"blob {len(raw)}\0".encode() + raw).hexdigest()
        oids[key] = oid
        cached = cache.get((key, oid))
        if cached is None:
            cached = inspect(key, raw.decode(errors="replace"))
            cache[(key, oid)] = cached
        features.update(cached)
    return {"status": classify(features), "signature": fingerprint(oids), **features}


# -- Build selection & patch mapping ------------------------------------------

_RE_MAKE_QCACLD = re.compile(r"qcacld-[23]\.0/")
_RE_CONFIG_OFF = re.compile(
    r"^(?:# CONFIG_QCA_CLD_WLAN is not set|CONFIG_QCA_CLD_WLAN=n)$", re.MULTILINE
)
_RE_CONFIG_ON = re.compile(r"^CONFIG_QCA_CLD_WLAN=[ym]$", re.MULTILINE)


def build_hint(root: Path) -> str:
    """Only recognize explicit in-tree selection. Unknown is a normal result."""
    root = Path(root)
    if root.parent.name != "staging" or root.parent.parent.name != "drivers":
        return "VERIFY_MODULE"
    makefile = root.parent / "Makefile"
    if not makefile.is_file():
        return "VERIFY_MODULE"

    choices: set[str] = set()
    for raw_line in makefile.read_text(errors="replace").splitlines():
        code = raw_line.split("#", 1)[0]
        if "$(CONFIG_QCA_CLD_WLAN)" in code:
            choices.update(_RE_MAKE_QCACLD.findall(code))

    if choices == {"qcacld-2.0/"}:
        return "MAKE_SELECTS_2"
    if choices != {"qcacld-3.0/"}:
        return "VERIFY_MODULE"

    config = root.parents[2] / ".config"
    if config.is_file():
        cfg = config.read_text(errors="replace")
        if _RE_CONFIG_OFF.search(cfg):
            return "CONFIG_OFF"
        if _RE_CONFIG_ON.search(cfg):
            return "CONFIG_ON"
    return "CHECK_CONFIG"


def patch_context(row: dict[str, object]) -> str:
    """Map tested file sets to candidate patches. Never modify a checkout."""
    if row["status"] != "PRIORITY" or row["build_hint"] in _INACTIVE_BUILD_HINTS:
        return ""
    return _KNOWN_PATCHES.get(row["signature"], "")


# -- CLI & output formatting --------------------------------------------------


def _sanitize_csv_cell(value: object) -> object:
    if isinstance(value, str) and value.lstrip().startswith(("=", "+", "-", "@")):
        return "'" + value
    return value


def _write_csv(rows: list[dict[str, object]]) -> None:
    fields = list(dict.fromkeys(key for row in rows for key in row))
    writer = csv.DictWriter(sys.stdout, fields, lineterminator="\n")
    writer.writeheader()
    for row in rows:
        writer.writerow({k: _sanitize_csv_cell(v) for k, v in row.items()})


def _write_text(rows: list[dict[str, object]]) -> None:
    for row in rows:
        print(
            row["status"],
            row.get("version", "?"),
            row.get("signature", "-"),
            row.get("build_hint", "-"),
            row.get("patch_context") or "-",
            row["path"],
            sep="\t",
        )


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "roots",
        type=Path,
        nargs="+",
        help="one or more kernel, modules or qcacld-3.0 source roots",
    )
    parser.add_argument("--csv", action="store_true")
    args = parser.parse_args(argv)

    cache: dict[tuple[str, str], dict[str, object]] = {}
    rows: list[dict[str, object]] = []
    for parent in args.roots:
        if not parent.is_dir():
            parser.error(f"not a directory: {parent}")
        found = False
        for sub in ROOTS:
            root = parent / sub
            if not (root / FILES["join"]).is_file():
                continue
            found = True
            row: dict[str, object] = {
                "path": str(root),
                "build_hint": build_hint(root),
                **analyze(root, cache),
            }
            row["patch_context"] = patch_context(row)
            rows.append(row)
        if not found:
            rows.append({"path": str(parent), "status": "NO_SOURCE"})

    if args.csv:
        _write_csv(rows)
    else:
        _write_text(rows)


if __name__ == "__main__":
    main()

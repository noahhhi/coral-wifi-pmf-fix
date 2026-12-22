#!/usr/bin/env python3
"""Check a known qcacld-3.0 backport against one kernel tree."""

import argparse
import os
import subprocess
from pathlib import Path

import pmf_scope

DRIVER = Path("drivers/staging/qcacld-3.0")
PATCHES = Path(__file__).resolve().parent / "patches"


def select_patch(kernel):
    source = kernel / DRIVER
    if not source.is_dir():
        raise ValueError(f"Missing {source}. Pass the kernel root.")

    hint = pmf_scope.build_hint(source)
    if hint not in {"CONFIG_ON", "CHECK_CONFIG"}:
        raise ValueError(f"{hint}: cannot confirm selection of in-tree qcacld-3.0.")

    row = pmf_scope.analyze(source)
    name = pmf_scope.patch_context({**row, "build_hint": hint})
    if not name:
        raise ValueError(f"{row['status']}: no matching backport for this source.")
    if hint == "CHECK_CONFIG":
        print("Verify CONFIG_QCA_CLD_WLAN in the final kernel configuration.")
    return PATCHES / name


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("kernel", type=Path, metavar="KERNEL_ROOT")
    parser.add_argument(
        "--apply", action="store_true", help="edit the two CSR files after checking"
    )
    args = parser.parse_args(argv)
    kernel = args.kernel.resolve()
    try:
        patch = select_patch(kernel)
        # A source archive may be nested inside an unrelated Git checkout.
        env = dict(os.environ, GIT_CEILING_DIRECTORIES=str(kernel.parent))
        env.pop("GIT_DIR", None)
        env.pop("GIT_WORK_TREE", None)
        subprocess.run(
            ["git", "apply", "--check", patch], cwd=kernel, env=env, check=True
        )
        if args.apply:
            subprocess.run(["git", "apply", patch], cwd=kernel, env=env, check=True)
            print(
                f"Applied {patch.name} to {kernel}. Build and test before submitting."
            )
        else:
            print(
                f"{patch.name} applies cleanly. No changes made. Use --apply to edit."
            )
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()

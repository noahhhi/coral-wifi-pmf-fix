"""Exercise backport selection and git apply without a device or a kernel checkout."""

import io
import subprocess
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest.mock import patch

import apply_pmf as tool


class ApplyTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.kernel = self.root / "kernel"
        source = self.kernel / tool.DRIVER
        source.mkdir(parents=True)
        self.makefile = source.parent / "Makefile"
        self.makefile.write_text("obj-$(CONFIG_QCA_CLD_WLAN) += qcacld-3.0/\n")
        self.config = self.kernel / ".config"
        self.row = {"status": "PRIORITY", "signature": "c59b60cdd6b40e72"}
        patches = patch.object(tool, "PATCHES", self.root)
        source_check = patch.object(tool.pmf_scope, "analyze", return_value=self.row)
        for mock in (patches, source_check):
            mock.start()
            self.addCleanup(mock.stop)

    def test_check_then_apply(self):
        # This kernel is a source archive inside another checkout.
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)
        self.config.write_text("CONFIG_QCA_CLD_WLAN=m\n")
        relative = tool.DRIVER / tool.pmf_scope.FILES["legacy"]
        target = self.kernel / relative
        target.parent.mkdir(parents=True)
        target.write_text("before\n")
        (self.root / "legacy-5.2.03.diff").write_text(
            f"--- a/{relative}\n+++ b/{relative}\n@@ -1 +1 @@\n-before\n+after\n"
        )
        with redirect_stdout(io.StringIO()):
            tool.main([str(self.kernel)])
            self.assertEqual(target.read_text(), "before\n")
            tool.main(["--apply", str(self.kernel)])
            self.assertEqual(target.read_text(), "after\n")

    def test_fallback_context_without_dotconfig(self):
        self.row["signature"] = "a2bbf0f49de468af"
        with redirect_stdout(io.StringIO()) as log:
            self.assertEqual(tool.select_patch(self.kernel).name, "coral.diff")
            self.assertIn("CONFIG_QCA_CLD_WLAN", log.getvalue())

    def test_mismatched_trees_never_run_git(self):
        for status, signature in [
            ("CORAL_RULE", "a2bbf0f49de468af"),
            ("CHECK_BUILD", "c59b60cdd6b40e72"),
            ("PRIORITY", "unrecognized"),
        ]:
            self.row.update(status=status, signature=signature)
            with self.subTest(status=status):
                self.assert_refused()

    def test_unknown_or_disabled_build(self):
        self.config.write_text("# CONFIG_QCA_CLD_WLAN is not set\n")
        self.assert_refused()
        self.config.unlink()
        self.makefile.write_text("obj-$(CONFIG_QCA_CLD_WLAN) += qcacld-2.0/\n")
        self.assert_refused()
        self.makefile.unlink()
        self.assert_refused()

    def assert_refused(self):
        with patch.object(subprocess, "run") as run, redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as exc:
                tool.main(["--apply", str(self.kernel)])
            self.assertEqual(exc.exception.code, 1)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()

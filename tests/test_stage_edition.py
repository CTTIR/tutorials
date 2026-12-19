from contextlib import redirect_stdout
import io
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from scripts import stage_edition as stage


class ArticlePage(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.rel = Path("tutorials/topic/article.html")
        self.page = self.root / self.rel
        self.page.parent.mkdir(parents=True)
        self.valid = ('<html><head><title>Article</title><meta name="description" content="Description">'
                      '</head><body><main><h1>Article</h1></main></body></html>')

    def test_unique_and_repeatable(self):
        self.page.write_text(self.valid)
        stage.metadata(self.root, self.rel)
        once = self.page.read_bytes()
        stage.metadata(self.root, self.rel)
        self.assertEqual(self.page.read_bytes(), once)
        self.assertEqual(once.count(b'rel="canonical"'), 1)
        self.assertIn((stage.BASE + self.rel.as_posix()).encode(), once)

    def test_reject_ambiguous_metadata(self):
        for text in (self.valid.replace('Description', ''),
                     self.valid.replace('</head>', '<link rel="canonical" href="/other"></head>'),
                     self.valid.replace('</main>', '<h1>Extra</h1></main>')):
            self.page.write_text(text)
            with self.assertRaises(ValueError):
                stage.metadata(self.root, self.rel)

    def test_partial_build_keeps_adapter_idle(self):
        with patch.dict(os.environ, {}, clear=True), patch.object(stage.sys, "argv", ["stage_edition.py"]), \
                patch.object(stage.subprocess, "run") as call, redirect_stdout(io.StringIO()):
            stage.main()
            call.assert_not_called()


if __name__ == "__main__":
    unittest.main()

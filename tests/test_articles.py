import tempfile
import unittest
from pathlib import Path

from scripts.check_articles import Body, articles, check, dates


class TestArticleChecks(unittest.TestCase):
    def test_only_visible_body(self):
        body = Body()
        body.feed("""<nav>menu</nav><main><header>date</header><h2>heading</h2>
            <p>A <strong>small</strong> test &amp; text.</p>
            <pre>output</pre><code>code</code><span class="math display">math</span>
            <div style="display: none">hidden</div><div hidden>also hidden</div>
            <section id="further-reading"><p>references</p></section>
            <section class="related-tutorials"><p>link</p></section>
            </main><footer>footer</footer>""")
        self.assertEqual(body.length(), len("A small test & text."))

    def test_invalid_calendar_dates(self):
        for later in ["2026-03-01", "2026-04-31", "today", ""]:
            with self.assertRaises(ValueError):
                dates(f'---\ndate: 2026-04-17\ndate-modified: {later}\n---')

    def test_discovery(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for name in ("tutorials/a/m.qmd", "tutorials/a/index.qmd", "shiny/a.qmd",
                         "decision-tree/a/b/m.qmd", "decision-tree/decision-assistant.qmd"):
                p = root / name
                p.parent.mkdir(parents=True, exist_ok=True)
                p.touch()
            self.assertEqual({p.as_posix() for p in articles(root)}, {
                "tutorials/a/m.qmd", "shiny/a.qmd", "decision-tree/a/b/m.qmd"})

    def test_minimum_and_rendered_dates(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "tutorials/topic/method.qmd"
            source.parent.mkdir(parents=True)
            source.write_text('---\ndate: "2026-04-17"\ndate-modified: "2026-12-18"\n---')
            page = source.with_suffix(".html")
            html = """<main><header id="title-block-header">
                <div class="quarto-title-meta-heading">First created</div>
                <p class="date">2026-04-17</p>
                <div class="quarto-title-meta-heading">Last updated</div>
                <p class="date-modified">2026-12-18</p>
                </header><p>{}</p></main>"""
            page.write_text(html.format("a" * 1800))
            self.assertEqual(check(root, root, None), [])
            page.write_text(html.format("a" * 1799))
            self.assertIn("1799", check(root, root, None)[0])
            page.write_text(html.format("a" * 1800).replace("2026-12-18", "2026-12-17"))
            self.assertIn("header", check(root, root, None)[0])

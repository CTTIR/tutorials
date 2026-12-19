"""Validate article metadata and stage a configured release separately from previews."""
import os
from html.parser import HTMLParser
from pathlib import Path
import subprocess
import sys
from urllib.parse import quote

BASE = "https://cttir.github.io/tutorials/"


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.canonical = []
        self.description = []
        self.titles = self.headings = self.main = 0

    def handle_starttag(self, tag, attrs):
        info = dict(attrs)
        if tag == "link" and "canonical" in (info.get("rel") or "").lower().split():
            self.canonical.append(info.get("href"))
        if tag == "meta" and info.get("name") == "description":
            self.description.append((info.get("content") or "").strip())
        self.titles += tag == "title"
        self.headings += tag == "h1"
        self.main += tag == "main"


def metadata(docs, rel):
    path = docs / rel
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(docs.resolve()):
        raise ValueError(f"{rel}: missing or unsafe output")
    text = path.read_text(encoding="utf-8")
    page = Page()
    page.feed(text)
    page.close()
    url = BASE + quote(rel.as_posix())
    if (page.titles, page.headings, page.main) != (1, 1, 1) or len(page.description) != 1 or not page.description[0]:
        raise ValueError(f"{rel}: check title, heading, main content and description")
    if page.canonical:
        if page.canonical != [url]:
            raise ValueError(f"{rel}: check canonical link")
        return
    if text.count("</head>") != 1:
        raise ValueError(f"{rel}: invalid document head")
    path.write_text(text.replace("</head>", f'<link rel="canonical" href="{url}">\n</head>'), encoding="utf-8")


def main():
    if os.environ.get("QUARTO_PROJECT_RENDER_ALL") != "1" and "--full" not in sys.argv:
        return
    root = Path(__file__).resolve().parents[1]
    docs = root / "docs"
    articles = [p.relative_to(root).with_suffix(".html") for d in ("tutorials", "decision-tree", "shiny")
                for p in (root / d).rglob("*.qmd") if p.name != "index.qmd"]
    if not articles:
        raise SystemExit("Empty article set")
    for rel in sorted(articles):
        metadata(docs, rel)
    print(f"{len(articles)} article pages checked")
    if os.environ.get("CI"):
        return
    result = subprocess.run(["git", "-C", str(root), "config", "--local", "--get", "publication.tutorialStage"],
                            capture_output=True, text=True)
    if result.returncode:
        return
    adapter = Path(result.stdout.strip())
    if not adapter.is_absolute() or not adapter.is_file():
        raise SystemExit("Local release adapter unavailable")
    subprocess.run([sys.executable, str(root/"scripts/check-no-counting-pixels.py"), str(docs)], check=True)
    subprocess.run([sys.executable, "-B", str(adapter), str(docs)], check=True)


if __name__ == "__main__":
    main()

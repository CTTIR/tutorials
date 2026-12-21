"""Measure visible article prose after a complete Quarto render."""
import argparse
import csv
from datetime import date
from html.parser import HTMLParser
from pathlib import Path
import re
import sys
from statistics import mean, stdev
import unicodedata

MINIMUM = 1800
# These root pages are a chart, an interactive tool and a bibliography.
TOOLS = {"decision-tree/decision-assistant.qmd", "decision-tree/decision-tree.qmd",
         "decision-tree/references.qmd"}
VOID = set("area base br col embed hr img input link meta param source track wbr".split())
OMIT = set("header footer nav aside script style template noscript h1 h2 h3 h4 h5 h6 "
           "code pre samp kbd math svg table button select textarea figure".split())
SKIP = {"math", "related-tutorials", "example-code", "example-lab", "sourceCode", "cell-output", "references",
        "footnotes", "quarto-title-block", "visually-hidden", "d-none", "hidden"}


def articles(root):
    for folder in ("tutorials", "decision-tree", "shiny"):
        for path in sorted((root / folder).rglob("*.qmd")):
            rel = path.relative_to(root)
            if path.name != "index.qmd" and rel.as_posix() not in TOOLS:
                yield rel


class Body(HTMLParser):
    def __init__(self):
        super().__init__()
        self.stack = []
        self.prose = []
        self.dates = {"date": [], "date-modified": []}
        self.labels = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        cls = set(a.get("class", "").split())
        parent = self.stack[-1][1] if self.stack else None
        mode = parent
        if tag == "main":
            mode = "body"
        if parent == "body" and tag == "header" and a.get("id") == "title-block-header":
            mode = "header"
        elif parent == "header" and tag == "p" and cls.intersection(self.dates):
            mode = next(iter(cls.intersection(self.dates)))
        elif parent == "header" and "quarto-title-meta-heading" in cls:
            mode = "label"
        elif (tag in OMIT or "data-exclude-editorial" in a or cls & SKIP or a.get("id") in {"refs", "further-reading", "continue-reading", "references", "run-locally"}
              or "hidden" in a or a.get("aria-hidden") == "true"
              or re.search(r'display:\s*none|visibility:\s*hidden', a.get('style', ''), re.I)):
            mode = None
        if tag in {"p", "li", "br", "dt", "dd", "blockquote", "div", "section"} and parent == "body":
            self.prose.append(" ")
        if tag not in VOID:
            self.stack.append((tag, mode))

    def handle_endtag(self, tag):
        for i in range(len(self.stack) - 1, -1, -1):
            if self.stack[i][0] == tag:
                del self.stack[i:]
                return

    def handle_data(self, data):
        if not self.stack:
            return
        mode = self.stack[-1][1]
        if mode == "body":
            self.prose.append(data)
        elif mode in self.dates:
            self.dates[mode].append(data.strip())
        elif mode == "label" and data.strip():
            self.labels.append(data.strip())

    def length(self):
        text = unicodedata.normalize("NFC", "".join(self.prose))
        text = "".join(c for c in text if unicodedata.category(c) != "Cf")
        return len(" ".join(text.split()))


def dates(text):
    header = text.split("\n---", 1)[0]
    values = []
    for key in ("date", "date-modified"):
        found = re.findall(rf"^{key}:[ \t]*(['\"]?)(\d{{4}}-\d\d-\d\d)\1[ \t]*$", header, re.M)
        if len(found) != 1:
            raise ValueError(f"expected a single ISO {key}")
        values.append(date.fromisoformat(found[0][1]))
    if values[1] < values[0]:
        raise ValueError("update precedes creation")
    return [v.isoformat() for v in values]


def check(root, docs, report):
    rows, errors = [], []
    for rel in articles(root):
        try:
            created, updated = dates((root / rel).read_text(encoding="utf-8"))
            body = Body()
            body.feed((docs / rel.with_suffix(".html")).read_text(encoding="utf-8"))
            body.close()
            count = body.length()
            if count < MINIMUM:
                errors.append(f"{rel}: {count} prose characters, need {MINIMUM}")
            if (body.dates != {"date": [created], "date-modified": [updated]}
                    or not {"First created", "Last updated"}.issubset(body.labels)):
                errors.append(f"{rel}: visible date header does not match source")
            category = rel.parts[1] if rel.parts[0] == "tutorials" else rel.parts[0]
            rows.append([rel.as_posix(), category, count, count < MINIMUM, created, updated])
        except (ValueError, OSError) as exc:
            errors.append(f"{rel}: {exc}")
    if not rows:
        errors.append("No articles measured")
    if report:
        with report.open("w", newline="", encoding="utf-8") as f:
            writer = csv.writer(f, lineterminator="\n")
            writer.writerow(["path", "category", "prose_chars", "below_threshold", "created", "updated"])
            writer.writerows(rows)
    if rows:
        lengths = [row[2] for row in rows]
        print(f"{len(rows)} articles, min {min(lengths)}, mean {mean(lengths):.1f}, "
              f"sample SD {stdev(lengths) if len(rows) > 1 else 0:.1f}, max {max(lengths)}")
    return errors


def check_paragraphs(root, docs):
    """Apply the reading text filter to every article, including new pages."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / ".github" / "reading"))
    try:
        from reading_text import extract
    finally:
        sys.path.pop(0)
    errors, counts = [], []
    for rel in articles(root):
        page = rel.with_suffix(".html")
        url = "https://cttir.github.io/tutorials/" + page.as_posix()
        _, paragraphs, reason = extract((docs / page).read_bytes(), url)
        count = len(" ".join(paragraphs))
        counts.append(count)
        if reason or count < MINIMUM:
            detail = reason or f"{count} paragraph characters, need {MINIMUM}"
            errors.append(f"{rel}: {detail}")
    if counts:
        print(f"{len(counts)} articles, shortest paragraph text {min(counts)} characters")
    else:
        errors.append("No articles measured")
    return errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--docs", type=Path, default=Path("docs"))
    parser.add_argument("--report", type=Path)
    parser.add_argument("--paragraphs", action="store_true",
                        help="Also check distinct prose paragraphs with lxml installed")
    args = parser.parse_args()
    issues = check(Path.cwd(), args.docs, args.report)
    if args.paragraphs and not issues:
        issues.extend(check_paragraphs(Path.cwd(), args.docs))
    for issue in issues:
        print(issue)
    raise SystemExit(bool(issues))

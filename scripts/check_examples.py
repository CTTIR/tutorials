"""Verify the downloadable files, numeric tables and embedded R source."""
from __future__ import annotations

import argparse
import csv
import hashlib
from html.parser import HTMLParser
import json
import math
from pathlib import Path
import re
if __package__:
    from .check_articles import articles
else:
    from check_articles import articles


class Exercise(HTMLParser):
    def __init__(self):
        super().__init__()
        self.count = 0
        self.links = []
        self.grids = []
        self.scenarios = []
        self.checksums = []
        self.exercises = 0
        self.table = []
        self.inside = False
        self.cell = None

    def handle_starttag(self, tag, attrs):
        info = dict(attrs)
        if "practice-check" in info.get("class", "").split():
            if "data-exclude-editorial" not in info:
                raise ValueError("practice exercise lacks its separate text boundary")
            self.exercises += 1
        if "data-comparison-sha256" in info:
            self.checksums.append(info["data-comparison-sha256"])
        if tag == 'figure' and 'example-lab' in info.get('class', '').split():
            self.inside = True
            self.count += 1
        if "data-loss-grid" in info:
            self.grids.append(json.loads(info["data-loss-grid"] or "null"))
        if tag == 'a' and 'download' in info and info.get('href', '').endswith('/retention.csv'):
            self.scenarios.append(info['href'])
        if not self.inside:
            return
        if tag == 'a' and 'download' in info:
            self.links.append(info['href'])
        elif tag == 'tr':
            self.table.append([])
        elif tag in ('td', 'th'):
            self.cell = ''

    def handle_data(self, text):
        if self.cell is not None:
            self.cell += text

    def handle_endtag(self, tag):
        if tag in ('td', 'th') and self.cell is not None:
            self.table[-1].append(self.cell)
            self.cell = None
        elif tag == 'figure':
            self.inside = False


def as_displayed(value):
    try:
        number = float(value)
    except ValueError:
        return value
    if not math.isfinite(number):
        raise ValueError('nonfinite comparison value')
    return format(number, '.7g')


def check_grid(file, grids):
    """Match the scenario explorer, including every slider stop, to its CSV."""
    expected = []
    with file.open(encoding="utf-8", newline="") as src:
        for row in csv.DictReader(src):
            power = round(100 * float(row['Target']))
            group = [power, int(row['Minimum']), int(row['Groups'])]
            if not expected or expected[-1][:3] != group:
                expected.append(group + [[]])
            values = expected[-1][3]
            if abs(100 * float(row['Loss']) - len(values)) > 1e-8:
                raise ValueError('incomplete or unordered scenario series')
            values.append([int(row['MeanPlan']), float(row['MeanChance']),
                           int(row['JointPlan']), float(row['JointChance'])])
    powers = {row[0] for row in expected}
    if len(powers) != len(expected) or 80 not in powers or any(len(row[3]) != 31 for row in expected):
        raise ValueError('incomplete power grid')
    if grids != [expected]:
        raise ValueError('interactive scenarios differ from downloadable results')


def check_one(page, source, docs):
    ex = Exercise()
    ex.feed(page.read_text(encoding='utf-8'))
    files = {Path(h).name: (page.parent / h).resolve() for h in ex.links}
    required = {'example.R', 'observations.csv', 'comparison.csv', 'comparison.png'}
    if ex.count != 1 or len(ex.links) != 4 or set(files) != required:
        raise ValueError('expected one exercise with four downloads')
    if len({file.parent for file in files.values()}) != 1:
        raise ValueError('downloads have different example directories')
    for file in files.values():
        file.relative_to((docs / 'examples').resolve())
        if file.stat().st_size == 0:
            raise ValueError(f'empty download {file.name}')
    if ex.exercises != source.read_text(encoding="utf-8").count('class="practice-check"') or ex.exercises > 1:
        raise ValueError('missing or duplicate practice exercise')
    if ex.checksums and ex.checksums != [hashlib.sha256(files['comparison.csv'].read_bytes()).hexdigest()]:
        raise ValueError('recheck the worked answer against the changed comparison table')
    with files['comparison.png'].open('rb') as png:
        if png.read(8) != b'\x89PNG\r\n\x1a\n':
            raise ValueError('invalid figure format')
    with files['observations.csv'].open(encoding='utf-8', newline='') as f:
        rows = csv.reader(f)
        if not next(rows, []) or not next(rows, []):
            raise ValueError('missing example data')
    with files['comparison.csv'].open(encoding='utf-8', newline='') as f:
        rows = list(csv.reader(f))
    if len(rows) < 3 or len(rows[0]) < 2:
        raise ValueError('comparison needs two or more observations')
    expected = [rows[0]] + [row[:1] + [as_displayed(v) for v in row[1:]] for row in rows[1:]]
    if expected != ex.table:
        raise ValueError('visible table differs from downloadable results')
    code = files['example.R'].read_text(encoding='utf-8').strip()
    if not code or code not in source.read_text(encoding='utf-8'):
        raise ValueError('download does not match the code in the article')
    folder = files['example.R'].parent
    if ex.grids or ex.scenarios or 'retention.csv' in code:
        scenarios = folder / 'retention.csv'
        if [(page.parent / h).resolve() for h in ex.scenarios] != [scenarios]:
            raise ValueError('missing or misplaced scenario data')
        check_grid(scenarios, ex.grids)
    return folder


def check_packages(code, packages):
    """Check direct imports and namespace calls in the downloadable exercise."""
    # Also handle optional calls in interactive branches. Package roles and
    # matching estimands are reviewed separately when editing the lesson.
    lines = re.sub(r"(?m)^\s*#.*$", "", code)
    imported = set(re.findall(
        r"""(?<![\w.])(?:library|require|requireNamespace)\(\s*["']?([A-Za-z][\w.]*)""",
        lines,
    ))
    qualified = set(re.findall(r"(?<![\w.])([A-Za-z][\w.]*)::", lines))
    names = imported | qualified
    missing = names - packages.keys()
    if missing:
        raise ValueError(f"add versions to examples/packages.csv for {sorted(missing)}")
    if not any("github.com/cttir/" not in packages[name].lower() for name in names):
        raise ValueError("the example needs a compatible external R package")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--docs', type=Path, default=Path('docs'))
    args = parser.parse_args()
    with Path("examples/packages.csv").open(encoding="utf-8", newline="") as file:
        packages = {row["package"]: row["source_snapshot"]
                    for row in csv.DictReader(file) if row["version"].strip()}
    seen = set()
    errors = []
    for path in articles(Path.cwd()):
        try:
            folder = check_one(args.docs / path.with_suffix('.html'), path, args.docs)
            check_packages((folder / "example.R").read_text(encoding="utf-8"), packages)
            if folder in seen:
                raise ValueError('example folder already used by another article')
            seen.add(folder)
        except (ValueError, OSError, KeyError) as error:
            errors.append(f'{path}: {error}')
    for message in errors:
        print(message)
    print(f'{len(seen)} complete exercises, {len(errors)} errors')
    return int(bool(errors) or not seen)


if __name__ == '__main__':
    raise SystemExit(main())

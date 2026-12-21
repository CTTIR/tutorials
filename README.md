# #tutorials — Statistics & Bioinformatics

Tutorials and worked examples in statistics and bioinformatics, with
R code throughout.

**Live site:** <https://cttir.github.io/tutorials/>

## Site structure

The top-level navigation is organised around four pillars:

- **Tutorials** — 23 topic areas, twelve workflows, a package directory and a full topic
  index at `tutorials.qmd`.
- **Applications** — interactive resources: the decision tree
  (wizard + static chart) and 16 teaching apps plus guides to 28 package interfaces.
- **Overview** — `overview.qmd`: every tutorial in one place,
  filterable by topic and label, plus a tag-similarity network graph
  in which each node is a tutorial and edges link tutorials sharing
  ≥ 2 tags. Click a node to jump straight to the tutorial.
- **About** and **Impressum** — author and legal notice
  (per § 5 TMG).

Tutorials with enough related material show a **Related tutorials** block
at the bottom — the three closest tutorials by tag-Jaccard similarity,
with a link back to the network graph for further exploration.

## What’s here

- 1,898 method and workflow pages, 30 decision guides and 44 Shiny guides.
- [Find a method by package](https://cttir.github.io/tutorials/methods.html) covers 43 public R packages, with worked examples and links to alternative approaches.
- The 47 exercises labelled **(simulation)** check the R interface and analyse artificial observations locally. External applications, models and devices are outside those calculations.
- [Twelve learning paths](https://cttir.github.io/tutorials/workflows.html) connect the methods and explain which checks belong at each stage.
- Each article has a downloadable R script, numeric inputs, comparison table and figure. A companion exercise illustrates a related question using its own data. Some original examples require optional dependencies, external data or a longer computation.
- Interactive charts use the same numerical tables as their static counterparts. Selected matrix and image examples also have a grid view and a median-centred display.

The [topic registry](_data/topics.yml) lists the topic names. See the [example package versions](examples/packages.csv) for the R environment used by the separate downloadable exercises. Scripts adapt publicly available package examples and use synthetic or demonstration data.

## Building locally

The site is built with [Quarto](https://quarto.org). The legacy `renv.lock` covers part of the collection. Install additional packages as specified in the relevant article. The render hooks also need Python 3
and Node.js. CI uses Node 24 LTS for Pagefind and Lighthouse; Node 20 has
reached end of life.

```bash
# Restore the baseline R environment
Rscript -e 'renv::restore()'

# Live preview (incremental, watches source files)
quarto preview

# Full render to docs/
quarto render
```

## Quality checks

```bash

# Check rendered internal pages, fragments and referenced assets
python scripts/check_site.py docs
python -m unittest discover -s tests -p 'test_*.py'

# Decision-tree wizard state-machine tests
node --test scripts/wizard-test.mjs

# Check visible dates, article bodies, examples and site resources
python -m pip install lxml==6.0.2
python scripts/check_articles.py --paragraphs --report vgwort_audit.csv
python scripts/check_examples.py
python scripts/check-no-counting-pixels.py
```

Pull requests render the site and run the same checks as main. The link gate covers local URLs. Deployment uses the Pages artifact built from source on main.

## Adding an article

Place a method page in `tutorials/<category>/<slug>.qmd`. For decision guides use `decision-tree/` and for application guides use `shiny/`. Set `date` to the creation date and `date-modified` to the latest revision in ISO format. Preserve the original date when revising an existing page.

Write at least 1,800 characters of coherent prose, including spaces, with a collection target near 3,000 and a standard deviation near 1,000. The rendered check excludes navigation, headings, dates, code, formulae, bibliographies, figures and tables. A second check requires at least 1,800 characters in distinct prose paragraphs alone. List items, link text, short labels and repeated paragraphs do not count towards this minimum. Length is an editorial measure. It does not certify eligibility for a payment.

State the method, assumptions, alternatives, units, comparison and interpretation. Use a public example or simulate data locally with a recorded seed. Include complete R code for the exercise and the four local files in its own folder under `examples/`. For a package-specific lesson, pass the same data or fitted object to a well-established package in the field. Explain what each tool contributes. Match the estimand, units, direction, missing-data policy and numerical tolerance for direct comparisons. Distinguish an independent calculation from two interfaces to the same numerical engine. A chart alone cannot verify a method. Record direct dependencies and their versions in `examples/packages.csv`. Check claims against the actual output, including warnings. Keep private data, project identifiers and local paths out of the sources and downloads.

Run `python scripts/build_indexes.py` before a full render when adding or removing pages. Quarto runs the graph, related-links and search index builders. Test keyboard operation, download links, static fallbacks, and narrow and wide layouts.

## Citation

If you use this tutorial collection in teaching, research, or other written work, please cite it as:

```bibtex
@misc{heller2026tutorials,
  author       = {Heller, R.},
  title        = {{\#}tutorials: Comprehensive Tutorials in Statistics and Bioinformatics with {R}},
  year         = {2026},
  howpublished = {\url{https://cttir.github.io/tutorials/}},
  note         = {CTTIR project}
}
```

## Licence

The prose of these tutorial materials is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); all code (scripts, chunks, examples) is licensed under the [MIT License](LICENSE-CODE.md).

## Use of LLM tools

Where applicable, LLM tools were used for narrowly defined, non-authorial tasks:
copyediting, prose refinement, Markdown/LaTeX formatting, boilerplate scaffolding
(such as CI configurations and build scripts), and code refactoring. Tools included
[Chat AI](https://kisski.gwdg.de/leistungen/2-02-llm-service/), the KISSKI
(GWDG) service, and self-hosted **Mistral Small (24B, Apache-2.0)** served through
a local **vLLM architecture** on an Ubuntu Linux workstation with Intel
processors and NVIDIA GPUs. Self-hosted use also includes models that were
further trained (fine-tuned) or weight-edited in-house for specific tasks.
All self-hosted models ran locally, with no data sent to third parties.

All scientific claims, methodological choices, analyses, interpretations and
conclusions remain the authors' own. Where applicable, LLM-generated material
must be reviewed and revised before inclusion, and references must be verified
against their DOI, arXiv ID or ISBN.

Local software setup: vLLM with Python/PyTorch, plus R and RStudio.

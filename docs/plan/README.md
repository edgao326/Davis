# Implementation plan

Four parts, done in order. Each part ends with a working, tested state and a short review by the
project owner. Each part file is a complete brief for the model that implements it.

| Part | File | Delivers | Verified by |
|---|---|---|---|
| 1 | `part-1-engine.md` | Everything without a window: numerics, formula language, data model, live analyses, undo, file formats, command-line tool | Unit tests against NumPy/SciPy reference values |
| 2 | `part-2-shell-and-tables.md` | The app: window, sidebar, tabs, inspector, commands, menus, palette; table, matrix and note editors; import and export of data | Tests of the UI logic + snapshots checked against the UI spec |
| 3 | `part-3-figures-and-analysis.md` | The plot engine and figure editor; every 2D and matrix plot type; the analysis tab with live preview; figure export | Scene tests, exported files, snapshots |
| 4 | `part-4-learn-python-release.md` | Welcome, tutorials, samples, handbook; Python; legacy project import; polish; packaging | Automated tutorial and sample runs, link checks, release build |

Each part depends on all earlier parts. Do not start a part before the previous one is reviewed.

## Davis 2.0 · Student-friendly analysis

The upgrade builds on the shipped app and post-1.0 additions, not just the original four parts.
These briefs define the first-release scope and the parallel implementation tracks:

1. [OriginPro gap analysis and student priorities](davis-2/00-gap-analysis.md)
2. [Workspace, function bar and analysis UX](davis-2/01-ux-direction.md)
3. [Implementation pieces, dependencies and acceptance checks](davis-2/02-build-pieces.md)

Track implementation in [Status](STATUS.md#davis-20).

## Documents and who needs them

| Document | Part 1 | Part 2 | Part 3 | Part 4 |
|---|---|---|---|---|
| `AGENTS.md` | read | read | read | read |
| `00-prototype-analysis.md` | skim | skim | skim | read |
| `01-product-design.md` | read | read | read | read |
| `02-ui-design.md` | — | **study** | **study** | read |
| `03-architecture.md` | **study** §1–9 | **study** §1–5, 10, 12 | **study** §4, 6, 8, 11 | **study** §9.3, 12, 13 |
| `04-instruction-and-samples.md` | — | §5 | §5 | **study** |
| `docs/mockups/` | — | look | look | look |

## How to run a part with a cheaper model

Give the model this prompt, with N filled in:

> You are implementing Part N of the Davis project in this repository. Read `AGENTS.md`, then
> `docs/plan/README.md`, then `docs/plan/part-N-….md` and every document it tells you to read.
> Work through the milestones in order. For each milestone: implement it, run its acceptance
> checks, fix until they pass, update `docs/plan/STATUS.md`, and commit. Do not start the next
> milestone until the current one passes. Follow the rules in `AGENTS.md` exactly. If something
> in the documents is ambiguous, choose the simplest reading and record it under "Deviations".
> If a check fails after three real attempts, stop and record it under "Blocked".

Practical advice:

- **One milestone per session.** A fresh session starts by reading `AGENTS.md`, the part file and
  `STATUS.md`; the code and the tests carry the rest. This keeps each session small enough for a
  cheaper model to stay accurate.
- **The tests are the contract.** Reference values live in
  `reference/numerics/numeric-goldens.json`; the part files say which group covers which
  function. A model that changes a reference value or a tolerance has failed the milestone.
- **UI milestones are judged on pictures.** `Scripts/snap.sh` writes PNGs; the model must look at
  them and compare against `docs/02-ui-design.md` §20 and the mockups before claiming done. If
  the model cannot view images, the owner reviews the snapshots.

## Review after each part (for the owner)

| After | Run | Look for |
|---|---|---|
| Part 1 | `Scripts/test.sh` · `swift run DavisTool demo` | All tests pass; the demo prints the two fits with the numbers listed in `part-1-engine.md` §3 |
| Part 2 | `Scripts/bundle.sh && open build/Davis.app` | Make a table, type and paste data, set roles, add a formula column, import a CSV, save, reopen. Compare the window with `docs/mockups/01-main-window.png` |
| Part 3 | the app | Plot each type from the Plot gallery; fit a Gaussian; change a data value and watch the fit follow; export PDF and open it in Preview |
| Part 4 | the app from the DMG | Do tutorial 1 by hand and tutorial 4 with Do It for Me; open every sample; search the handbook; run a Python script (if Python is installed) |

## What is deliberately not in these four parts

3D plots, Origin and Excel import, translations, Quick Look previews, automatic updates, a bundled
Python. The architecture leaves room for each (`01-product-design.md` §4).

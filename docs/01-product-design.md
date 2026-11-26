# 01 · Product design

Working name: **Davis** (placeholder — it lives in one constant, `Brand.swift`, and in
`Scripts/bundle.sh`; rename there). A native macOS application for scientific data analysis and
visualisation, redesigned from SciDAVis 2.8.

## 1. Decisions already taken (by the project owner)

| Question | Decision |
|---|---|
| Platform and stack | **Native macOS**: SwiftUI with AppKit where SwiftUI is not enough |
| Scope of version 1 | **Focused**: tables, matrices, all 2D plot types, heatmap/contour, full fitting and analysis, notes, project explorer, instruction and samples. **Deferred**: 3D plots, Origin import |
| Scripting | **Formula language + Python** |
| Execution | Four parts, implemented by a cheaper model from the briefs in `docs/plan/` |

## 2. Who it is for

A working scientist or student with measurement data in a text file or a spreadsheet, who wants
to look at it, fit a model, and leave with a figure fit for a paper — without writing code, and
without learning a large program. Sessions are short and repeated: import, plot, fit, export.

## 3. Design principles

1. **The data and the figure are the interface.** Chrome stays quiet. No decoration.
2. **One window, no modal editing.** Select a thing; its properties are in the inspector; changes
   apply immediately and can be undone.
3. **Nothing is hidden behind the active window.** One fixed menu bar holds every command.
   Frequent commands are also in the toolbar and context menus; all are in the command palette.
4. **Analysis is a recipe, not a snapshot.** A fit or a filter remembers its inputs and
   parameters, updates when the data changes, and can be reopened and adjusted.
5. **Teach in place.** Samples, tutorials and the handbook ship in the app. Empty states say what
   to do next. A control that cannot be used says why.
6. **A figure on screen is the figure on paper.** Figures have a physical size; export is exact.
7. **Calm defaults.** Good typography, colour-blind-safe palette, thin lines, no chartjunk.

## 4. Scope of version 1

**Keep** (same capability, new interaction)

| Area | Included |
|---|---|
| Project | Folders; tables, matrices, figures, notes; rename, duplicate, delete, move; find |
| Tables | Column types (numeric, text, date-time, month, day); roles (X, Y, Z, X error, Y error, label); comments; masks; formulas; sort; normalize; fill with row numbers / random values; go to cell; statistics on columns and rows |
| Import / export | Delimited text with preview and options; paste; drag and drop. Export CSV/TSV, LaTeX table |
| Matrices | Dimensions, coordinates, formula, transpose, mirror, invert, determinant, table ↔ matrix, import image as intensity matrix |
| 2D plots | Line, scatter, line + symbol, drop lines, spline, steps, columns, bars, area, pie, vectors (XYXY, XYAM), histogram, stacked histogram, box plot, error bars, function plots (Cartesian, parametric, polar) |
| Matrix plots | Heatmap, contour lines, filled contour, grayscale map |
| Figure editing | Four axes per layer, linear/log scales, tick and label formats, grids, legend, text, lines, arrows, images, time stamp, multi-layer layouts |
| Tools | Pointer, zoom, pan, data reader, range selector, move point, mask point, translate curve, peak picker |
| Analysis | Everything in §4 of the prototype analysis except plugin fits |
| Notes | Text notes; Python scripts |
| Export figures | PDF (vector), SVG, PNG; copy to clipboard; print |

**New in the redesign**

- Live formulas and live analysis (principle 4).
- Structured results with copy as text / Markdown / LaTeX.
- Selection statistics in the status bar (count, mean, SD, min, max, sum).
- Figure size presets for journals; figure themes replace templates.
- Command palette.
- Built-in handbook, six guided tutorials, ten sample projects.
- Import of legacy `.sciprj` projects (tables fully; graphs best effort).

**Deferred to a later version** (designed so they can be added without restructuring)

- 3D plots (surface, wireframe, bars, scatter, trajectory, ribbon).
- Origin (`.opj`) and QtiPlot (`.qti`) import; Excel `.xlsx` import.
- Translations (strings are written through `String(localized:)` from day one).
- Quick Look preview of project files; automatic updates.
- Bundling a private Python (the bridge design does not change when this is added).

**Dropped on purpose**

| Legacy feature | Why |
|---|---|
| Floating child windows, cascade/tile, hide/minimize states | Replaced by tabs and a split |
| Toolbars menu, lock toolbars, Qt style and colour-scheme pickers | One system-standard toolbar |
| "Choose Help Folder", "Download Manual" | Help is built in |
| Search for Updates over HTTP | Out of scope for v1 |
| Compiled fit plugins (`.so`) | User-defined fit functions cover it without loading native code |
| Templates for tables/matrices/graphs | Figure themes + Duplicate cover the real use |
| Scripting-language switch (muParser / Python) | Formulas always use the formula language; scripts are always Python |
| Pie "3D" look, shadowed text frames | Decoration |

## 5. Information architecture

```
Project (one document window, one .davis file)
├── Folders
│   ├── Table        columns × rows, column roles, formulas
│   ├── Matrix       z(i,j) with x/y coordinates
│   ├── Figure       page → layers → axes, series, legend, annotations
│   └── Note         text or Python script
├── Analyses         live recipes; each belongs to the table/figure it was made from
└── Results          log of analysis results
```

Three permanent regions and one optional one:

| Region | Answers | Legacy equivalent |
|---|---|---|
| **Sidebar** (left) | What is in this project? | Project Explorer + Windows menu |
| **Editor** (centre, tabs, optional split) | What am I looking at? | MDI windows |
| **Inspector** (right) | What can I change about the selection? | Every "Options/Details" dialog |
| **Panel** (bottom, optional) | What happened? | Results Log, Scripting Console |

## 6. Vocabulary (legacy → new)

| Legacy | New | Note |
|---|---|---|
| Graph / MultiLayer / Plot window | **Figure** | One word |
| Layer | **Layer** (shown as "Panel" in layout presets) | |
| Curve | **Series** | |
| Plot designation | **Role** | X, Y, Z, X error, Y error, Label, None |
| Worksheet / Table / Spreadsheet | **Table** | |
| Note / Script | **Note** (text) / **Script** (Python) | |
| Results Log | **Results** | |
| Fit Wizard | **Custom Fit** | |
| Plot details, Axes dialog, Add/Remove curves | **Inspector** | |
| Set Column(s) As | **Role** picker | |
| Assign Formula + Recalculate | **Formula** (live) | |
| Project Explorer | **Sidebar** | |

## 7. Quality bar

- Opens a 1,000,000-row table and scrolls it smoothly.
- A fit of 100,000 points returns in well under a second.
- Every figure exports to vector PDF with text as text.
- Light and dark appearance, keyboard access to every command, VoiceOver labels on all controls.
- No modal alert for anything the user can fix in place.

## 8. Licensing note (needs the owner's decision before publishing)

SciDAVis is GPL-2.0-or-later and its handbook is GNU FDL. The plan copies **no** legacy code and
writes new handbook text and new sample data, so the new app is not bound by those licences.
Two things in `reference/` are upstream material kept for study only and must not ship in the app
unless the app adopts compatible licences: `reference/handbook-src/` and `reference/samples/`.

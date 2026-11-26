# 00 · Prototype analysis: SciDAVis 2.8 (macOS)

What the shipped prototype is, what it does, and what is wrong with it. Everything here is
tagged by where it comes from:

- **[dmg]** read from `scidavis-2.8-mac-dist.dmg` (static inspection with REA + system tools).
- **[upstream]** read from the public source repository the binary itself points to
  (`github.com/highperformancecoder/scidavis`); not part of the dmg.
- **[inferred]** my reading of the evidence, not a direct observation.

Raw evidence is in `reference/` (see `reference/README.md`).

## 1. How it was inspected, and the limits

| Step | Result |
|---|---|
| REA `inspect_artifact` on the dmg | Complete inventory: 7,687 files, 313 directories, 24 symlinks, no integrity contradictions (evidence `ev_2a1e401c…`, inventory `ev_d47d8e93…`). |
| REA `inspect_macho` on `Contents/MacOS/scidavis` | x86_64 only, min macOS 10.13, 16 linked libraries, **12,756 exported symbols — not stripped** (evidence `ev_73ac88c8…`). |
| Symbol demangling | 502 classes; 222 belong to the application (list in `reference/legacy/classes.txt`). |
| Translation sources shipped in the bundle (`*.ts`) | 109 UI contexts, **2,557 user-visible strings with source file and line** — the complete text of every menu, dialog and message (`reference/legacy/ui-strings.json`). |
| Strings of the executable | Fit formulas, file-format tokens, settings keys, URLs, embedded resource names. |

Limits, stated plainly:

- **No decompilation.** No Ghidra/Hopper/IDA is installed, so algorithms were not read from code.
  Behaviour is derived from symbols, strings and the handbook. Numeric conventions in the new
  design are therefore **defined fresh and tested against NumPy/SciPy**, not claimed to match
  the prototype bit for bit.
- **The app was not run.** It is Intel-only and this Mac has no Rosetta. The look of the legacy
  UI comes from upstream handbook screenshots (`reference/screenshots/`), which are older than
  version 2.8 but show the same windows and dialogs named in the 2.8 strings.

## 2. What is in the package [dmg]

| Item | Finding |
|---|---|
| Bundle | `scidavis.app`, id `net.sourceforge.scidavis`, "Created by Qt/QMake", Qt 5.15.2 |
| Executable | 8.8 MB C++ binary; links GSL (numerics), muParser (formulas), QtSvg, QtOpenGL + gl2ps (3D and vector export), QtPrintSupport, zlib, embedded Python 3.9 |
| Size | 320 MB installed: 156 MB private Python 3.9 + PyQt5 under `Resources` (6,873 `.py`/`.pyc` files), 100 MB under `MacOS`, 60 MB Qt frameworks |
| Scripting | `PYTHONHOME` is hard-coded to `/Applications/scidavis.app/Contents/Resources` in `Info.plist` — Python scripting only works if the app sits in `/Applications` |
| Languages | 12 translations (cs, de, es, fr, ja, pl, pt-BR, ru, sv, zh-CN, zh-TW) |
| **Manual** | **Not included.** The app looks for `/usr/share/doc/scidavis/manual/index.html`; otherwise Help offers "Choose Help Folder…" and "Download Manual" (a SourceForge URL) |
| **Samples** | **None included.** No project, data file or template ships with the app |
| Icons | ~200 embedded bitmap icons, mostly 16-pixel XPM |

The handbook and three tutorial projects exist only upstream [upstream]; copies are in
`reference/handbook-src/` and `reference/samples/`.

## 3. Product model [dmg + upstream]

A **project** (`.sciprj`, optionally gzip) holds **folders** of **windows**:

| Object | Class(es) | What it is |
|---|---|---|
| Table | `Table`, `future::Table`, `Column`, `TableView` | Spreadsheet. Columns have a type (Numeric, Text, Month, Day, Date & Time), a plot role (X, Y, Z, X Error, Y Error, None), a comment and an optional formula. Cells can be masked. |
| Matrix | `Matrix`, `future::Matrix`, `MatrixView` | Grid of Z values with X/Y coordinate ranges and a formula in `i, j, x, y`. |
| Graph | `MultiLayer`, `Graph`, `Plot`, `Legend`, `ArrowMarker`, `ImageMarker`, … | A page of one or more **layers**; each layer is a 2D plot with up to four axes, curves, legend, text, arrows, images. |
| 3D graph | `Graph3D` (Qwt3D) | Surface, wireframe, bars, scatter, trajectory, ribbon. |
| Note | `Note`, `ScriptEdit` | Text that can also be executed as a script. |
| Results log | part of `ApplicationWindow` | Plain-text history of analysis results. |

Plots are linked to tables: editing a table updates every curve that uses it; deleting a column
removes its curves ("Depending Graphs" in the explorer menu).

## 4. Feature inventory [dmg]

**Plot types.** Line, Scatter, Line + Symbol, Vertical Drop Lines, Spline, Horizontal/Vertical
Steps, Vertical/Horizontal Bars, Area, Pie, Vectors XYXY / XYAM, Box Plot, Histogram, Stacked
Histogram, panels (2 vertical, 2 horizontal, 4, stacked). From a matrix: Contour + Color Fill,
Contour Lines, Gray Scale Map, plus eight 3D styles. Function plots: Cartesian, parametric, polar.

**Figure editing.** Up to four axes per layer (linear or logarithmic, inverted, numeric / text /
day / month / time / date labels, label formula), major and minor ticks and grids, canvas frame,
legends, rich-text labels, arrows, lines, images, time stamp, error bars (column, percent of data,
standard deviation), layer arrangement (rows × columns, gaps, margins).

**Interactive tools.** Pointer, Zoom In/Out, Rescale to Show All, Screen Reader, Data Reader,
Select Data Range, Move Data Points, Remove Bad Data Points, Translate curve, multi-peak picker.

**Analysis.** Column and row statistics; sort; normalize; FFT (forward/inverse); FFT filters (low,
high, band pass, band block); smoothing (Savitzky–Golay, moving average, FFT); interpolation
(linear, cubic, Akima); integration; differentiation; correlation, autocorrelation, convolution,
deconvolution; matrix invert, determinant, transpose, mirror.

**Curve fitting.** Linear, polynomial (order 1–9), exponential decay (1–3), exponential growth,
Boltzmann, Gauss, GaussAmp, Lorentz, multi-peak, user-defined expressions, compiled plugin
functions. Three algorithms, four weighting modes. Exact formulas: `reference/legacy/fit-models.md`.

**Formulas.** muParser expressions with 46 functions and a conditional operator (`reference/legacy/formula-functions.md`),
`col()`, `tablecol()`, `cell()`, row index `i`.

**Scripting.** Python API over tables, matrices, graphs, layers, fits, folders
(`reference/legacy/scidavisrc.py`).

**Files.** Opens `.sciprj`, `.sciprj.gz`, QtiPlot `.qti`, Origin `.opj/.ogm/.ogw/.ogg`, ASCII.
Templates for tables, matrices, 2D and 3D graphs. Exports images, PDF, SVG, EPS, ASCII, TeX tables.

## 5. Legacy interface [dmg + upstream screenshots]

- **MDI workspace.** Every table, graph, note and matrix is a small window floating inside the
  main window, with its own minimize/maximize/hide state. About 35 main-window methods deal only
  with these windows (cascade, hide, resize, geometry, activate, window menus…).
- **A menu bar that changes.** 14 top-level menus; which ones exist depends on the active window
  (`menus-default-en.menudat` vs `menus-with-graph-en.menudat` in `reference/legacy/`).
- **Seven toolbars** (File, Edit, Graph, Plot, Table, Matrix Plot, 3D Surface) of 16-pixel icons.
- **Three docks.** Project Explorer (folder tree + window list), Results Log, Scripting Console.
- **Modal dialogs for all editing.** 35 dialog classes. The largest: Plot details (168 strings),
  Preferences (127), Fit Wizard (87), Axes (80), 3D options (67).
- **One class does everything.** `ApplicationWindow` exports 459 members (417 distinct method
  names) and owns 652 UI strings.

## 6. What is wrong with it, and what the redesign does about each

| # | Observation | Evidence | Consequence for the new design |
|---|---|---|---|
| 1 | Help is not in the box; the user must download a manual and point the app at a folder | Help strings, hard-coded doc path [dmg] | Handbook, tutorials and function reference are built in and searchable |
| 2 | No sample to start from | Inventory [dmg] | Ten sample projects and six guided tutorials ship with the app |
| 3 | Floating child windows; much UI exists only to manage them | ~35 window-handling methods [dmg] | One window: sidebar, tabbed editors with an optional split, inspector |
| 4 | Menus appear and disappear with the active window | The two menu trees [upstream] | One fixed menu bar; unavailable items are disabled |
| 5 | Editing a figure means opening a modal dialog, changing, applying, closing | 35 dialog classes [dmg] | Click the element; edit it live in the inspector |
| 6 | Errors are blocking alerts that scold ("You must select exactly one column for plotting!") | 168 strings end in "!" [dmg] | Actions are disabled with a reason; problems are shown inline |
| 7 | Analysis results are frozen copies; formulas need a manual "Recalculate" | Fit tables, `Recalculate` action [dmg] | Analyses and formulas are live: they update when the data changes, and stay editable |
| 8 | Results Log is one block of plain text | Log strings [dmg] | Structured result cards that can be copied as text, Markdown or LaTeX |
| 9 | Two overlapping preference systems, 100+ settings keys | `settings-keys.txt` [dmg] | One small Settings window; figure defaults live in themes |
| 10 | 320 MB, Intel only, Python tied to an install path | Bundle facts [dmg] | Native arm64 app of a few MB; Python is optional and external |
| 11 | Dated visuals: bitmap icons, default plot style with heavy fonts and boxed legend | Screenshots [upstream] | System controls and SF Symbols; a restrained default figure style |

## 7. What is worth keeping

- The **data model**: project → folders → tables / matrices / graphs / notes, with column roles
  (X, Y, Z, errors). It is simple and scientists already think this way.
- **Plots stay linked to tables.**
- The **breadth of the 2D plot types and the analysis toolbox** — small, complete, well chosen.
- The **formula language** and its function list, so existing users' formulas keep working.
- **Layers** as the way to build multi-panel figures.
- The **tutorial sequence of the handbook** (first plot → function plot → customise → analyse).

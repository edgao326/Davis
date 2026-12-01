# 04 · Instruction and samples

The prototype ships no manual and no sample (`00-prototype-analysis.md` §2): Help asks the user
to download a manual and choose its folder. In the redesign, learning the app is part of the app.

## 1. Five layers

| Layer | When it helps | Where |
|---|---|---|
| **Welcome** | First minute | Window at launch |
| **Guided tutorials** | First hour: do a real task with the app watching | Guide bar inside the project window |
| **Samples** | "Show me one that already works" | Welcome ▸ Samples, File ▸ Open Sample |
| **Help in place** | The moment of doubt | Tooltips, empty states, hints, the function browser, ⓘ buttons |
| **Handbook** | Looking something up | Help ▸ Davis Handbook (⌘?), command palette |

One rule ties them together: **every explanation can be acted on**. A handbook page can open the
sample it talks about; a tutorial step can do itself; a disabled command says what it needs.

## 2. Welcome window

760 × 520, not resizable, shown at launch when no project is reopened (and from
Window ▸ Welcome to Davis). Mockups: `docs/mockups/03-welcome.png`, `04-welcome-learn.png`.

| Area | Content |
|---|---|
| Left column (240) | App name and version · three plain rows, each a glyph and a label with no button chrome: New Project, Open…, Import Data… · a hairline · **Recent** (up to 6: name, with the folder under it in secondary text) |
| Right, segmented **Learn** | The six tutorials as rows: title, one-line description, duration, a checkmark when completed · "Open the Handbook" |
| Right, segmented **Samples** | Grid of cards, three per row: thumbnail (a real figure from the sample), title, one tag |
| Footer | Checkbox "Show this window at launch" |

Clicking a tutorial opens a new project window with the guide bar. Clicking a sample opens a
**copy** as an untitled project — the bundled original can never be changed.

## 3. Guided tutorials

### 3.1 How a tutorial runs

- A 44 pt **guide bar** sits under the tab bar: step counter, the step's instruction in one
  sentence, and on the right `Details ⌄`, `Do It for Me`, `‹`, `›`, `✕`.
- **Details** expands the bar downward to show a few more sentences (and a picture if needed).
- The app **checks each step itself** by looking at the project. When the check passes, the step
  shows a checkmark and `›` becomes the default button; it does not jump ahead on its own.
- **Do It for Me** performs the step through the normal commands, as one undoable action, so the
  user sees exactly what the step does and can undo it and try by hand.
- Leaving (`✕`) keeps the project. Progress is remembered per tutorial.
- No overlays, arrows, dimming or pop-up tips. The instruction names the place in words, the way
  menus are written everywhere else: **Analysis ▸ Quick Fit ▸ Linear**.

### 3.2 Format

One JSON file per tutorial in `Resources/Tutorials/`:

```json
{ "id": "first-plot", "title": "Your first plot", "summary": "Enter a few values and plot them",
  "minutes": 5, "start": { "kind": "emptyProject" },
  "steps": [
    { "id": "new-table", "title": "Make a table",
      "text": "Choose **New ▸ Table** in the toolbar, or press ⌘T.",
      "details": "A table holds your numbers in columns. Each column has a role …",
      "check": { "kind": "itemExists", "item": "table" },
      "perform": "createTable" } ] }
```

`start` is `emptyProject` or `{ "kind": "sample", "id": "…" }`. `check.kind` is one of:

| Check | Passes when |
|---|---|
| `itemExists(item)` | A table / matrix / figure / note exists |
| `tableHasNumbers(columns, rows)` | Some table has at least that many numeric columns and filled rows |
| `tableHasRows(rows)` | Some table has at least that many rows |
| `formulaColumns(count)` | At least that many columns are driven by formulas |
| `columnHasRole(role)` | Some column has the role |
| `columnHasFormula` | Some column is driven by a formula |
| `figureHasSeries(kind?)` | A figure has a series (of that kind) |
| `functionSeriesExists` | A figure has a function series |
| `seriesHasErrorBars` | A series shows error bars |
| `axisTitlesSet` | Bottom and left axis titles are not empty |
| `figureTitleSet` | A layer title is not empty |
| `analysisExists(type)` | A live analysis of that type exists and succeeded |
| `fitUsesWeighting` | A fit has weighting other than none |
| `figureSizeIs(preset)` | A figure has that size preset |
| `tableImported` | A table was created by import in this session |
| `figureExported` | A figure was exported in this session |
| `manual` | The user presses `›` |

`perform` names a function in `TutorialActions.swift` that runs commands. Checks are pure
functions of the project and workspace state and are unit-tested.

### 3.3 The tutorials

**1 · Your first plot** — 5 min, empty project (the handbook's first tutorial, same numbers).

| Step | Instruction | Check |
|---|---|---|
| 1 | Choose New ▸ Table, or press ⌘T. | `itemExists(table)` |
| 2 | Type these seven pairs into the two columns (or paste them): 1 → 4.2, 2.2 → 3.1, 3 → 1.7, 4.5 → −2.1, 5.2 → −3.2, 7.1 → −1.2, 8.2 → 0.5. | `tableHasNumbers(2, 7)` |
| 3 | Look at the column headers: the first column is **X**, the second **Y**. The role decides how a column is plotted. | `manual` |
| 4 | Click the header of the second column, then choose Plot ▸ Scatter. | `figureHasSeries(scatter)` |
| 5 | Double-click each axis title and name them "X values" and "Y values". | `axisTitlesSet` |
| 6 | In the inspector, under Axes, give the figure a title. | `figureTitleSet` |
| 7 | Choose File ▸ Export ▸ Figure… and save a PDF. | `figureExported` |

**2 · Import a data file** — 5 min, empty project; uses `SampleData/decay-european.csv`
(semicolons and decimal commas, to show what the import sheet detects).

| Step | Instruction | Check |
|---|---|---|
| 1 | Choose Import in the toolbar and pick the sample file (Do It for Me opens it for you). | `manual` |
| 2 | Read the preview. Davis found the separator (semicolon) and the decimal comma. The first row became the column names. | `manual` |
| 3 | Click Import. | `tableImported` |
| 4 | Select the `signal` column and look at the right end of the status bar: count, mean and spread of the selection. | `manual` |
| 5 | Choose Plot ▸ Line + Symbol. | `figureHasSeries(lineSymbol)` |

**3 · Plot a function** — 5 min, empty project.

| Step | Instruction | Check |
|---|---|---|
| 1 | Choose New ▸ Function Plot…, enter `sin(x)/x` from −20 to 20, and click Create. | `functionSeriesExists` |
| 2 | Now the same curve as data. Make a table (⌘T) and set it to 300 rows in the inspector. | `tableHasRows(300)` |
| 3 | Select the first column, name it `x`, and give it the formula `(i-150)/7.5`. `i` is the row number. | `columnHasFormula` |
| 4 | Name the second column `y` and give it the formula `sin(x)/x`. | `formulaColumns(2)` |
| 5 | Select `y` and choose Plot ▸ Line. Change the formula of `x` and watch the figure follow. | `figureHasSeries(line)` |

**4 · Fit a curve** — 8 min, starts from the sample *Fit with Error Bars* (table only).

| Step | Instruction | Check |
|---|---|---|
| 1 | Select the `y` column and choose Plot ▸ Scatter. The `dx` and `dy` columns have error roles, so error bars appear. | `seriesHasErrorBars` |
| 2 | Choose Analysis ▸ Quick Fit ▸ Polynomial…, set the order to 2, and click Fit. | `analysisExists(fit)` |
| 3 | Open the panel (⇧⌘Y) and read the result card: the three coefficients with their errors, χ² and R². | `manual` |
| 4 | In the Analysis tab set Weighting to "Y error column". The fit runs again; points with small error bars now count for more. | `fitUsesWeighting` |
| 5 | Change a value in the table. The curve and the result update: an analysis in Davis is live. | `manual` |

**5 · Clean a noisy signal** — 8 min, starts from the sample *Signal Processing* (table only).

| Step | Instruction | Check |
|---|---|---|
| 1 | Select `v` and choose Plot ▸ Line. | `figureHasSeries(line)` |
| 2 | Choose Analysis ▸ FFT… and click Apply. A new table and figure show the spectrum: peaks near 5 Hz and 40 Hz. | `analysisExists(fft)` |
| 3 | Back in the first figure choose Analysis ▸ FFT Filter ▸ Low Pass…, set the cutoff to 10 Hz, Apply. | `analysisExists(fftFilter)` |
| 4 | Choose Analysis ▸ Smooth ▸ Savitzky–Golay… with 5 points left and right, order 3. Compare the two results. | `analysisExists(smooth)` |

**6 · Export for publication** — 5 min, starts from the sample *Two Y Axes*.

| Step | Instruction | Check |
|---|---|---|
| 1 | Click the empty page margin to select the figure. In the inspector choose Size ▸ Single column (89 mm). The fonts change with it. | `figureSizeIs(singleColumn)` |
| 2 | Choose Figure ▸ Theme ▸ Boxed to see the classic journal frame; pick the one you prefer. | `manual` |
| 3 | The page on screen is exactly what will be saved. Zoom with ⌘+ to check small text. | `manual` |
| 4 | Choose File ▸ Export ▸ Figure…, PDF. Text stays text and lines stay sharp at any size. | `figureExported` |

**7 · From measurements to a report** — 15 min, empty project; imports `cooling-lab.csv`. Davis 2.0
lab (plan piece H). Every step's detail starts with a short "Why?" at the point of choice.

| Step | Instruction | Check |
|---|---|---|
| 1 | Data ▸ Import… `cooling-lab.csv`; check the preview (three number columns, 21 rows). | `tableImported` |
| 2 | Headers carry units; set dT (°C) to the Y Error role. | `columnHasRole(yError)` |
| 3 | Explore ▸ Summarize on Temperature: 20 values, 1 missing (330 s). | `manual` |
| 4 | Plot ▸ Create Graph… ▸ Scatter; dT draws error bars. | `seriesHasErrorBars` |
| 5 | Axis titles read Time (s) and Temperature (°C). | `axisTitlesSet` |
| 6 | Analyze ▸ Fit a Relationship…, Exponential decay, weighted by the Y error column. | `fitUsesWeighting` |
| 7 | Read y0 and τ with their standard errors, then the residuals. | `manual` |
| 8 | Write the conclusion in a note: numbers, uncertainties, counts, residual check. | `itemExists(note)` |
| 9 | Report ▸ Add to Notebook and Export Notebook…; repeat on `pilot-spring.csv`. | `manual` |

## 4. Samples

Eleven sample projects, bundled as `.davis` packages in `Resources/Samples/`. They are **generated**
by `DavisTool make-samples` from the definitions below, using the app's own model and plot
engine — so they always match the current file format, their thumbnails are real, and "every
sample opens, recomputes and renders" is an automated test. Random data comes from the
deterministic generator in architecture §8 (`SplitMix64`, seeds below), so the numbers are the
same on every machine and match `reference/numerics/numeric-goldens.json`.

| # | Id · Title | Tag | Data | Contents |
|---|---|---|---|---|
| 1 | `first-plot` · First Plot | Basics | `datasets.S01_first_plot` | Table; scatter figure titled "Simple 2D plot", axes "X values", "Y values" |
| 2 | `two-y-axes` · Two Y Axes | Axes | `datasets.S02_two_axes` | Table with X1, Y1, X2, Y2; figure with series 1 on bottom/left, series 2 on top/right, all four axes titled |
| 3 | `fit-error-bars` · Fit with Error Bars | Fitting | `datasets.S03_fit_errorbars` | Table x, y, dx (xErr), dy (yErr); scatter with error bars; live polynomial fit of order 2; result card |
| 4 | `function-plots` · Function Plots | Functions | — | Three figures: `sin(x)/x` on −20…20; parametric `x = sin(3t)`, `y = sin(4t)`, t in 0…2π; polar `r = cos(3t)`, t in 0…π. One table of 300 rows with formula columns `x = (i-150)/7.5`, `y = sin(x)/x` |
| 5 | `exponential-decay` · Exponential Decay | Fitting | `D_exp` (seed 42) | Table t, signal; scatter; live exponential-decay fit; result card |
| 6 | `multi-peak` · Multi-Peak Spectrum | Fitting | `D_2peak` (seed 17) | Table x, intensity; line figure; live two-peak Gaussian fit with the individual peaks shown |
| 7 | `signal-processing` · Signal Processing | Signals | `D_signal` (seed 23) | Table t, v; figure with raw, low-pass 10 Hz and Savitzky–Golay series; FFT table and amplitude-spectrum figure |
| 8 | `statistics` · Statistics | Statistics | A = 10 + 2·N (seed 31), B = 12 + 2.5·N (seed 32), C = 9 + 1.5·N (seed 33), 60 values each | Table; box plot of A, B, C; histogram of A; column-statistics table |
| 9 | `matrix-contour` · Matrix and Contour | Matrix | 60 × 60, x and y in −3…3, formula `exp(-((x-1)^2+(y-1)^2)) + 0.6*exp(-((x+1)^2+(y+0.5)^2)/0.5)` | Matrix; heatmap figure; contour figure with 8 levels |
| 10 | `time-series` · Time Series | Dates | 365 daily values for 2025: `10 + 8*sin(2*pi*(d-110)/365) + 2·N` (seed 41), d = day of year | Table date, temperature; line figure with a date axis; 15-point moving average |
| 11 | `cooling-lab` · Cooling Lab | Lab | Cooling: `22 + 58·exp(−t/400) + 0.4·N` (seed 121), t = 0…600 s every 30 s, rounded to 0.1 °C, 330 s missing, dT = 0.5. Cups: Insulated `18 + 1.5·N` (seed 122), Plain `27 + 2·N` (seed 123), 8 trials each, Plain trial 6 missing | Tables Cooling curve and Cup trials with units in the names; scatter with error bars; live exponential-decay fit weighted by dT, with residuals |

Every sample also contains a note, **About this sample**: three short paragraphs — what it shows,
how it was made (the menu paths), and two things to try. The note is the first tab when the
sample opens, beside the figure.

The tutorial starting points for tutorials 4, 5 and 6 are the same samples with only their
tables (`make-samples` writes both variants).

**Sample data files** in `Resources/SampleData/` for import practice: `decay.csv` (comma, header),
`decay-european.csv` (semicolon, decimal comma), `spectrum.tsv` (tab), `groups.csv` (three
columns, some missing values written as `NA`). The lab adds `cooling-lab.csv` and
`cup-trials.csv` (the Cooling Lab tables, missing cells left empty) and two unseen-data pilots:
`pilot-spring.csv` (mass, extension, uncertainty; seed 124) and `pilot-reaction.csv` (reaction
times by hand, one `NA`; seeds 125, 126).

## 5. Help in place

| Device | Rule |
|---|---|
| Tooltips | Every toolbar item, icon button and segmented-control segment: its name, and the shortcut if it has one |
| Disabled commands | Tooltip gives the reason, in the form "Select … to …" |
| Empty states | One sentence and at most two buttons (UI design §15) |
| Status-bar hints | Each tool and each multi-step action shows what to do next and how to cancel |
| Field validation | Under the field, in secondary text; the field keeps the user's input |
| Function browser | Signature, one sentence, one example for every formula function |
| Fit models | The formula and the meaning of each parameter are shown in the Analysis tab |
| ⓘ buttons | In the header of every inspector section and every analysis: opens the handbook at that topic |
| Results | Each card names what was analysed and with which settings, so a result can be understood later |

Legacy messages and their replacements (the pattern for all of them):

| Legacy alert | New behaviour |
|---|---|
| "You must select exactly one column for plotting!" | Plot is enabled for any selection; the popover footer states the mapping ("Y: signal · X: time") |
| "Please set a default X column for this table, first!" | Row number is used as X; the footer says "X: row number" |
| "There are no tables available in this project… Please create a table and try again!" | The command is disabled: "Add a table to use this." |
| "You need at least %1 data points for this fit operation. Operation aborted!" | Result section: "The fit needs at least 4 points; the selected range has 3. Widen the range." |
| "The separator must not contain the following characters: 0-9eE.+-" | Under the field: "A separator cannot contain digits or the characters e E . + −" |
| "Please enter x limits that satisfy: from < end!" | Under the field: "From must be less than To." The Fit button stays disabled |
| "index.html File Not Found!" / "Choose the location of the SciDAVis help folder!" | Does not exist: help is built in |

## 6. Handbook

### 6.1 Viewer

A separate window (900 × 640): contents in a sidebar, a search field, and one reading column
(680 pt maximum, `Font.reading`). Previous/next at the foot of each page. Pages are Markdown
files in `Resources/Handbook/`, rendered natively — no web view.

Supported Markdown (the renderer implements exactly this, with tests):

| Element | Syntax |
|---|---|
| Front matter | `---` block with `title:`, `summary:`, `keywords:` |
| Headings | `#`, `##`, `###` (each `##` is a link target) |
| Text | paragraphs, `**bold**`, `*italic*`, `` `code` `` |
| Lists | `-` and `1.`, one nesting level |
| Code | fenced blocks |
| Images | `![alt](name.png)` from `Handbook/images/` |
| Tables | simple pipe tables |
| Callouts | `> **Tip** …` and `> **Note** …` |
| Links | `[text](page-id)`, `[text](page-id#heading)` |
| Actions | `[Open the sample](davis://sample/fit-error-bars)`, `davis://tutorial/<id>`, `davis://command/<id>` — drawn as small buttons |

Search covers titles, headings, keywords and body text, ranked in that order, and also feeds the
Help group of the command palette.

Pictures of the app in the handbook are produced by the snapshot tool (`Scripts/snap.sh
--handbook`), and figures by the plot engine from the samples, so they cannot go out of date.

### 6.2 Pages

About forty short pages (aim for under 500 words each), task first. The right-hand column says
which part of the legacy handbook covers the same ground — use it as a checklist of topics, and
**write new text** (see the licensing note in `01-product-design.md` §8).

| Section | Pages | Legacy source for topics |
|---|---|---|
| Start | Welcome to Davis · The window at a glance · Projects, tables, figures | `introduction.tex` |
| Learn | From measurements to a report · Choosing an analysis · Estimates and uncertainty · Missing and excluded data · Checking a fit · Relationships and causes · Writing a supported conclusion | New for Davis 2.0; `HelpTopics` maps `study.*`, `result.*`, `fit.*`, `data.missing` and `report.*` here |
| Tables | Entering data · Importing a file · Columns: types, roles, formats · Formulas · Sorting, normalizing, filling, masking · Statistics | `introduction.tex` (Tables), `reference.tex` (Table menu) |
| Figures | Making a figure · Plot types · Plotting a function · Axes and scales · Styling a series · Several layers · Text, lines, legend · Size and themes · Exporting and printing | `using.tex` |
| Matrices | Working with a matrix · Heatmaps and contours | `introduction.tex` (Matrix), `reference.tex` |
| Analysis | How analysis works (live, ranges, results) · Fitting a built-in model · Custom fit functions · Several peaks · Fourier transform · FFT filters · Smoothing · Interpolation · Integrating and differentiating · Correlation and convolution | `analysis.tex` |
| Formulas | Writing formulas · Function reference *(generated)* | `scripting.tex` (muParser) |
| Python | Setting up Python · The `davis` module · Examples | `scripting.tex` (Python) |
| Reference | Menus *(generated)* · Keyboard shortcuts *(generated)* · Fit models *(generated)* · Import options · File format · Settings | `reference.tex`, `toolbars.tex` |
| More | Questions and answers · If something goes wrong · Coming from SciDAVis | `faq.tex` |

"Coming from SciDAVis" is a two-column table: where each legacy menu item and dialog went
(built from `reference/legacy/menus-*.menudat` and the vocabulary table in `01-product-design.md`
§6), and how to import a `.sciprj` project.

Generated pages are written by `DavisTool docs` from the command registry, the function library
and the built-in fit models, so they always match the app.

### 6.3 Writing style

- Second person, present tense, short sentences. Start with what the reader wants to do.
- Menu paths as **Analysis ▸ Quick Fit ▸ Linear**; keys as ⌘K.
- One idea per page; link to the next one.
- Every page that describes a feature links to the sample that shows it.
- Say what a number means. For a fit: what χ²/dof near 1 tells you, when to trust the errors.

## 7. What "done" means here

- Every tutorial can be completed by hand and by pressing Do It for Me on each step (automated).
- Every sample opens as a copy, recomputes without failure, and renders (automated).
- Every `davis://` link and every page link in the handbook resolves (automated).
- Every inspector section and analysis has an ⓘ target that exists (automated).
- Every toolbar item and icon button has a tooltip (checked on snapshots and by a unit test over
  the command registry).

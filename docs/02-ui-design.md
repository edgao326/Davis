# 02 · UI design

The interface specification. This is the most important document in the plan: when something
here conflicts with a convenience in the code, the code changes.

Mockups in `docs/mockups/` show layout, density and hierarchy. They are drawings, not screenshots:
where a mockup and a native control disagree, **the native control wins**.

## 1. Character

Modern, scientific, plain, elegant. Concretely:

| Do | Do not |
|---|---|
| Standard macOS window, toolbar, sidebar, inspector, sheets, menus | Custom window chrome, custom title bars, floating palettes |
| System font, system colours, SF Symbols in one weight | Brand fonts, gradients, drop shadows, coloured icon sets, emoji |
| Hairline separators and whitespace to group | Boxes inside boxes, cards with shadows, heavy borders |
| One accent colour (the user's system accent), used only for selection and the primary action | Colour as decoration; more than one accent |
| Numbers right-aligned with tabular digits | Centred numbers, proportional digits in data |
| Small, dense controls in the inspector (`controlSize(.small)`) | Large touch-style controls, switches where a checkbox fits |
| Instant changes, undoable | Apply/OK/Cancel dialogs for editing |
| Quiet motion: system defaults only | Custom animations, bouncing, fading panels |
| Figures drawn as paper: white page, exact size | Figures that follow dark mode or stretch with the window |

System materials (translucency, and "glass" on recent macOS) appear only where the system puts
them: toolbar and sidebar. Content surfaces — tables, figures, inspector fields — are opaque.

## 2. Foundations

All values live in one file, `DavisUI/DesignSystem/DS.swift`. No view hard-codes a size, colour
or font.

### 2.1 Spacing, size, shape

| Token | Value (pt) | Use |
|---|---|---|
| `Space.xxs / xs / s / m / l / xl / xxl` | 2 / 4 / 6 / 8 / 12 / 16 / 24 | The only spacings used |
| `Size.sidebar` | 220 (min 180, max 320) | |
| `Size.inspector` | 280 (min 260, max 360) | |
| `Size.panel` | 180 (min 120, max 50% of window) | Bottom panel |
| `Size.tabBar` | 30 | Editor tab strip |
| `Size.statusBar` | 22 | |
| `Size.guideBar` | 44 | Tutorial banner |
| `Size.gridRow` | 22 | Table row |
| `Size.gridHeader` | 40 | Two-line column header (22 when roles are hidden, as in a matrix) |
| `Size.gridRowHeader` | 44 minimum; grows with the digit count | Row-number gutter |
| `Size.gridColumn` | 96 default, 48 minimum | |
| `Size.inspectorLabel` | 88 | Label column in inspector rows |
| `Size.window` | 1280 × 800 default, 960 × 600 minimum | |
| `Radius.control / card` | 5 / 8 | Cards exist only in Welcome and Results |
| Hairline | 1 device pixel | `Color(nsColor: .separatorColor)` |

### 2.2 Typography

| Token | Font | Use |
|---|---|---|
| `Font.body` | System 13 | Sidebar, menus, sheets |
| `Font.control` | System 11 | Inspector controls and labels (labels in secondary colour) |
| `Font.section` | System 11 semibold | Inspector section titles, sentence case, not uppercase |
| `Font.data` | System 12, monospaced digits | Table and matrix cells, result values |
| `Font.dataHeader` | System 12 medium | Column names |
| `Font.dataMeta` | System 10, secondary | Role · type line in headers, row numbers |
| `Font.code` | System monospaced 12 | Formula editor, console, scripts |
| `Font.reading` | System 14, line spacing 4 | Handbook body |
| `Font.status` | System 11, monospaced digits | Status bar |

Minus signs in displayed numbers are U+2212 (−), never the hyphen.

### 2.3 Colour

Chrome uses **semantic system colours only**, so light, dark, increased contrast and the user's
accent all work without extra code: `windowBackgroundColor`, `controlBackgroundColor`,
`textBackgroundColor`, `labelColor`, `secondaryLabelColor`, `tertiaryLabelColor`, `separatorColor`,
`selectedContentBackgroundColor`, `controlAccentColor`, `systemRed/Orange/Green`.

Custom colours (defined as light/dark pairs in code; there is no asset catalog):

| Token | Light | Dark | Use |
|---|---|---|---|
| `gridLine` | `#E3E3E3` | `#38383A` | Cell borders |
| `gridHeaderFill` | `#F5F5F5` | `#2A2A2C` | Column and row headers |
| `gridReadOnlyFill` | `#FAFAFA` | `#232325` | Generated (formula / analysis) columns |
| `gridSelectionFill` | accent at 14 % | accent at 24 % | Selected range |
| `canvasBackdrop` | `#ECECEC` | `#1C1C1E` | Area around the figure page |
| `roleX` | `#4F7396` | `#8FB0CC` | Role marker for X |
| `roleY` | `#6B6B6B` | `#A0A0A0` | Y |
| `roleZ` | `#75659A` | `#A99BD0` | Z |
| `roleError` | `#94753F` | `#C9A86C` | X error, Y error |
| `roleLabel` | `#4F8560` | `#8FBF9A` | Label |

Role colours appear only as a 2 pt bar at the top of a column header and as the tint of the
role letter. They are the only "colour coding" in the chrome.

Figure colours are **not** appearance-dependent (see §9).

### 2.4 Icons

SF Symbols, monochrome, regular weight, 15 pt in the toolbar, 13 pt elsewhere.

| Thing | Symbol |
|---|---|
| Table | `tablecells` |
| Matrix | `square.grid.3x3` |
| Figure | `chart.xyaxis.line` |
| Note | `doc.text` |
| Script | `chevron.left.forwardslash.chevron.right` |
| Folder | `folder` |
| Formula / analysis | `function` |
| New | `plus` |
| Plot (toolbar) | `chart.xyaxis.line` |
| Analyze (toolbar) | `function` |
| Import | `square.and.arrow.down` |
| Export | `square.and.arrow.up` |
| Quick Actions | `magnifyingglass` |
| Pointer / Zoom / Pan | `cursorarrow` / `plus.magnifyingglass` / `hand.draw` |
| Data reader / Range | `scope` / `arrow.left.and.right` |
| Text / Line / Arrow | `textformat` / `line.diagonal` / `arrow.up.right` |
| Help | `questionmark.circle` |
| Warning | `exclamationmark.triangle` |

Plot types have no SF Symbol. They are 24 × 18 pt glyphs drawn in code as `Path`s in the label
colour (one file, `PlotTypeGlyph.swift`): line, scatter, line + symbol, drop lines, spline, steps,
columns, bars, area, pie, vectors, histogram, box, heatmap, contour.

## 3. The window

```
┌──────────────────────────────────────────────────────────────────────────────────────────┐
│ ● ● ●  ⟨sidebar⟩   Project name        ＋▾  Import │ Plot▾  Analyze▾ │ ⟨tools⟩     Export  ⌕  ⟨insp⟩ │ toolbar
├───────────┬──────────────────────────────────────────────────────────────┬───────────────┤
│  Filter   │ ▦ Table1  ×   ◿ Graph1  ×   ＋                          ⟨split⟩ │ Format  Data  Analysis │
│           ├──────────────────────────────────────────────────────────────┤───────────────┤
│ ▾ Project │ ⓘ Step 3 of 7 — Select both columns, then choose Plot ▸ Scatter   ‹ › │               │ guide bar (tutorial only)
│   ▦ Table1├──────────────────────────────────────────────────────────────┤  Inspector    │
│   ◿ Graph1│                                                              │  sections     │
│   ▸ Fits  │                         EDITOR                               │               │
│   ▤ Notes │                table · matrix · figure · note                │               │
│           │                                                              │               │
│           ├──────────────────────────────────────────────────────────────┤               │
│           │ Results   Console                                        ⌄   │               │
│           │ (collapsible panel)                                          │               │
│  ＋▾      │                                                              │               │
├───────────┴──────────────────────────────────────────────────────────────┴───────────────┤
│ Table1 — 30 rows × 4 columns          Click two points to set the range        n 9  mean 5.19  sd 2.08 │ status bar
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

- One window per project. The window title is the project name (document title); the system
  provides the proxy icon, rename and "Edited" state.
- Sidebar, inspector and panel collapse independently. Their state is saved per project.
- Built with `NavigationSplitView` (sidebar | detail) and `.inspector` on the detail.

## 4. Toolbar

Icon-only buttons, each with a tooltip and an accessibility label. Left to right:

| Item | Type | Behaviour |
|---|---|---|
| New | Pull-down | Table, Matrix, Figure, Function Plot…, Note, Script, Folder |
| Import | Button | Opens the Import sheet (§13) |
| Plot | Popover | The plot gallery (§8.5). Enabled when columns or a matrix are selected; in a figure it reads "Add Series" |
| Analyze | Pull-down | The Analysis menu tree (§12). Items that cannot apply are disabled with the reason in their tooltip |
| Tools | Segmented, 8 segments | Pointer, Zoom, Pan, Data Reader, Range, Text, Line, Arrow. Shown only while a figure is the active editor |
| (flexible space) | | |
| Export | Button | Exports the active item (figure → §13; table → CSV) |
| Quick Actions | Button | Opens the command palette (⌘K) |
| Inspector | Toggle | Standard inspector toggle |

Nothing else goes in the toolbar. There is no second toolbar row and no per-editor toolbar.

## 5. Sidebar

- Filter field at the top. Typing filters the tree by name; ⌥⌘J focuses it.
- One tree: folders and items in the user's order. Icons from §2.4. Items made by an analysis
  (for example a fit result table) carry a small `function` badge after the name.
- Click: select, and show in the active editor pane (opens a tab or activates the existing one).
  Return: rename in place. Space: nothing. Delete: delete after confirmation only when the item
  has dependents (see §15).
- Drag to reorder or move into a folder. Drag a file from Finder onto the sidebar to import it.
- Context menu: Open, Open in Split, Rename, Duplicate, Move To ▸, Export…, Dependents ▸
  (figures and analyses that use this item), Delete.
- Footer: a `＋` pull-down identical to New.
- Empty project: the tree shows a single line, "No items", and the editor shows the empty state
  (§15).

## 6. Editor area

**Tabs.** A 30 pt strip. Each tab: kind icon, name, close button on hover; the active tab has the
content background, inactive tabs are flat. `＋` at the end opens the New menu. Tabs reorder by
dragging. Closing a tab does not delete the item — it stays in the sidebar. Middle-click closes.

**Split.** View ▸ Open in Split (⌘\) shows a second pane to the right with its own tab strip, so
a table and its figure can be seen together. Two panes at most. The focused pane has the
selection in the sidebar and drives the inspector. "Move to Other Pane" is in the tab context menu.

## 7. Table editor

The table is a custom grid (see architecture §9): fast at a million rows, with spreadsheet
selection.

```
┌────┬──────────────┬──────────────┬──────────────┬──────────────┬───┐
│    │▔▔▔▔▔▔▔▔▔▔▔▔▔▔│              │▔▔▔▔▔▔▔▔▔▔▔▔▔▔│▔▔▔▔▔▔▔▔▔▔▔▔▔▔│   │  ← 2 pt role bar
│    │ time         │ signal       │ dx           │ dy         ƒ │ ＋ │  ← name (12 medium)
│    │ X · Numeric  │ Y · Numeric  │ xErr         │ yErr         │   │  ← role · type (10, secondary)
├────┼──────────────┼──────────────┼──────────────┼──────────────┼───┤
│  1 │        1.000 │        2.000 │        0.100 │        0.200 │   │
│  2 │        2.200 │        3.000 │        0.150 │        0.100 │   │
│  3 │        3.000 │        5.200 │        0.260 │        0.520 │   │
```

- **Header.** Line 1: column name. Line 2: role and type. A trailing `ƒ` marks a formula or
  analysis column. An optional third line shows the column comment (View ▸ Show Column Comments).
  The last header cell is `＋` (add column).
- **Cells.** Numbers right-aligned in `Font.data`; text left-aligned; empty cells blank. Masked
  cells are drawn in tertiary colour with a diagonal hairline. Generated columns have
  `gridReadOnlyFill` and cannot be edited.
- **Row gutter.** Row numbers, right-aligned, `Font.dataMeta`.
- **Selection.** Spreadsheet model: a rectangular range with one active cell (2 pt accent
  outline); click a header to select columns, the gutter for rows, the corner for everything.
  Shift extends, ⌘ adds columns or rows.
- **Editing.** Typing replaces; Return or F2 edits in place; Return commits and moves down, Tab
  commits and moves right, Esc cancels. Paste accepts tab- or comma-separated text and grows the
  table when needed. An entry that is not a number in a numeric column is rejected in place: the
  field shakes once and the status bar says why. Nothing is silently converted.
- **Header context menu.** Role ▸, Type ▸, Insert Column Left/Right, Delete, Clear, Sort ▸,
  Normalize, Fill ▸, Statistics, Plot ▸.
- **Cell context menu.** Cut, Copy, Paste, Paste Transposed, Clear, Mask, Unmask, Insert Row
  Above/Below, Delete Rows, Fill ▸, Plot ▸, Analyze ▸.
- **Status bar** (right): for the selection, `n`, mean, SD, min, max, sum of the numeric cells.
  Clicking a value copies it.

**Inspector — Format tab (table)**

| Section | Rows |
|---|---|
| Column | Name · Role (segmented: X Y Z xEr yEr Lbl –) · Type (Numeric, Text, Date & Time, Month, Day of Week) · Format (Automatic, Decimal, Scientific; or a date pattern) · Digits (stepper) · Comment |
| Formula | Editor (monospaced, 3–8 lines, grows) · validity line under it · `ƒ` button opens the function browser · column chips insert `col("name")` · "Remove formula" |
| Table | Name · Label · Rows · Columns · Show comments |

The **function browser** is a popover: search field, category list (Basic, Trigonometric,
Exponential, Rounding, Statistics, Special, Table), and for the selected function its signature,
one-sentence description and an example. Double-click inserts.

With several columns selected, the Column section edits them together (mixed values show "—").

## 8. Figure editor

### 8.1 Canvas

The figure is a **page** of a fixed physical size, drawn on `canvasBackdrop` with a hairline
border and no shadow. It is always the export, at the current zoom. Default zoom: fit, capped at
200 %. ⌘+ / ⌘− / ⌘0; pinch to zoom; two-finger scroll pans when zoomed in.

### 8.2 Selection and direct manipulation

- Click an element to select it: figure page, layer, axis, axis title, tick labels, series,
  legend, text, line, arrow, image. The selection is a 1 pt accent outline with square handles
  where the element can be resized. A selected **series** has no outline: it shows a 5 pt square
  handle (accent stroke, white fill) on its points — every point up to 50, evenly thinned above
  that — so the selection never hides the legend or other series. A breadcrumb above the canvas
  shows the path
  (`Figure ▸ Layer 1 ▸ Series "signal"`); each crumb is clickable.
- The inspector follows the selection and scrolls to the matching section.
- Double-click a text to edit it in place. Drag legend, texts, lines, arrows, images.
- Drag an axis to pan that axis; scroll over an axis to zoom it. ⇧⌘R rescales to show all.
- In Pointer mode with a series selected: ⌥-drag a point to move it (the table changes; one undo
  step); click a point then Delete to **mask** it (the cell is masked, not deleted).

### 8.3 Tools

One tool is active; the letter keys work when the canvas has focus. Esc returns to Pointer.

| Tool | Key | Behaviour | Status-bar hint |
|---|---|---|---|
| Pointer | V | Select, move, edit | — |
| Zoom | Z | Drag a rectangle to zoom the axes; ⌥-click zooms out | Drag to zoom · ⌥-click to zoom out |
| Pan | H | Drag the plot area | Drag to pan |
| Data Reader | D | Snaps to the nearest point; shows x, y, row; arrow keys step along the series | Move over a series to read values |
| Range | R | Two draggable vertical markers; the range is used by analyses | Drag the markers to set the range |
| Text | T | Click to place a text and type | Click to place text |
| Line | L | Drag to draw a line | Drag to draw |
| Arrow | A | Drag to draw an arrow | Drag to draw |

The cursor coordinates are shown at the left of the status bar whenever the pointer is over a plot.

### 8.4 Inspector — Format tab (figure)

A segmented control at the top chooses the scope; selecting on the canvas switches it.

| Scope | Sections |
|---|---|
| **Figure** | Size (preset, width, height, unit mm/in/pt, base font size) · Theme (Plain, Boxed, Grid, Presentation; Save as Theme…) · Background · Layout (rows × columns, gaps, margins, align plot areas) |
| **Axes** | Layer picker · Title · Frame (Open, Boxed) · then one collapsible group per axis (Bottom, Left, Top, Right): Show · Title · Scale (Linear, Log10) · Range (Auto, or From / To) · Inverted · Major ticks (Auto or Step) · Minor ticks (count) · Direction (Out, In, Both, None) · Labels (Show, Format, Digits, Rotation) · Line (colour, width) · Grid (major, minor: show, colour, style, width) |
| **Series** | List of series (eye toggle, drag to reorder, `＋`, `−`) · for the selected one: Label · Type · Axes (Bottom/Top, Left/Right) · Line (style, width, colour, connect) · Symbol (shape, size, fill, edge) · Fill (colour, opacity, baseline) · Error bars (colour, width, cap, direction) · type-specific options (bars: gap, offset; histogram: bins; box: whiskers; heatmap: colour map, range; contour: levels) |
| **Text** | For the selected text, legend, line, arrow or image: Content · Font size · Style · Colour · Alignment · Frame (None, Line) · Position; legend: entries, columns, position preset |

**Data tab (figure):** for the selected series — Table, X, Y, X error, Y error, Rows (All, or
From–To) and "Show in Table" (jumps to the columns). `＋ Add Series` opens the same picker.

### 8.5 Plot gallery

A popover of labelled glyph buttons (§2.4), grouped:

| Group | Types |
|---|---|
| Basic | Line · Scatter · Line + Symbol · Spline · Steps · Drop Lines |
| Bars and area | Columns · Bars · Area · Histogram |
| Statistics | Box · Pie |
| Vectors | XYXY · XYAM |
| Matrix | Heatmap · Contour · Filled Contour · Grayscale |
| Panels | 2 Stacked · 2 Side by Side · 2 × 2 · One per Series |

From a table selection it creates a figure and opens it in the other pane (creating the split
if the window is wide enough, otherwise a tab). In a figure it adds a series. Which columns
become X and Y follows the roles; with no X column selected, the table's first X column is used,
or the row number if there is none. The footer of the popover states the mapping in words
("Y: signal, noise · X: time") before the user clicks.

## 9. Default figure style

Figures are paper: the page stays white in both app appearances. New figures start with
**Modern**: Avenir Next, slate axes, an open frame, short minor ticks, and one set of soft major
gridlines along the value axis. Lines and symbols are slightly bolder, bar groups have more
space between them, and area fills are lighter. Pie slices use a muted categorical palette
with page-coloured dividers. Table plots retain the colour cues for data and error column roles.

**Plain** remains available as a publication preset:

| Element | Value |
|---|---|
| Page | White `#FFFFFF`; ink `#1A1A1A`; default size 432 × 324 pt (6 × 4.5 in) |
| Font | Helvetica Neue (fallback Helvetica, Arial). Base size 10 pt: tick labels = base, axis titles = base + 1, figure/layer title = base + 2 medium, legend = base |
| Axes | Bottom and left only (open frame). Line 0.75 pt ink |
| Ticks | Outward. Major 4 pt, minor 2 pt, 0.75 pt. About 5 major ticks on "nice" steps. Minor ticks: 4 between majors when the step mantissa is 1 or 5, 1 when it is 2 |
| Tick labels | Shortest exact decimal; scientific as `1.5 × 10³` with real superscripts; minus sign U+2212; 4 pt from the tick |
| Grid | Off |
| Series colours | `#0072B2` `#D55E00` `#009E73` `#CC79A7` `#E69F00` `#56B4E9` `#666666` (colour-blind safe), in that order |
| Lines | 1.25 pt, round joins |
| Symbols | 5 pt, filled, no edge. Cycle: circle, square, triangle up, diamond, triangle down, plus, cross |
| Line + Symbol | Line 1 pt, symbol 4.5 pt |
| Columns / bars | Solid fill, no edge, 20 % gap |
| Area | Fill at 25 % opacity under a 1.25 pt line |
| Histogram | Solid fill, 0.5 pt page-coloured edge between bins |
| Box plot | Box edge 1 pt ink, fill at 25 %, median 1.25 pt ink, whiskers 0.75 pt, outliers as 4 pt open circles |
| Error bars | 0.75 pt, 3 pt caps, series colour |
| Fit and function curves | Ink, 1.25 pt; further curves on the same data use dashed (4 2) then dotted (1 2) |
| Legend | No frame; inside the plot area, top right, 8 pt inset; 20 pt sample; 3 pt row gap |
| Heatmap | Viridis; colour bar on the right, 10 pt wide, 6 pt gap |

Other themes change only what is listed:

| Theme | Change |
|---|---|
| Boxed | All four spines; ticks inward; top and right ticks mirrored without labels |
| Grid | Major grid 0.5 pt `#DDDDDD` |
| Presentation | Base font 14 pt; all line widths × 1.6; symbols 8 pt |

Size presets (set width, height and base font size together):

| Preset | Size | Base font |
|---|---|---|
| Default | 6 × 4.5 in | 10 pt |
| Single column | 89 × 67 mm | 7 pt |
| 1.5 column | 120 × 90 mm | 8 pt |
| Double column | 183 × 110 mm | 8 pt |
| Square | 89 × 89 mm | 7 pt |
| Slide 16:9 | 254 × 143 mm | 14 pt |

Label markup, usable in every figure text: `x^{2}`, `H_{2}O`, `\alpha … \omega`, `\Alpha … \Omega`,
`\pm`, `\times`, `\cdot`, `\degree`, `\mu`, `\infty`, `*italic*`, `**bold**`. The Text inspector
has buttons for superscript, subscript, italic, bold and a Greek/symbol picker, so nobody has to
remember the markup.

## 10. Matrix editor

The same grid without roles (one-line header showing the column index and its x coordinate).
A segmented control in the top-right corner of the editor switches **Data | Image**; Image shows
the matrix as a heatmap with the current colour map.

Inspector: Dimensions (rows, columns) · Coordinates (x from/to, y from/to) · Format · Formula
(`i`, `j`, `x`, `y`) · Operations (Transpose, Mirror Horizontally, Mirror Vertically, Invert,
Determinant → result in Results).

## 11. Note and script editor

Plain text editor in `Font.code` for scripts and `Font.body` for notes; standard find bar.
A script shows a slim header: interpreter status ("Python 3.12 · ready" or "No Python found —
Set up…"), Run, Stop. Output goes to the Console tab of the panel.

## 12. Analysis

The **Statistics** menu and labeled table toolbar control expose Column Statistics,
Row Statistics, Quartiles, Frequency Count, Pearson Correlation and Spearman Correlation.
The column header context menu uses the same commands.

**Menu tree** (toolbar Analyze and the Analysis menu are identical):

```
Quick Fit ▸    Linear · Polynomial… · Exponential Decay ▸ (First, Second, Third Order) ·
               Exponential Growth · Boltzmann (Sigmoidal) · Gaussian · Lorentzian ·
               Multi-Peak ▸ (Gaussian…, Lorentzian…)
Custom Fit…
──
Differentiate · Integrate… · Interpolate…
Smooth ▸       Savitzky–Golay… · Moving Average… · FFT…
FFT Filter ▸   Low Pass… · High Pass… · Band Pass… · Band Block…
FFT…
──
Correlate · Autocorrelate · Convolute · Deconvolute
Translate ▸    Vertical · Horizontal
```

**The Analysis tab of the inspector** is where every analysis is set up and later edited.
Choosing a menu item opens it; nothing modal appears.

```
Gaussian fit                                   ⓘ
─────────────────────────────────────────────────
Input
  Series      signal (Table1)            ▾
  Range       ◉ All
              ○ Selected range
                From [ 1.2 ]  To [ 8.4 ]
  Weighting   None                       ▾
Model
  y0 + A·√(2/π)/w · exp(−2((x−xc)/w)²)
  Parameter   Value        Fixed   ± Error
  y0          0.9987         ☐     0.0072
  A           10.059         ☐     0.045
  xc          0.4963         ☐     0.0030
  w           1.5012         ☐     0.0067
Output
  Curve       ◉ 100 points   ○ Same x as data
  ☑ Add curve to figure   ☐ Residuals column
Result
  χ²/dof 0.00313 · R² 0.99892 · 7 iterations · converged
─────────────────────────────────────────────────
  ☑ Update when data changes
                                    Revert   Fit
```

- The tab is 280 pt wide: Range is three lines (the From and To fields are enabled only for
  "Selected range" and are filled from the Range tool), and the footer is two rows.
- **Preview.** While the tab is open the figure shows the model with the current values as a
  dashed ink curve; it follows every keystroke. After Fit it becomes the solid result curve.
- **Quick fits** run at once with automatic initial values and then show this tab with the
  result; the user adjusts only if needed.
- **After Fit** the analysis is a saved, live recipe: selecting the fit curve or its result table
  brings this tab back with the same controls. "Update when data changes" can be turned off;
  "Freeze Results" (Analysis menu) converts the outputs to plain data.
- **Multi-peak.** After choosing the number of peaks, click on the figure to place each centre;
  the hint reads "Click to place peak 2 of 3 · Esc to cancel". Markers show the chosen positions.
- **Errors** (too few points, non-numeric data, no convergence) appear in the Result section in
  plain words with what to change. No alert.
- Each analysis type has the same four blocks — Input, Parameters (or Model), Output, Result —
  with only the middle one changing. The fields for each type are listed in
  `03-architecture.md` §6.

## 13. Sheets

Sheets are used only for things that begin or end a task.

**Import Data** (720 × 520). Left, the options; right, a live preview of the first 100 rows.

| Option | Choices |
|---|---|
| Import as | New table · New columns · New rows · Replace current table |
| Separator | Automatic · Tab · Comma · Semicolon · Space · Custom |
| Skip first lines | Number |
| First row has column names | Checkbox |
| Decimal separator | Period · Comma · System |
| Treat repeated separators as one | Checkbox |
| Trim whitespace | Checkbox |
| Missing values | Text field, default `NA, NaN, -` |
| Encoding | Automatic · UTF-8 · UTF-16 · Latin-1 |
| Remember these options | Checkbox |

In the preview each column header has a type menu (Numeric, Text, Date & Time) and a role menu.
The footer summarises: "4 columns · 2,304 rows · 3 cells could not be read as numbers (shown in
red)". Buttons: Cancel, Import.

**Export Figure.** Format (PDF, SVG, PNG) · for PNG: Resolution (72, 150, 300, 600 dpi, custom)
and Background (White, Transparent) · the resulting size in mm and pixels · "All figures in this
project" · Cancel, Export… (then the system save panel).

**New Function Plot.** Segmented type (y = f(x) · Parametric · Polar) · expression fields with a
validity line · From, To, Points (default 200) · a small live preview · Cancel, Create.

Other sheets: Sort (columns, order, leading column), Table Dimensions, Go to Cell, confirmations.

## 14. Panel, status bar, command palette

**Results** (panel tab). Cards, newest first. A card has three rows: the title ("Gaussian fit of
signal") with the time at the right; the parameters in left-aligned columns, each a name in
secondary colour over its `value ± error` in `Font.data` (wrapping to more rows when there are
many); and one line of statistics in secondary colour. Actions appear on hover: Copy, Copy as
Markdown, Copy as LaTeX, Edit Analysis, Delete. A search field filters cards.

**Console** (panel tab). Python output and an input line; see `03-architecture.md` §10.

**Status bar.** Left: what is open and its size, or cursor coordinates over a plot. Centre: the
hint for the active tool or multi-step action. Right: selection statistics. A failed live
analysis shows `exclamationmark.triangle` and a short message; clicking it selects the analysis.

**Command palette** (⌘K). An overlay 560 pt wide in the upper third of the window: search field
and up to 8 results. Results are grouped — Commands, Items, Help, Samples — each row with an
icon, the title, the menu path in secondary colour and the shortcut. Arrow keys, Return, Esc.
Disabled commands are listed with their reason and cannot be run.

## 15. States and words

**Empty states** (centred, secondary colour, one sentence and at most two buttons):

| Where | Text | Buttons |
|---|---|---|
| New project | "Start with your data." | Import Data… · New Table |
| Empty table | (the grid itself, with the hint in the status bar: "Type, paste, or import data.") | |
| Empty figure | "Select columns in a table and choose Plot, or add a series here." | Add Series… |
| Results | "Results of fits and other analyses appear here." | |
| Console without Python | "Python was not found on this Mac." | Set Up Python… |

**Writing rules**

- Menus, buttons, tab and window titles: Title Case. Field labels, checkboxes, hints, messages:
  sentence case. No colon after inspector labels.
- No exclamation marks. No "Please". No "Error:" prefixes.
- A message says what happened and what to do: "The fit needs at least 4 points; the selected
  range has 3. Widen the range."
- A disabled command explains itself in its tooltip: "Select one or more Y columns to plot."
- Numbers in messages use the same formatting as the table.

**Confirmation** is asked only when something cannot be undone or has side effects outside the
project (overwriting a file). Deleting an item is undoable, so it is not confirmed — except when
other items depend on it, where the sheet lists them ("Graph1 and 2 analyses use Table1").

## 16. Menus

One fixed menu bar. `…` marks commands that ask for more input.

| Menu | Items |
|---|---|
| **Davis** | About Davis · Settings… ⌘, · (standard items) |
| **File** | New Project ⌘N · New ▸ (Table ⌘T · Matrix ⌃⌘M · Figure ⌥⌘G · Function Plot… ⌥⌘F · Note ⌥⌘N · Script ⌥⌘P · Folder ⇧⌘N) · Open… ⌘O · Open Recent ▸ · Open Sample ▸ — Close Tab ⌘W · Close Project ⇧⌘W · Save ⌘S · Duplicate · Rename… · Move To… · Revert To ▸ — Import Data… ⇧⌘I · Import Image as Matrix… · Import SciDAVis Project… — Export ▸ (Figure… ⇧⌘E · All Figures… · Table as CSV… · Table as LaTeX… · Results…) — Page Setup… · Print… ⌘P |
| **Edit** | Undo ⌘Z · Redo ⇧⌘Z — Cut ⌘X · Copy ⌘C · Paste ⌘V · Paste Transposed ⌥⌘V · Delete · Select All ⌘A — Duplicate ⌘D · Copy Figure ⇧⌘C — Find… ⌘F · Go to Cell… ⌃G |
| **View** | Show Sidebar ⌃⌘S · Show Inspector ⌥⌘I · Show Panel ⇧⌘Y — Open in Split ⌘\ · Close Split · Next Tab ⌃⇥ · Previous Tab ⌃⇧⇥ — Zoom In ⌘+ · Zoom Out ⌘− · Zoom to Fit ⌘0 — Show Column Comments · Quick Actions… ⌘K · Enter Full Screen · Appearance ▸ System, Light, Dark |
| **Table** | Add Column · Insert Column Left · Insert Column Right · Insert Row Above · Insert Row Below · Delete Columns · Delete Rows · Clear — Role ▸ · Type ▸ — Fill ▸ (Row Numbers · Random Values) · Edit Formula… ⌥⌘= — Sort Columns… · Sort Table… · Normalize ▸ (Columns · Selection) — Mask · Unmask · Clear All Masks — Dimensions… · Convert to Matrix |
| **Matrix** | Dimensions… · Coordinates… · Edit Formula… — Transpose · Mirror Horizontally · Mirror Vertically · Invert · Determinant — Show as Image · Convert to Table |
| **Plot** | Line · Scatter · Line + Symbol · Special ▸ (Drop Lines · Spline · Vertical Steps · Horizontal Steps) — Columns · Bars · Area · Pie · Vectors XYXY · Vectors XYAM — Statistical ▸ (Box Plot · Histogram · Stacked Histograms) · Panels ▸ (2 Stacked · 2 Side by Side · 2 × 2 · One per Series) — Matrix ▸ (Heatmap · Contour Lines · Filled Contour · Grayscale Map) — Add to Figure ▸ |
| **Figure** | Add Series… · Add Function… · Add Error Bars… — Add Text · Add Line · Add Arrow · Add Image… · Add Time Stamp · Add Legend — Add Layer · Remove Layer · Arrange Layers ▸ — Tools ▸ (Pointer V · Zoom Z · Pan H · Data Reader D · Select Range R · Text T · Line L · Arrow A) · Rescale to Show All ⇧⌘R — Theme ▸ · Size ▸ |
| **Analysis** | the tree in §12 (shortcuts: Quick Fit ▸ Linear ⇧⌘L, Custom Fit… ⇧⌘F) — Freeze Results · Delete Analysis |
| **Script** | Run ⌘R · Run Selection ⌘↩ · Stop ⌘. — Restart Python · Show Console · Python Interpreter… |
| **Window** | Minimize ⌘M · Zoom · Welcome to Davis ⇧⌘1 · (standard items) |
| **Help** | Davis Handbook ⌘? · Tutorials ▸ · Open Sample ▸ · Function Reference · Keyboard Shortcuts · Migrating from SciDAVis |

Grid keys: arrows move; ⇧ extends; ⌘-arrows jump to the edge of the data; Tab / ⇧Tab; Return edits
or commits; F2 edits; Esc cancels; Delete clears; ⌃Space selects the column, ⇧Space the row.

## 17. Settings (⌘,)

A standard Settings window with five panes. Everything not listed is not a setting.

| Pane | Settings |
|---|---|
| General | Show Welcome window at launch · Appearance (System, Light, Dark) · Undo levels (default 100) · Default location for new projects |
| Tables | New table size (30 rows × 2 columns) · Default number format and digits (Automatic, 6) · Decimal separator for typing and pasting (System, Period, Comma) · Missing-value words |
| Figures | Default theme · Default size preset · Default series type (Scatter) · Font family |
| Fitting | Algorithm (Scaled Levenberg–Marquardt) · Tolerance (1e-4) · Maximum iterations (1000) · Curve points (100) · Parameter errors (Automatic, Scaled, Unscaled) · Add a result note to the figure |
| Scripting | Python interpreter (path, Detect, version shown) · Run at start (script) |

## 18. Welcome, Handbook, Guide

Specified in `04-instruction-and-samples.md`. In one line each:

- **Welcome** — a 760 × 520 window at launch. Left: three plain rows (glyph + label, no button
  chrome) New Project, Open…, Import Data…, then Recent. Right: Learn (tutorials) and Samples
  (thumbnails).
- **Handbook** — a separate reading window with a contents sidebar and search.
- **Guide bar** — during a tutorial, a 44 pt strip under the tab bar with the current step.

## 19. Accessibility and appearance

- Every control has an accessibility label; icon buttons use `Label`. The grid exposes its row
  and column count and announces the active cell (name, row, value). Figures expose a text
  summary (title, axis titles, series names and point counts).
- Full keyboard access: every command has a menu item; focus order is sidebar → tabs → editor →
  inspector → panel (⌃Tab / ⌃⇧Tab cycle regions with F6-style behaviour).
- Light and dark appearance, Increase Contrast and Reduce Motion are honoured automatically by
  using system colours and no custom animation. View ▸ Appearance and Settings ▸ General override
  the system appearance (System, Light, Dark). Figures stay paper-white in dark mode.
- Minimum text size in chrome is 10 pt.

## 20. Review checklist (used for every UI snapshot)

1. No size, colour or font literal outside `DS`.
2. Only hairline separators; no shadows; no nested boxes.
3. Inspector rows align on the 88 pt label column; controls are small; checkboxes, not switches.
4. Numbers are right-aligned with tabular digits and a true minus sign.
5. One accent colour, on selection and the default button only.
6. Light and dark snapshots both readable; the figure page is white in both.
7. Every toolbar item and icon button has a tooltip.
8. No modal alert where an inline message or a disabled control would do.
9. Text follows §15: no exclamation marks, no "Please", Title Case only where specified.
10. The window at 960 × 600 shows no clipped or overlapping content.

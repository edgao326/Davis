# Part 3 · Figures and analysis

The plot engine, the figure editor, every 2D and matrix plot type, the Analysis tab with live
preview, and figure export. At the end the app does what a scientist opens it for: plot, fit,
export.

**Read first:** `AGENTS.md`, `docs/02-ui-design.md` §8, §9, §12, §13, §14, §20;
`docs/03-architecture.md` §4.3, §6, §8, §11, §12; `docs/04-instruction-and-samples.md` §5.
Look at `docs/mockups/01-main-window.png`, `02-analysis.png`, `05-figure-style.png`.

**Do not build:** 3D plots, Welcome, tutorials, handbook, Python, legacy import.

## 1. Ground rules for this part

- `DavisPlot` imports CoreGraphics, CoreText, ImageIO — **never AppKit or SwiftUI**. In it use
  the Core Text attribute keys (`kCTFontAttributeName`, `kCTForegroundColorAttributeName`), and
  `CGContext(url, mediaBox: &box, nil)` for PDF (see `reference/spike/SpikeRender.swift`).
- The scene (display list) is the single truth: the screen, PDF, PNG, SVG, hit testing and
  selection outlines all come from the same `Scene`.
- All default sizes, widths and colours come from `FigureTheme` (Part 1), which encodes UI
  design §9. No literals in renderers.
- Figures are tested by **structure** (items, positions, texts), not by comparing pixels. Pixels
  are checked by eye on rendered files and snapshots.

## 2. Milestones

### M1 · Plot foundations

Files in `Sources/DavisPlot/`: `LabelMarkup.swift`, `TextBlock.swift`, `TextMeasurer.swift`,
`ScenePath.swift`, `Scene.swift`, `ElementRef.swift`, `ScaleMap.swift`, `AxisTicks.swift`,
`DateTicks.swift`, `FigureLayout.swift`, `SceneBuilder.swift`, `SceneBuilder+Axes.swift`,
`CGSceneRenderer.swift`, `SVGSceneWriter.swift`, `FigureExport.swift`, `HitTest.swift`.

- **Label markup** (UI design §9) → `TextBlock` of runs. `^{…}` and `_{…}` shift the baseline
  by +35 % / −15 % of the font size at 70 % size; `\name` maps to a Unicode character (Greek
  lower and upper case, `\pm`, `\times`, `\cdot`, `\degree`, `\infty`); `*…*` italic, `**…**`
  bold; a backslash before `*`, `_`, `^`, `\` makes it literal. Unknown `\name` stays as typed.
- **`ScaleMap`**: linear and log10, optional inversion, data ↔ plot coordinates. Log axes ignore
  non-positive values.
- **Ticks**: positions from `Ticks` (Part 1). Automatic minor count: 4 when the step mantissa is
  1 or 5, 1 when it is 2. Tick label text:

| Format | Rule |
|---|---|
| automatic | Decimals = `max(0, −floor(log10(step)))`. If the largest absolute tick is ≥ 10⁶ or < 10⁻³ (and not 0): divide all ticks by 10ⁿ with `n = floor(log10(largest))`, label the mantissas, and append ` (×10ⁿ)` with a real superscript to the axis title (the title alone is `×10ⁿ` when it was empty) |
| decimal(n) | Fixed n decimals |
| scientific(n) | Each label `m × 10ᵉ` with n mantissa decimals; `0` stays `0` |
| log axis, automatic | `10ⁿ` at each decade |
| date(pattern) | The pattern, UTC |
| month, weekday | Names for integer values |
| text(column) | Row i of the column at x = i |

  The minus sign is U+2212.
- **Date ticks** (date axes with automatic step): choose the smallest step that gives at most 7
  ticks from: 1, 2, 5, 10, 15, 30 s; 1, 2, 5, 10, 15, 30 min; 1, 2, 3, 6, 12 h; 1, 2, 7, 14 d;
  1, 2, 3, 6 months; 1, 2, 5, 10, 20, 50, 100 years — aligned to calendar boundaries in UTC.
  Automatic label patterns: seconds `HH:mm:ss`; minutes and hours `HH:mm`; days `d MMM`; months
  `MMM` (with `yyyy` when the range spans more than one year); years `yyyy`.
- **`FigureLayout`**: page → layer frames → for each layer, margins from measured tick labels,
  titles and tick lengths (gaps: 4 pt tick-to-label, 6 pt label-to-title, 8 pt page padding) →
  plot rectangle. With `alignPlotAreas`, layers in the same row or column share the largest
  margins. Automatic ranges: data extent of the visible series on that axis (including error
  bars), then `Ticks.niceRange`; for a log axis, the enclosing decades.
- **`SceneBuilder`**, this milestone: page, plot fill, frame (open / boxed with mirrored ticks),
  axis lines, major and minor ticks, tick labels, axis titles, layer title, grids.
- **Renderers**: `CGSceneRenderer.draw(_:in:)`; `FigureExport.pdf`, `.png(dpi:transparent:)`,
  `.svg` (text as `<text>` with `<tspan>` for shifted runs; paths as `<path>`; images as embedded
  PNG data URIs).
- `DavisTool render <project> --figure <name> --out <file.pdf|png|svg> [--dpi 300]`.

**Accept:** tests — markup: `x^{2}`, `H_{2}O`, `\alpha\beta`, `**a** *b*`, `\*` literal, unknown
`\foo`; scale maps both ways incl. log and inverted; tick labels for the reference tick sets
(`0,1` → `0 0.2 0.4 0.6 0.8 1`; `-4,6` → `−4 −2 0 2 4 6`; `1e-05,3e-05` → mantissas `1 1.5 2 2.5 3`
and title suffix `(×10⁻⁵)`; log `0.5,2000` → `10⁰ 10¹ 10² 10³`); date ticks for a one-year range
(monthly) and a 3-hour range (30 min); layout: an empty default figure has its plot rectangle
inside the page with at least 8 pt on every side, x = min maps to the left edge of the plot
rectangle, tick labels end 4 pt left of the left ticks · exports: PDF data starts with `%PDF`,
PNG has `width·dpi/72` pixels, SVG parses with `XMLParser` and contains the tick label texts as
`<text>` · `DavisTool render` writes all three for a default empty figure; **open the PNG and
look at it**.

### M2 · XY series and legend

`SceneBuilder+Series.swift`, `SeriesGeometry.swift`, `Symbols.swift`, `SceneBuilder+Legend.swift`,
`FunctionSampler.swift`, `Decimation.swift`.

- Kinds: line, scatter, lineSymbol, spline, stepsVertical, stepsHorizontal, dropLines; error
  bars (x and y, plus/minus, caps); function series (Cartesian, parametric, polar) evaluated
  through `Formula` at `points` samples.
- Empty or masked rows break a line. Everything is clipped to the plot rectangle.
- Spline: natural cubic through the points when x is strictly increasing (20 segments per
  interval); otherwise a Catmull–Rom curve through the points in row order.
- Seven symbol shapes as `ScenePath`s centred on the point; four dash patterns.
- Legend: one entry per visible series with a sample matching its style; position presets and
  custom position; optional frame; hidden when there are no entries.
- Decimation per architecture §11.
- Each point of a symbol series is hit-testable as `point(series, row)`.

**Accept:** tests — a line through (0,0), (1,1) maps to the plot-rectangle diagonal; a NaN splits
the path in two; error-bar geometry (lengths in data units → page units, cap width); the legend
has one entry per visible series and none for hidden ones; a function series `x^2` on 0…2 with 3
points passes through (0,0), (1,1), (2,4); decimation of 1,000,000 points on a 400 pt-wide plot
yields at most 4 × 400 × 2 vertices and preserves the minimum and maximum · render the S03
figure (scatter + error bars + its order-2 polynomial fit curve) with `DavisTool render` and
compare it by eye with `docs/mockups/05-figure-style.png`; list every visible difference in
`STATUS.md` and fix those that contradict UI design §9.

### M3 · Bars, area, statistics, vectors

Kinds: columns, bars (several bar series on one axis sit side by side within the group width,
using gap and offset), area (to zero, or to the axis minimum when zero is outside), histogram
(bins from `HistogramOptions`, automatic by default), box plot (one box per Y column: box 25–75,
median line, whiskers 5–95, points outside as open circles, mean as a small square), pie (first
Y column as shares, clockwise from 12 o'clock, theme colours, legend from the label or X
column), vectors XYXY and XYAM (angle in radians) with arrowheads.

`DavisTool gallery --out build/gallery.png`: one page, one small layer per `SeriesKind`, each
labelled, drawn from `ReferenceData`. This is the visual check for all plot types.

**Accept:** tests — histogram bar heights equal the reference counts (group `histogram`); box
statistics equal the reference percentiles (group `statistics`); two column series of three
values give six bars in three groups without overlap; pie sector angles sum to 2π · **look at
`build/gallery.png`**: every type is recognisable, nothing spills outside its plot area, the
style is the Plain theme.

### M4 · Matrix plots

Heatmap and grayscale (matrix → `CGImage` through the colour map stops in
`reference/numerics/colormaps.json`, copied into `DavisPlot` as Swift data; drawn without
smoothing), contour lines (levels evenly spaced strictly between min and max; from `Contours`),
filled contour (heatmap quantised to the levels, lines on top), colour bar with its own ticks.
The matrix editor gets its **Data | Image** switch (UI design §10).

**Accept:** tests — the colour at t = 0, 0.5, 1 of each map equals stops 0, 8, 16; a 2 × 2
matrix heatmap fills the plot rectangle with four equal cells in the right orientation (row 1
lies at `y = yFrom` and column 1 at `x = xFrom`; with `yFrom < yTo` and a normal axis, row 1 is
therefore at the bottom — the Image mode of the matrix editor uses the same orientation);
contour of the sample matrix
(`04-instruction-and-samples.md` §4, sample 9) at 8 levels gives closed or edge-terminated
lines only · render heatmap and contour of that matrix and look at them.

### M5 · Figure editor: canvas, selection, tools

`Sources/DavisUI/Figure/`: `FigureEditor.swift`, `FigureCanvasView.swift` (NSView),
`CanvasSelection.swift`, `Tools/` (one file per tool), `Breadcrumb.swift`, `InPlaceTextEditor.swift`.

- Canvas per UI design §8.1: backdrop, page with hairline border, zoom (fit capped at 200 %,
  ⌘+ ⌘− ⌘0, pinch), scroll when zoomed. The scene is rebuilt when the figure's or any used
  column's revision changes, and drawn with `CGSceneRenderer`.
- Selection per §8.2: click → `hitTest` → `ElementRef`; outline and handles drawn over the
  scene; breadcrumb; double-click text edits in place (the label markup source is edited);
  dragging legend, text, line, arrow, image moves them (one undo step per drag, coalesced).
- Tools per §8.3 behind one protocol:

```swift
protocol CanvasTool {
    var hint: String { get }; var cursor: NSCursor { get }
    func mouseDown(_ e: CanvasEvent); func mouseDragged(_ e: CanvasEvent); func mouseUp(_ e: CanvasEvent)
    func mouseMoved(_ e: CanvasEvent); func keyDown(_ key: CanvasKey) -> Bool
    func overlay() -> [SceneItem]           // drawn above the scene (rubber band, markers, read-out)
}
```

  Pointer, Zoom, Pan, Data Reader (snap to nearest point within 8 pt, read-out of x, y, row;
  arrow keys step), Range (two markers; the range is stored per figure in `WorkspaceModel` and
  offered to analyses), Text, Line, Arrow. Axis drag pans that axis; scroll over an axis zooms
  it; ⇧⌘R rescales. ⌥-drag moves a point (edits the table); Delete on a selected point masks it.
- Toolbar gains the tool control and the Plot and Analyze items (UI design §4). The status bar
  shows cursor coordinates and the tool hint.

**Accept:** tests — `CanvasSelection` and each tool as state machines driven by synthetic
`CanvasEvent`s (zoom rectangle → new axis ranges; pan; range markers; nearest-point search;
move point → table value changed; mask) · snapshots `figure-s03` and `figure-s03-dark` (the page
stays white in dark) · compare `figure-s03` with the right pane of `docs/mockups/01-main-window.png`.

### M6 · Figure inspector, gallery, menus

- Inspector **Format** tab with the four scopes and every section of UI design §8.4; **Data**
  tab (series bindings, row range, Show in Table, Add Series).
- Plot gallery popover (§8.5) with the code-drawn glyphs (`PlotTypeGlyph.swift`) and the mapping
  sentence in the footer; it calls `PlotFactory` (Part 1). From a table it creates the figure and
  opens it in the other pane.
- Menus **Plot** and **Figure** (UI design §16) registered as commands; context menus on the
  canvas (series: Hide, Remove, Show in Table, Analyze ▸; axis: Show Grid, Log Scale, Rescale;
  empty area: Add Text, Paste, Rescale to Show All).
- Themes (apply; Save Current as Theme…) and size presets; layers: add, remove, arrange presets
  (2 stacked, 2 side by side, 2 × 2, one per series), align plot areas.
- Annotations: text, line, arrow, image (file → embedded PNG data), time stamp, legend.
- Text scope with the superscript, subscript, italic, bold buttons and the symbol picker.
- Settings pane **Figures** (UI design §17).

**Accept:** tests — every inspector control writes through `updateSeries` / `updateAxis` /
edits and undo restores; gallery mapping sentence for the role cases of Part 1 M5; arranging
4 layers 2 × 2 gives four equal frames with the gap · snapshots `figure-inspector-figure`,
`-axes`, `-series`, `-text`, `plot-gallery`, `figure-two-axes` (sample 2 data with four axes),
`figure-panels` · §20 checklist on each.

### M7 · Analysis

`Sources/DavisUI/Analysis/`: `AnalysisTab.swift`, `AnalysisDraft.swift`, one form file per
analysis, `FitParameterTable.swift`, `PeakPicker.swift`, `AnalysisPreview.swift`.

- The **Analysis** menu and toolbar pull-down (UI design §12 tree), as commands with reasons
  when disabled ("Select a series or a Y column.").
- The **Analysis tab**: the four blocks — Input, Parameters or Model, Output, Result — and the
  footer (Update when data changes · Revert · the default button). The middle block per type:

| Analysis | Middle block |
|---|---|
| Built-in fit | Model name and formula · parameter table (Value, Fixed, ± Error) · Options (collapsed): Algorithm, Tolerance, Maximum iterations, Parameter errors |
| Polynomial | Order (1–9) · the same table |
| Multi-peak | Profile (Gaussian, Lorentzian) · Peaks (count) · Pick Centres · one group of rows per peak |
| Custom fit | Name · expression (the formula editor) · parameters (found automatically: every name that is not `x`, a constant or a function) · Save as My Function · My Functions list |
| FFT | Sampling (x column, or interval) · Real · Imaginary (optional) · Direction · Normalize amplitude · Shift results |
| FFT filter | Kind · Cutoff, or Low and High frequency · Keep DC |
| Smooth | Method · Left, Right, Order — or Points |
| Interpolate | Method · From · To · Points |
| Integrate | Method · From · To |
| Differentiate, Correlate, Autocorrelate, Convolute, Deconvolute | column pickers only |
| Column / Row statistics | Columns |

- `AnalysisDraft` holds the settings being edited. **Preview**: 100 ms after a change, run the
  analysis on the draft without committing and draw the result as a dashed ink overlay on the
  figure. For a fit not yet run, the preview is the model at the current initial values.
- The default button commits: `addDerivation` (first time) or `updateDerivation` (afterwards),
  adds the output series to the figure when "Add curve to figure" is on, and writes the result
  card. Selecting a derived series or table reopens the tab on that analysis. Result cards get
  **Edit Analysis**.
- **Quick fits** commit immediately with automatic initial values, then show the tab.
- **Multi-peak**: Pick Centres switches to a picking tool with the hint of UI design §12;
  markers show the chosen centres; Return finishes, Esc cancels.
- **Translate ▸ Vertical / Horizontal**: pick a point of the series, then the target position;
  the column is shifted by the difference (an ordinary undoable edit, with a confirmation
  sentence in the status bar: "Shifted y by 1.25").
- Failures appear in the Result block in the wording of `04-instruction-and-samples.md` §5.
- Settings pane **Fitting** (UI design §17). The Input block's Range offers the range-tool
  selection when one exists.

**Accept:** tests — for each analysis type: draft → commit creates the derivation with the
expected spec; editing the draft and committing again updates it (no second derivation);
revert restores the committed settings; preview does not change the project state; custom-fit
parameter detection on `y0 + A*exp(-x/t)` gives `y0, A, t`; a quick Gaussian fit on `D_gauss`
through the command produces the reference parameters · snapshots `analysis-gauss` (compare
with `docs/mockups/02-analysis.png`), `analysis-custom-fit`, `analysis-multipeak`,
`analysis-fft-filter`, `results-fit-card` · manual: change a data value and see curve, table
and card follow.

### M8 · Export, copy, print, performance, review

- **Export Figure** sheet (UI design §13) → PDF, SVG, PNG; All Figures → a folder.
  Edit ▸ Copy Figure puts PDF and PNG on the pasteboard. File ▸ Print… prints the page at its
  physical size (scale to fit when larger than the paper).
- `DavisTool bench` gains: scene build + draw for 5 series × 10,000 points; heatmap 500 × 500.
- Review all snapshots of this part against §20; write the review into `STATUS.md`.

**Accept:** a test exports the S03 figure to PDF and reads it back with PDFKit
(`PDFDocument(data:)?.string`): the axis titles and tick labels are found as text · PNG at 300 dpi has
1800 × 1350 pixels for the default size · budgets of architecture §14 for figures met (report
numbers) · the manual script in §3.

## 3. Manual script (the owner will run this too)

1. In a new project type the S03 data (or paste it), set roles X, Y, X error, Y error.
2. Select `y`, Plot ▸ Scatter: the figure opens beside the table with error bars.
3. Double-click the axis titles and type; drag the legend; zoom with the Zoom tool; ⇧⌘R.
4. Analysis ▸ Quick Fit ▸ Polynomial…, order 2, Fit: coefficients −1.130, 2.694, −0.2059.
5. Change a `y` value in the table: curve and result card change. Undo: both return.
6. Inspector ▸ Figure ▸ Size ▸ Single column; Theme ▸ Boxed.
7. Export PDF; open in Preview; zoom in: lines sharp, text selectable.
8. Plot gallery: make one figure of each type from suitable columns.
9. New matrix, formula `sin(x)*cos(y)`, coordinates −3…3; Plot ▸ Matrix ▸ Heatmap, then Contour.
10. Dark appearance: the page stays white; chrome is dark.

## 4. Definition of done for Part 3

1. `swift build` without warnings; `Scripts/test.sh` passes.
2. `build/gallery.png` shows every plot type correctly.
3. The S03 figure matches `docs/mockups/05-figure-style.png` in every property UI design §9
   specifies; remaining differences are listed with reasons.
4. All snapshots exist, reviewed, with the review in `STATUS.md`.
5. The manual script passes (state what you verified and what needs the owner).

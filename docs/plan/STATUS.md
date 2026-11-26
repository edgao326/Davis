# Status

Updated by whoever is implementing. Keep it short and factual.

## Progress

| Part | Milestone | State | Commit | Notes |
|---|---|---|---|---|
| 1 | M0 Scaffold | done | 919d0ab | Build clean; 6 scaffold tests pass; bundle verified; --selftest prints ok. |
| 1 | M1 Numerics A | done | cdcdcda | Numerics tests pass against rng, datasets, statistics, histogram, matrix, ticks and polynomial-fit golden groups. |
| 1 | M2 Numerics B | done | f640ae6 | FFT, filters, smoothing, interpolation, calculus, convolution and correlation tests pass against golden groups. |
| 1 | M3 Numerics C | done | 9db176c | Special functions, LM/simplex nonlinear fits, built-in models and guesses, and contours pass golden and acceptance tests. |
| 1 | M4 Formula language | done | f54a6d6 | Formula golden cases, row contexts, exact errors, references, suggestions and function-library documentation pass. |
| 1 | M5 Core model and edits | done | (this round) | Rework: RGBA "#RRGGBBAA" hex codec, FigureTheme per UI §9 (4 themes + 6 size presets), Figure 432x324/open-frame defaults, applyTheme/setFigureSize, PlotFactory role rules + mappingDescription, WorkspaceState Codable. |
| 1 | M6 Session, undo, live analyses | done | (this round) | Rework: ProjectSession class (snapshot undo, coalescing via injected clock, undoLimit), derivation edits (add/update/remove/freeze), DerivationEngine staleness + topological order + per-member cycle failure "These formulas refer to each other." + failure keeps output, DataRange masking, all §6 analyses + ResultCards. |
| 1 | M7 Files | done | (this round) | Rework: ProjectCodec package layout (manifest/project/workspace/data files; columns/matrices encode {kind,file,count} refs via userInfo box; version refusal; missing data -> empty column + warning). TextImporter all §9.2 rules; TextExporter CSV/TSV; LatexTable. |
| 1 | M8 Command-line tool | done | (this round) | demo output equals §3 exactly; import/info verified (81 rows x 2 cols on D_exp CSV); bench below. |

| 2 | M0 Document and launch | done | (this round) | .davis package document (ReferenceFileDocument + ProjectCodec), untitled project at launch, --selftest / --selftest-save / --snapshot flag dispatch, DebugEventLog open check: `opened roundtrip tables=1`. |
| 2 | M1 App shell | done | (this round) | Window shell (toolbar, sidebar, tab strip, two panes, inspector, Results panel, status bar), WorkspaceState panes/tabs/visibility Codable, WorkspaceModel + ProjectModel @Observable, EditorRegistry with read-only stand-in editors, DS tokens, snapshot scenes + Scripts/snap.sh, 8 PNGs visually checked against UI §20 and mockups. |
| 2 | M2 Command system | done | (this round) | AppCommand/CommandRegistry/CommandRunner, menus generated from the registry (this-part items only), command palette with FuzzyMatcher, disabled reasons per UI §15, ShortcutsWindow. Close Tab on ⌘W (system Close replaced via .saveItem group). |
| 2 | M0-M2 review fixes | done | (this round) | Toolbar order per UI §4 (explicit leading sidebar toggle; the split view's automatic toggleSidebar item is removed because .toolbar(removing:) cannot catch it), active tab without accent underline, single-tab inspector hides its tab control, status bar centre empty without a hint, panel collapse chevron.down, palette rows uniform with disambiguated submenu-leaf titles / enabled-before-disabled sorting / first enabled highlighted, disabled reasons "Select … to …" per §15, CommandDefinitions split by menu (<400 lines/file). |
| 2 | M3 Grid | done | (this round) | GridContainerView (corner/header/gutter/body in NSScrollView, flipped container so header sits on top), GridMetrics, GridSelection, GridClipboard, CellFormatter, --bench-grid = 5.36 ms/frame for a 1,000,000x20 table (budget 8 ms), grid-basic scene. |
| 2 | M4 Table editor | done | (this round) | TableGridAdapter (all edits via session.perform, typing/column-resize coalesce), table editor replaces the table stand-in, inspector Format tab (Column/Formula/Table), formula editor with columnFormula derivation + function browser + suggestion validity line, Sort/Dimensions/Go-to-Cell sheets, header+cell context menus per §7, Column/Row statistics commands (output opens in the other pane at >=1100 pt else a tab), scenes table-s03 (single pane, y selected, Format inspector) / table-formula / table-formula-error. |
| 2 | M5 Import and export | done | (this round) | ImportSheet (720x520) + ImportPreviewModel/ImportPreviewGrid with all 4 Import as modes, multi-file queue, type/role header menus, red-tinted unreadable cells, Remember these options (UserDefaults), Finder drag-and-drop onto sidebar and editor area, CSV/LaTeX export, TextImporter.readRaw/parseColumn additions, 6 ImportPreviewModelTests (incl. all Part 1 M7 fixtures), snapshots import-sheet and import-sheet-european (light + dark) visually checked. |
| 2 | M6 Matrix, note, results | done | (this round) | MatrixEditorView + MatrixGridAdapter (compact 22 pt one-line header with column index + x coordinate, no role bar, edit/paste/undo/operations) + MatrixInspector (Dimensions, Coordinates, Format, Formula with i/j/x/y chips, Operations) + MatrixSheets, NoteEditorView (NSTextView, body font, system find bar, undoable setNoteText), PanelView Results (newest first, search filter, 3-row cards, Copy/Markdown/LaTeX/Delete hover + context actions), ResultFormatter pure functions + tests, statistics & determinant write cards, snapshots matrix / note / results-panel (light + dark) visually checked. |
| 2 | M7 Settings | done | (this round) | Settings scene with General and Tables panes per UI §17, @Observable AppSettings backed by UserDefaults and mirrored to CoreDefaults.current (default table size, number format, decimal separator, missing tokens, undo levels), SettingsTests (round-trip + new table/session defaults), snapshot settings-tables (light + dark) visually checked. |
| 2 | M8 Accessibility, review, clean-up | done | (this round) | GridBodyView VoiceOver accessibility (row/column count label + active cell value + valueChanged notification on selection change per UI §19), moved last non-DS font literal (FormulaEditor) to DS.NSFonts.formula, serialized SettingsTests to eliminate CoreDefaults parallel test race, audited all Sources (<400 lines, 0 try!/print in libraries, 0 §15 wording violations), release bundle `build/Davis.app` built cleanly and `--selftest-save` passed. |
| 3 | M1 Plot foundations | done | (this round) | DavisPlot core without AppKit/SwiftUI: ElementRef, ScenePath, TextBlock, LabelMarkup (sub/super/bold/italic/Greek/escapes), TextMeasurer (CoreText), Scene/DataProvider, ScaleMap (linear/log10/inverted), DateTicks (UTC calendar-aligned), AxisTicks (automatic/scientific factoring/decimal/log/date/month/weekday/text, U+2212 minus), FigureLayout (measured margins, alignPlotAreas, auto ranges), SceneBuilder + SceneBuilder+Axes, CGSceneRenderer, SVGSceneWriter, FigureExport (PDF/PNG/SVG), HitTest, `DavisTool render`, 6 PlotFoundationsTests, rendered `build/renders/empty.{pdf,png,svg}` and visually checked PNG. |
| 3 | M2 XY series and legend | done | (this round) | Symbols (7 shapes), FunctionSampler (Cartesian/parametric/polar via DavisFormula), Decimation (min/max envelope <= 4*width*2), SeriesGeometry (line/spline natural-cubic & Catmull-Rom/steps/dropLines/error bars, NaN & masked breaks), SceneBuilder+Series (clipped to plotRect, hit-testable points), SceneBuilder+Legend (presets + custom, optional frame), 6 SeriesAndLegendTests, rendered `build/renders/s03.png` and compared with `docs/mockups/05-figure-style.png`: matches every UI §9 property (open frame, 0..12 / 0..10 ticks, minor ticks, #0072B2 5 pt circles + error bars with 3 pt caps, 1.25 pt ink quadratic curve, frameless top-right legend); only visible difference is ~2 pt tighter left/bottom outer padding per M1's exact 8 pt page padding rule. |
| 3 | M3 Bars, area, statistics, vectors | done | (this round) | SceneBuilder+BarsArea (grouped columns & horizontal bars with gap/offset, area to 0 or axis min, histogram via Statistics.automaticBins/histogram), SceneBuilder+StatsVectorsPie (box 5/25/50/75/95 + mean square + open-circle outliers, vectors XYXY & XYAM with arrowheads, clockwise-from-12-o'clock pie + slice legend), FigureLayout+Ranges, `DavisTool gallery --out build/gallery.png`, 4 BarsStatsVectorsPieTests, visually checked `build/gallery.png` (all 16 plots recognisable, clipped cleanly inside plot areas, Plain theme). |
| 3 | M4 Matrix plots | done | 28cac87 | ColorMaps (all 5 17-stop maps from `reference/numerics/colormaps.json` with linear sRGB interpolation, unsmoothed CGImage with row 1 at yFrom/bottom, quantized filled-contour bands, vertical colorBarImage), SceneBuilder+Matrix (heatmap, grayscale, contour, contourFilled, color bar with ticks/labels), MatrixEditorView Data \| Image segmented switch + colour map picker, 3 MatrixPlotTests, rendered and visually checked `build/renders/matrix-heatmap.png` and `build/renders/matrix-contour.png` (sample 9 peaks at (1,1) and (-1,-0.5), 8 closed contour loops, crisp viridis color bar). |
| 3 | M5 Figure editor: canvas, selection, tools | done | 01558ed | FigureEditorView + FigureCanvasNSView (backdrop, paper-white page with hairline border & shadow, fit-zoom <=200%, Cmd+/Cmd-/Cmd0, pinch, scroll-over-axis zoom, revision-cached Scene rendering via CGSceneRenderer), CanvasSelection + FigureBreadcrumb + InPlaceTextEditor, all 8 tools behind CanvasTool protocol (Pointer, Zoom, Pan, DataReader, Range, Text, Line, Arrow) with coalesced drags, Option-drag point move, Delete point mask, SceneBuilder+Annotations, toolbar tool segmented control + Plot/Analyze items, status bar cursor coordinates, 6 FigureToolsTests, snapshots `figure-s03` & `figure-s03-dark` visually compared against `docs/mockups/01-main-window.png`. |
| 3 | M6 Figure inspector, gallery, menus | done | 50f3a47 | FigureInspector (Figure/Axes/Series/Text scopes with page size presets, themes, font, layer add/arrange, axis/grid/scale/range, series line/symbol styling, text markup & symbol picker), FigureDataTab (series bindings, Show in Table, Add Series), PlotGalleryPopover (16 code-drawn glyphs + PlotFactory mapping sentence), LayerArrange (2×1, 1×2, 2×2, one-per-series), Plot & Figure menus/commands, Figures Settings pane, 3 FigureInspectorTests, all 7 M6 snapshots (`figure-inspector-figure/axes/series/text`, `plot-gallery`, `figure-two-axes`, `figure-panels`, light + dark) visually checked against UI §20. |
| 3 | M7 Analysis | done | 5be0c7a | AnalysisDraft (non-mutating preview, commit add/update without duplicate, revert, custom-fit parameter detection, My Functions persistence), AnalysisTab (4 blocks Input/Model/Output/Result + footer matching `docs/mockups/02-analysis.png`), FitParameterTable + AnalysisForms (all fit + FFT/filter/smooth/interpolate/integrate/differentiate/correlate/convolve/statistics forms), PeakPickerTool & TranslateTool (vertical/horizontal), dashed ink preview overlay on FigureCanvasNSView, Analysis menu/commands (Quick Fit, Multi-Peak, Custom Fit, non-fit analyses, Translate), Edit Analysis on ResultCards, Fitting Settings pane, 3 AnalysisUITests, all 5 M7 snapshots (`analysis-gauss`, `analysis-custom-fit`, `analysis-multipeak`, `analysis-fft-filter`, `results-fit-card`, light + dark) visually checked. |
| 3 | M8 Export, copy, print, performance, review | done | 6e4cde4 | ExportFigureSheet (PDF/SVG/PNG with DPI & transparent background), Export All Figures to folder, Edit ▸ Copy Figure (PDF + PNG on NSPasteboard), File ▸ Print… (physical size scaled to fit paper via NSPrintOperation), 2 ExportAndPrintTests (S03 PDF text selectable via PDFKit; 300 dpi PNG = 1800×1350 px), hoisted ColorMaps stops lookup (500×500 heatmap 0.661s → 0.006s), `DavisTool bench` all 7 benchmarks ok (5×10k scene build+draw 0.030s ≤ 0.05s; 500×500 heatmap 0.006s ≤ 0.10s), all files audited <400 lines, `Scripts/bundle.sh` clean, all Part 3 snapshots (13 scenes light + dark, plus `s03.png`, `gallery.png`, `matrix-heatmap.png`, `matrix-contour.png`) reviewed against UI §20. |
| 4 | M1 Samples | done | (this round) | SampleBuilder (10 deterministic samples + 3 table-only tutorial variants with SplitMix64 UUID remapping and fixed timestamp `2026-01-01T00:00:00Z`), deterministic sorted encoding for `[UUID: T]` maps in `ProjectState` and `Derivation`, `.date` column support in `DerivationEngine.resolve`, `DavisTool make-samples --out Sources/DavisUI/Resources` generating 13 `.davis` packages with 480×360 `preview.png` thumbnails + 4 `SampleData` CSV/TSV files, `SampleCatalog` in DavisUI, 3 `SampleTests` (all derivations ok, all figures render, samples 3/5/6 match `poly2_unweighted`/`fit_exp_decay`/`fit_two_gauss` goldens, byte-identical regeneration), visually inspected all 10 sample `preview.png`s (fixed box plot grouping, heatmap legend suppression, and calendar date ticks on `time-series`). |

(Add a row per milestone as you go. State: not started · in progress · done · blocked.)

## Deviations

Changes to anything fixed in `docs/` — what, where, why.

The architecture says “47 legacy” formula functions, but `reference/legacy/formula-functions.md` and the architecture list itself contain 46 names. All 46 are implemented.

ProjectCodec shape: `[UUID: T]` dictionaries encode as flat alternating `[key, value, ...]` arrays in project.json (Swift synthesis); the codec replaces `values` inside that shape rather than re-keying to objects — the package layout and `{kind,file,count}` references are as specified.

Interpolate/integrate `from`/`to`/`points` produce a uniform grid (architecture §6); the golden interpolation `query_x` values are checked through a 0.01-step grid that contains them.

Part 2, M0-M2 platform adaptations (implementation details, no spec change):
- `@FocusedSceneValue`/`FocusedSceneValues` do not exist in this SDK; `@FocusedValue`/`FocusedValues` used instead.
- `shell-min-size` scene shows two panes with the inspector collapsed: sidebar (220) + inspector (280) + editor minimums exceed the 960 pt minimum window width, so a minimized window cannot keep the inspector open. The scene still exercises the 960x600 minimum.
- `CommandsBuilder` allows ~11 elements; `DavisCommands.body` is split into nested `Commands` structs to stay under the cap.
- swift-testing `.serialized` on a standalone test function is a no-op (emits a warning); the Process-spawning flag test lives in a `@Suite(.serialized)` wrapper so it does not race the parallel runner.

Part 2, M3-M4 implementation notes:
- Status-bar statistics use 4 significant digits (the form the mockup's right slot shows: "n 9   mean 5.189   sd 2.079   min 2   max 8.3   sum 46.7").
- `GridContainerView` is `isFlipped = true`; header/corner/gutter frames are laid out top-down. The split view's automatic `toggleSidebar` toolbar item is removed at runtime in `WindowAccessor` — `.toolbar(removing: .sidebarToggle)` does not catch it.
- Snapshots open the function browser via `WorkspaceModel.showFunctionBrowser`, which renders it inline under the formula editor (a real `popover` is a separate window and cannot appear in an off-screen capture).

## Bench (DavisTool bench, release, arm64)

| operation | budget | measured |
|---|---|---|
| Formula recompute, 1,000,000 rows | 0.50s | 0.282s |
| Nonlinear fit, 100,000 points, 4 parameters | 0.50s | 0.051s |
| FFT, 1,048,576 points | 0.20s | 0.038s |
| Paste 100,000 x 10 cells | 1.00s | 0.026s |
| Encode+decode, 50 tables x 10,000 rows | 1.00s | 0.008s |

## Blocked

Checks that still fail after three attempts — what was tried, exact error text.

_None._

## Open questions for the owner

_None._

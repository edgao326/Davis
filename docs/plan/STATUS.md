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
| 4 | M1 Samples | done | d0c6502 | SampleBuilder (10 deterministic samples + 3 table-only tutorial variants with SplitMix64 UUID remapping and fixed timestamp `2026-01-01T00:00:00Z`), deterministic sorted encoding for `[UUID: T]` maps in `ProjectState` and `Derivation`, `.date` column support in `DerivationEngine.resolve`, `DavisTool make-samples --out Sources/DavisUI/Resources` generating 13 `.davis` packages with 480×360 `preview.png` thumbnails + 4 `SampleData` CSV/TSV files, `SampleCatalog` in DavisUI, 3 `SampleTests` (all derivations ok, all figures render, samples 3/5/6 match `poly2_unweighted`/`fit_exp_decay`/`fit_two_gauss` goldens, byte-identical regeneration), visually inspected all 10 sample `preview.png`s (fixed box plot grouping, heatmap legend suppression, and calendar date ticks on `time-series`). |
| 4 | M2 Welcome and launch | done | d73009f | WelcomeView (760×520, matching `03-welcome.png` and `04-welcome-learn.png` with left actions/Recents, Learn/Samples segmented picker, 3-column thumbnail grid with real `preview.png`s, 6 tutorials with persistent `TutorialProgress` checkmarks, Open the Handbook link, and Show this window at launch checkbox), `LaunchCoordinator` + `DavisDocument(request:)` opening samples as clean untitled copies, `File ▸ Open Sample ▸ …`, `Window ▸ Welcome to Davis` (`⇧⌘1`), `Window("Welcome to Davis")` scene in `DavisApp`, 4 `WelcomeTests`, snapshots `welcome-samples` and `welcome-learn` (light + dark) visually compared against mockups. |
| 4 | M3 Guided tutorials | done | 34ebdc5 | `Tutorial` Codable model + `TutorialCatalog` loading all 6 `Resources/Tutorials/*.json`, `TutorialChecker` (pure `(ProjectState, WorkspaceState, SessionEvents) -> Bool` for all 16 check kinds), `TutorialActions` (21 single-undo `Do It for Me` actions), `TutorialRunner` (auto-advance on `project.revision` change, persistent `TutorialProgress`), collapsible 44 pt `GuideBar` docked above `EditorArea` in `ProjectWindow`, `Help ▸ Tutorials ▸ …` menu commands, 3 `TutorialTests` (JSON decode + known kinds/actions, full end-to-end replay of all 6 tutorials via `perform`, negative test for every check kind), snapshots `guide-bar` and `guide-bar-details` (light + dark) visually checked. |
| 4 | M4 Handbook | done | 34061c5 | Native `HelpMark` parser + `HelpMarkView` renderer (no WebView; front matter, headings/anchors, bold/italic/code, lists, fenced code, images, pipe tables, callouts, page links, `davis://` action buttons), `HandbookIndex` (9 sections, 44 pages: 40 authored + 4 generated live by `DavisTool docs` from `CommandRegistry`, `FunctionLibrary`, `BuiltinModel`), ranked search (title > heading > keywords > body), `HelpTopics` + `InspectorSection(helpTopic:)` `ⓘ` button, 900×640 `HandbookWindow` wired in `DavisApp` and `Help` menu (`Davis Handbook` `⌘?`, `Function Reference`, `Coming from SciDAVis`), 5 `HandbookTests`, snapshots `handbook-page` and `handbook-search` (light + dark) visually checked. |
| 4 | M5 Python | done | b2937ce | Out-of-process JSON-RPC 2.0 host (`Support/python/davis_host.py`, stdlib-only, stdout/stderr notifications, persistent namespace, SIGINT `KeyboardInterrupt` handling) + `Support/python/davis.py` (`table`, `tables`, `new_table`, `matrix`, `plot`, `fit`, `log` with optional NumPy), `PythonLocator` (Settings / `$DAVIS_PYTHON` / Homebrew / pyenv / `/usr/bin/python3` ≥ 3.9), `BridgeProtocol`, `BridgeHandlers`, `PythonBridge` (single `perform("Run Script")` undo step per `exec`, SIGINT Stop, Restart), `ConsoleView` (with no-Python empty state opening `python.setup`), `ScriptEditor`, `Scripts/bundle.sh` copies `Support/python` into `Contents/Resources/python`, 2 `PythonBridgeTests` (all 6 M5 acceptance checks green), snapshots `console`, `console-no-python`, `script-editor` (light + dark) visually checked. |
| 4 | M6 SciDAVis project import | done | d1a8a95 | `SciprjReader` (`.sciprj` and `/usr/bin/gzip -dc` `.sciprj.gz`, folders, tables, matrices, notes, best-effort `<multiLayer>`/`<graph>` figures, clean `SciprjError` on truncated/invalid files), `SciprjTableXML` (tables, roles, storage, numeric formats, comments, formulas with `%\n` continuation parsed into `.columnFormula` derivations, matrices with coordinates & display format), `SciprjGraph` (titles with `<b>`/`<i>`/`<sup>`/`<sub>` conversion, enabled axes, explicit `scale` bounds, curve styles & table/column matching), `LegacyImportReport` + `LegacyImportSheet` + `File ▸ Import SciDAVis Project…` + `LaunchRequest.legacyProject`, regenerated `reference-menus.md`, 4 fixtures copied to `Tests/Support/legacy/`, 5 `SciprjImportTests` passing on all 4 fixtures + `.sciprj.gz` + truncated input. |
| 4 | M7 Polish | done | 9f34fd8 | Added `PolishAuditTests` auditing every `String(localized:)` literal across `Sources/` against UI §15 (0 trailing `!`, 0 `Please`), verifying every `.swift` file is under 400 lines (trimmed `SnapshotScenes.swift` from 403 to 397 lines), and 0 Swift `print(` calls in library targets; added VoiceOver `accessibilityLabel()` summary to `FigureCanvasNSView`; fixed `SampleBuilder` column-format isolation against `CoreDefaults`; regenerated all 72 snapshots (36 scenes light + dark); ran release `DavisTool bench` + `DavisApp --bench-grid` (all 8 budgets met). |
| 4 | M8 Release | done | 1f4a5df | `DavisTool make-icon --out Support/AppIcon.iconset` (Core Graphics white rounded square + ink L-axis + `#0072B2` blue curve with 3 points across all 10 sizes, visually checked `icon_512x512@2x.png`) + `iconutil -c icns` → `Support/AppIcon.icns`; `Support/Info.plist.template` (`.davis` exported Editor package, `.sciprj` imported Viewer, `CFBundleIconFile=AppIcon`, `LSMinimumSystemVersion=15.0`); updated `Scripts/bundle.sh`; added `Scripts/release.sh` (release build, bundle, Developer ID or honest ad-hoc signing, optional `notarytool` + `stapler`, `codesign --verify --deep --strict`, `hdiutil create` → `build/Davis-1.0.0.dmg`, 3.9 MB); verified mounted DMG `Davis --selftest` → `ok` and `codesign --verify --deep --strict` → `ok`; wrote root `README.md` with `docs/screenshots/davis-main.png`. |
| 4 | SciDAVis figure styling | done | f8b737d | File Open and Import SciDAVis Project share style-aware `SciprjReader` for plain and gzip projects. Imports curve pens, marker shape/size/fill/outline, plot and axis and legend typography, and legend placement. Tests cover legacy palette and ARGB records, gzip, model round-trip, and the rendered scene. |
| Post-1.0 | Step 1: Image Import & Find/Replace | done | (this round) | Implemented `File ▸ Import Image as Matrix…` (`ImageMatrixImporter` + `ImageImportSheet`: PNG/JPEG/TIFF/BMP/GIF/HEIC/WebP, luminance/R/G/B/A channels, 0–255 or 0–1 scale, preview, undoable matrix creation) and `Edit ▸ Find…` (`⌘F`, `FindReplaceEngine` + inline `FindReplaceBar` in `TableEditorView` and `NoteEditorView`: match case, Previous/Next selection & scroll, Replace, single-undo Replace All); added 8 tests (`ImageMatrixImporterTests`, `FindReplaceTests`); visually verified `import-image` and `find-replace` light + dark snapshots. |

| 4 | Follow-up: all-screen light/dark polish | done | (this round) | Fixed clipped table/matrix digits and generated-column selection/grid layering; context-specific ordered toolbar; shared 88 pt inspector labels and left-aligned sections; bounded figure/analysis scrolling with pinned footer; semantic canvas/paper colors without shadow; full matrix operation wording; aligned import/settings numeric fields; Welcome caption wrapping/simplified borders; Handbook title wrapping/page reset; canonical figure-size picker tags. Window-server snapshots now include native sidebar/inspector layers. Added all Settings panes to snapshot coverage. Rebased over both parallel feature changes; warning-free build, all 231 tests pass, grid 5.61 ms/frame (<8 ms), 82 after PNGs opened/viewed against UI §20 and mockups (74 before PNGs retained, including supplemental Figures Settings). Report and before/after PNG archive delivered with session; no release DMG built. |

| 4 | Runtime follow-up: visible sample panes, palette focus, import and wrapping | done | (this round) | Fixed sample producer/bundled workspace split flags and restored focused panes in legacy files; regression tests plus all 232 tests pass. Quick Actions now takes keyboard focus after native editor insertion; toolbar/Cmd+K typing leaves notes intact. Native existing-fit rerun keeps one output; extra table in earlier test was an intentional New Quick Fit. Live CSV file-picker/options/import preserves headers and all nine values. Explicit long-title Welcome fixture renders two lines in light/dark (shipped titles fit in one line). 84 after PNGs viewed. [Runtime recording](https://app.devin.ai/sessions/7260156f47474284b03ca5b1c384f9be?testRecording=f195746f-04ee-4a4b-934c-e9c8519ed58a). |

| Post-1.0 | 3D plots | done | (this round) | Matrix and function surfaces; table XYZ scatter, line and bars; drag rotation, scroll/pinch zoom, axes and a color scale; settings and view saved in `.davis`. SciDAVis `<SurfacePlot>` import covers those sources and styles. Warning-free build, 238 tests pass, and all five 3D scenes viewed in light and dark. Combined release deferred. |
| Post-1.0 | Decay workflow | done | (this round) | From the active Decay table, **6 clicks → 4**. Before: click `t`, Shift-click `signal`, open Plot, choose Scatter, open Quick Actions, choose Quick Fit Exponential Decay (search typing not counted). After: click `t`, Shift-click `signal`, open Plot, choose Scatter + Exponential Decay Fit. Opening the table adds one click to either path. On a copy of the decay sample with a linked deterministic Y-error column, the new plot showed automatic `t` and `signal` axis titles, error bars, and the fit curve; Analysis opened with Y error bars weighting, all three fitted parameters, and their ± errors. The packaged sample is golden-checked and byte-compared to its regeneration, so the weighted test fixture leaves it unchanged. |

| Post-1.0 | Figure zoom and fit overlays | done | (this round) | Clip zoomed 2D figures to their editor viewport; keep the native toolbar background visible and enable the View zoom commands for 2D figures. Add Linear Fit uses the selected series' data and axes, weighting by Y error bars without changing the original series. Regression tests cover 2D page zoom and a weighted scatter in a second layer; checked fitted and zoomed figures in light and dark. |

| Post-1.0 | Figure data series picker | done | (this round) | The figure Data tab adds and edits table-backed series with explicit X/Y and uncertainty columns for the selected layer. Existing gallery series still follow column roles. Build, 44 focused tests, light/dark picker snapshots, and native add with both error columns and undo verified. |
| Post-1.0 | Histogram bin controls | done | (this round) | Format ▸ Series switches histograms between automatic bins and fixed bounds and width. Invalid manual configurations fall back to automatic bins. Build, 15 focused tests, light/dark snapshots, and native fixed-bin editing verified. |
| Post-1.0 | Axis ticks and labels | done | (this round) | Format ▸ Axes sets tick direction and spacing, label visibility, format, precision, and rotation. Build, 14 focused tests, light/dark snapshots, and native spacing and rotation edits verified. |
| Post-1.0 | 2D function curves | done | (this round) | Plot ▸ Function creates Cartesian, parametric or polar figures; the Data tab adds and edits curves in a layer. Build, 13 focused tests, light/dark snapshots, and native create, edit and overlay verified. |
| Post-1.0 | Top and right axis assignment | done | (this round) | Format ▸ Series assigns horizontal and vertical axes and shows secondary axes on assignment. Undo restores assignment and visibility; point dragging, zoom and pan use the assigned scales. |
| Post-1.0 | Frequency count, signal commands, matrix row/column editing | done | (this round) | Analysis ▸ Frequency Count (live bins/quantity/sum/percent, automatic or fixed bins), Analysis ▸ Correlate/Autocorrelate/Convolve/Deconvolve on selected columns, Matrix ▸ Insert/Delete Rows and Columns and Clear from the cell, header and row-gutter context menus. Fixed: editors now rebind when switching table/matrix tabs in one pane, matrix selection statistics refresh after edits. `Scripts/test.sh` and native verification of each command. |

| 2.0 B | Live-analysis contracts | done | (this round) | Typed study preflight and results, stable cards and provenance, distinct pause/freeze/failure, and a versioned save gate. Statistical methods and inspector forms follow in their own pieces. |

(Add a row per milestone as you go. State: not started · in progress · done · blocked.)

### Post-1.0 statistics

The Statistics menu and table toolbar expose live column/row summaries, quartiles, frequency count,
and Pearson/Spearman correlation. The new tools skip masks and non-finite data; correlation uses
aligned row pairs. The numerical, derivation and command registry tests pass.

## Davis 2.0

Implementation status for the [student-friendly analysis plan](davis-2/02-build-pieces.md).

| Piece | Scope | State |
|---|---|---|
| A | Function bar and workspace shell | implemented |
| B | Live-analysis and result contracts | done |
| C | Descriptive and inferential statistics | implemented |
| D | Fit diagnostics and signal workflow | implemented: weighted fit diagnostics and live FFT, filtering, and smoothing in the Analysis inspector |
| E | Data preparation | implemented: file/clipboard preview and undoable masks in the function bar’s Data menu |
| F | Statistical and diagnostic plots | implemented: grouped box, normal Q–Q and residual mappings with live figure sources |
| G | Results notebook and portable export | implemented: linked and frozen blocks, source navigation, and Markdown with PNG assets |
| H | Learning content and sample lab | done |
| I | Integrate and validate the student workflow | implemented; see verification limits below |

Piece A adds the native workflow bar, figure-local tools, and the shared Analysis inspector
with pinned inputs and inline draft replacement. The form registration seam is ready for
later pieces without a dependency on B. Verified with the full test suite, light/dark shell
snapshots (including the 960 × 600 content area), and native keyboard access to figure tools.

Piece H adds the Cooling Lab sample, four lab CSVs (two pilots for an unseen-data run), the
tutorial "From measurements to a report" with a `columnHasRole` check, and a Learn handbook
section on choosing an analysis, uncertainty, missing data, fit checks, relationships and
reporting, with `study.*` help topics for the inspector. Wording uses the commands of C, E and G as they
landed; recheck the fit-diagnostics wording when D lands. No student trial has been run.

Piece I covers the reaction-time comparison and weighted spring-fit journeys in the workflow
suite: CSV/paste, diagnostic figures, Notebook export, save/reopen, live edits without duplicate
blocks, undo, freeze and re-export. Fixed Notebook export for diagnostic plots backed by virtual
tables. Native smoke checks exercised prose deletion, paused-fit staleness, existing-folder export
wording, FFT filtering, failed-fit recovery, legacy project opening, CSV export, and keyboard
and VoiceOver navigation. PDF/PNG/SVG exports were checked with DavisTool.

The Cooling Lab tutorial ran in the app through the weighted fit, residual plot and Markdown
report. The pilot spring data also produced a report with residuals in the app; the reaction-time
journey was covered by automation, not a separate native walkthrough. Friction: the residual
mapping needs the fitted plot or its source selected, and Results' context menu is the direct
route from the tutorial's fit to Notebook. Tutorial copy now names those steps and explains how to
read the summary's count. This was an implementation walkthrough, not a student trial.

## Deviations

Changes to anything fixed in `docs/` — what, where, why.

Davis 2.0 extends architecture §6 with the result-only `DerivationSpec.study` case and
optional study results/provenance. Under §9.1, packages containing a study, notebook content or
an open notebook tab write manifest version 2 so Davis 1.x rejects features it cannot preserve.
The single notebook is an optional project field; its virtual editor tab is keyed by the project root
and never participates in folder edits.

A result parameter with no value or error (such as the error of a median, stored as NaN) omits that key in `project.json`, because JSON has no NaN; before, saving a project with column statistics failed. Reading treats a missing key as NaN.

Fit results (§6) can now include source-aligned diagnostics, and FFT settings can pin a row
scope. Both additions are optional so existing projects still load with their previous defaults.

Davis 2.0 text import (§9.2) uses logical records for quoted multiline cells and falls back to
a detected tab, comma or semicolon for ragged rows when no consistent delimiter wins. This keeps
blank spreadsheet fields and uneven rows in the same preview for both file import and clipboard.

Diagnostic figures retain their source mapping under architecture §4.3 rather than storing
duplicate values in a visible table. Packages with a diagnostic figure also write manifest
version 2 so older Davis does not open a figure with unresolved plot data.

The approved post-1.0 3D plots extend the originally 2D scope (product design §4,
architecture §4.3 and §11). Figures can carry an optional, single `Plot3D` alongside
the unchanged 2D model and package version. 3D figures use the same scene and export
pipeline, with an orthographic camera and a dedicated Format inspector in place of 2D
tools. Surface grids over 101 samples per dimension are sampled for display. Legacy
`<SurfacePlot>` records follow SciDAVis's `Graph3D::saveToString`; ribbon sources,
legacy rendering styles, exact rotation, and custom palettes are not reproduced.

- Inspector sections 0–1: pop-up menus fill the table-inspector control column; automatic new-column formatting uses decimal places. The project codec still reads legacy automatic significant-digit settings unchanged; the inspector shows those as Significant digits. Scientific precision retains the stored mantissa-place count and displays it as significant digits (one greater).
- The table's Display Label is the title of newly created plots. It is distinct from a column's long name (axis metadata).
- New plain plots and grid headers share the column-role palette. Explicitly linked axis errors take precedence over the legacy adjacent-column convention. X errors draw horizontal bars; the existing least-squares fit weights use Y uncertainty.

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

## Bench (DavisTool bench + DavisApp --bench-grid, release, arm64)

| operation | budget | measured |
|---|---|---|
| Formula recompute, 1,000,000 rows | 0.50s | 0.181s |
| Nonlinear fit, 100,000 points, 4 parameters | 0.50s | 0.037s |
| FFT, 1,048,576 points | 0.20s | 0.027s |
| Paste 100,000 x 10 cells | 1.00s | 0.024s |
| Encode+decode, 50 tables x 10,000 rows | 1.00s | 0.008s |
| Scene build+draw, 5 series x 10,000 pts | 0.05s | 0.036s |
| Heatmap 500 x 500 build+draw | 0.10s | 0.007s |
| Grid draw (`DavisApp --bench-grid`) | 8.00 ms/frame | 4.14 ms/frame |

## Blocked

Checks that still fail after three attempts — what was tried, exact error text.

_None._

## Open questions for the owner

_None._

# Part 4 · Learning, samples, Python, legacy import, release

What makes the app approachable and shippable: samples, the Welcome window, guided tutorials,
the handbook, Python scripting, import of SciDAVis projects, a final polish pass and packaging.

**Read first:** `AGENTS.md`, `docs/04-instruction-and-samples.md` (the specification for most of
this part), `docs/02-ui-design.md` §11, §14, §15, §17–20, `docs/03-architecture.md` §9.3, §12,
§13, `docs/00-prototype-analysis.md`, `docs/01-product-design.md` §6 and §8.
Look at `docs/mockups/03-welcome.png` and `04-welcome-learn.png`.

**Do not build:** 3D plots, Origin/Excel import, translations, a bundled Python, auto-update.

## 1. Ground rules for this part

- **Write new words.** `reference/handbook-src/` is the legacy handbook (GNU FDL). Use it only as
  a list of topics. Do not copy or paraphrase sentence by sentence. Do not ship anything from
  `reference/` inside the app.
- Samples, tutorials and generated handbook pages are **produced by code and committed**; a test
  regenerates them and fails if the committed files differ. Nothing is hand-edited afterwards.
- Text follows `04-instruction-and-samples.md` §6.3 and UI design §15.

## 2. Milestones

### M1 · Samples

- `Sources/DavisCore/Samples/SampleBuilder.swift` (+ one file per sample): builds the
  `ProjectState` and `WorkspaceState` of each of the ten samples in
  `04-instruction-and-samples.md` §4 from `ReferenceData`, `PlotFactory` and derivations, plus the
  "About this sample" note. Also the three table-only tutorial variants.
- Deterministic: item and column IDs come from a `SplitMix64` seeded per sample; dates are the
  fixed value 2026-01-01T00:00:00Z. Two runs produce byte-identical files.
- `DavisTool make-samples --out Sources/DavisUI/Resources` writes `Samples/<id>.davis`
  (with `preview.png` rendered by the plot engine at 480 × 360 px) and `SampleData/*.csv|tsv`
  (the four files of §4). Run it and commit the output.
- `SampleCatalog` in `DavisUI`: id, title, tag, summary, package URL, thumbnail.

**Accept:** tests — each sample builds; every derivation has status ok; every figure builds a
scene with at least one series item; the fit results of samples 3, 5 and 6 equal the reference
groups `poly2_unweighted`, `fit_exp_decay`, `fit_two_gauss`; regenerating gives files identical
to the committed ones (compare `project.json` and data files) · open the ten `preview.png` files
and look at them: each shows its figure in the Plain theme.

### M2 · Welcome window and launch

- `LaunchRequest`: what the next new document should contain — `.empty`, `.sample(id)`,
  `.tutorial(id)`, `.importFile(URL)`. It is set, then `NSDocumentController.shared.newDocument(nil)`
  is called; the `DocumentGroup`'s `newDocument` closure consumes it
  (`DavisDocument(request: LaunchRequest.take())`). Samples therefore always open as **untitled
  copies**.
- `WelcomeWindowController`: an `NSWindow` (760 × 520, not resizable) hosting the SwiftUI view of
  `04-instruction-and-samples.md` §2: New Project, Open…, Import Data…, Recent
  (`NSDocumentController.shared.recentDocumentURLs`), Learn, Samples, the launch checkbox.
  Shown at launch when the setting is on and no document was reopened; Window ▸ Welcome to Davis
  (⇧⌘1) and Help ▸ Show Welcome Window bring it back. `applicationShouldOpenUntitledFile` now
  returns false.
- File ▸ Open Sample ▸ and Help ▸ Open Sample ▸ list the catalog. The command palette gets the
  Samples group.

**Accept:** tests — `LaunchRequest` take-once semantics; a document made from `.sample(id)` has
the sample's state and no file URL · snapshots `welcome-samples`, `welcome-learn` (light, dark);
compare with the mockups · manual: launch → Welcome appears; click a sample → an untitled
window with the note and the figure; ⌘S asks where to save. (This is the first runtime use of
`newDocument(nil)` with `DocumentGroup`; if it does not create a window, record the behaviour
under "Blocked" with what you observed.)

### M3 · Guided tutorials

`Sources/DavisUI/Tutorials/`: `Tutorial.swift` (Codable model), `TutorialCheck.swift`,
`TutorialActions.swift`, `TutorialRunner.swift` (`@Observable`: current step, completion,
progress), `GuideBar.swift`. Resources: `Tutorials/<id>.json` for the six tutorials of §3.3.

- Format, checks, guide-bar behaviour exactly as in `04-instruction-and-samples.md` §3.
- Checks are pure functions `(ProjectState, WorkspaceState, SessionEvents) -> Bool`.
  `SessionEvents` records "imported a table" and "exported a figure" for the window's lifetime.
- `TutorialActions`: one function per `perform` name, built only from registered commands and
  model edits, each wrapped in a single `perform` named after the step.
- Progress (completed tutorial ids, last step) in user defaults. Help ▸ Tutorials ▸ lists them.

**Accept:** tests — every JSON decodes; every `check.kind` and `perform` name is known; **for
each tutorial, starting from its start state and running each step's `perform` in order makes
each step's check pass** (steps with `manual` and no `perform` are skipped) · each check has a
negative test · snapshots `guide-bar` (collapsed), `guide-bar-details` · manual: do tutorial 1
entirely by hand.

### M4 · Handbook

`Sources/DavisUI/Handbook/`: `HelpMark.swift` (parser → blocks and inlines), `HelpMarkView.swift`
(native rendering), `HandbookWindow.swift`, `HandbookIndex.swift` (contents + search),
`HelpTopics.swift` (topic id → page and heading).

- The Markdown subset of §6.1, nothing more. Unknown syntax renders as plain text.
- `davis://sample/<id>`, `davis://tutorial/<id>`, `davis://command/<id>` links are drawn as small
  buttons and run through `LaunchRequest` or the command registry.
- Search per §6.1; results also feed the palette's Help group.
- `DavisTool docs --out Sources/DavisUI/Resources/Handbook/reference` generates the menu,
  shortcut, function and fit-model pages from `CommandRegistry`, `FunctionLibrary` and
  `BuiltinModel`. (Add `DavisUI` to the dependencies of the `DavisTool` target for this.)
- **Write the pages** listed in §6.2 as Markdown files with front matter, in the style of §6.3.
  Each feature page links to its sample. "Coming from SciDAVis" maps every item of
  `reference/legacy/menus-default-en.menudat` and `menus-with-graph-en.menudat` to its new place
  (or says "not in this version" for 3D and templates).
- Pictures: `Scripts/snap.sh --handbook` renders the named scenes the pages use into
  `Resources/Handbook/images/`; figures come from the samples via `DavisTool render`.
- ⓘ buttons: every `InspectorSection(helpTopic:)` and every analysis form opens its topic.
  Help ▸ Davis Handbook (⌘?), Function Reference, Keyboard Shortcuts, Migrating from SciDAVis.

**Accept:** tests — parser cases for every element of the subset; every internal link, heading
anchor, `davis://` link and image reference in every page resolves; every `helpTopic` used in
code exists; every page has `title` and `summary`; generated pages are up to date; searching
"gauss" ranks "Fitting a built-in model" in the first three, "csv" finds "Importing a file";
no page contains "!" at the end of a sentence or the word "Please" · snapshots
`handbook-page`, `handbook-search`, `handbook-page-dark` · read five pages of your choice as a
new user would and fix anything unclear.

### M5 · Python

`Support/python/davis_host.py`, `Support/python/davis.py`;
`Sources/DavisUI/Scripting/`: `PythonLocator.swift`, `PythonBridge.swift`, `BridgeProtocol.swift`
(Codable messages), `BridgeHandlers.swift` (Python → app requests), `ConsoleView.swift`,
`ScriptEditor.swift`.

Implement architecture §13.

- `davis_host.py`: read JSON lines from the real stdin; replace `sys.stdout`/`sys.stderr` with
  writers that emit `output` notifications; keep one namespace dictionary across `exec` calls;
  on error send the formatted traceback; a `KeyboardInterrupt` ends the current `exec` cleanly.
  Only the Python standard library.
- `davis.py`: the API of architecture §13 (`table`, `tables`, `new_table`, `matrix`, `plot`,
  `fit`, `log`); column access returns NumPy arrays when NumPy can be imported, lists otherwise.
- `PythonBridge`: start on first use; line-buffered reading with a readability handler;
  requests from Python are answered on the main thread; each `exec` is one
  `perform("Run Script")`; Stop sends SIGINT, Restart terminates and relaunches.
- Console tab (UI design §14): output, input line with history (↑ ↓), interpreter status,
  Clear, Restart. Script notes (New ▸ Script) with the header of UI design §11 and the
  **Script** menu. Settings ▸ Scripting (path, Detect, version).
- No Python found: the console and script header show the empty state of UI design §15 with
  Set Up Python… opening the handbook page "Setting up Python". Nothing else is affected.
- `bundle.sh` copies `Support/python` into `Contents/Resources/python`.

**Accept:** tests (skipped with a clear message when no interpreter is found; on this machine
`/opt/homebrew/bin/python3` exists) — `print(1+1)` yields output `2`; a syntax error returns a
traceback; `davis.table("T")["x"]` returns the column; assigning a list creates a column and it
is one undo step; `davis.fit(t, x="x", y="y", model="exp_decay")` on D_exp returns the reference
parameters; `while True: pass` stops within 2 s of Stop and the bridge still answers
afterwards; a wrong interpreter path gives the "not found" state · snapshots `console`,
`script-editor`, `console-no-python`.

### M6 · Import of SciDAVis projects

`Sources/DavisIO/Legacy/`: `SciprjReader.swift`, `SciprjTableXML.swift`, `SciprjGraph.swift`,
`LegacyImportReport.swift`. Fixtures: copy the four files of `reference/samples/` to
`Tests/Support/legacy/`.

- Structure as described in architecture §9.3. `.sciprj.gz` is decompressed with
  `/usr/bin/gzip -dc` through `Process`.
- Tables: columns (name, type/mode → storage and format, plot designation → role), row values,
  formulas (kept as column formulas when they parse in the new language; otherwise the values
  are kept and the formula text goes into the report), comments. Matrices, notes, folders.
- Figures, best effort, from the `<graph>` records:

| Record | Used as |
|---|---|
| `PlotTitle` | Layer title (first field) |
| `AxesTitles` | Titles in the order bottom, left, top, right |
| `EnabledAxes` | Visibility in the order left, right, bottom, top |
| `scale <axis> <min> <max> <step> …` | Range of axis 0 = left, 1 = right, 2 = bottom, 3 = top; step 0 = automatic |
| `curve <Table_xcol> <Table_ycol> <style> …` | One series bound to those columns; style 0 = line, 1 = scatter, 2 = line + symbol, 3 = columns, 4 = area, 6 = drop lines, 7 = spline, 10 = bars, 15 = vertical steps, 8 = horizontal steps; anything else → line and a report entry |

  These field meanings are read off the fixtures and the lineage of the format; **check each
  against the four fixtures** and record any that does not hold. Legacy rich text in titles:
  `<b>` → `**`, `<i>` → `*`, `<sup>` → `^{}`, `<sub>` → `_{}`, other tags removed.
- Everything not imported is listed in a `LegacyImportReport` shown in a sheet after import
  ("Imported 1 table, 1 figure. Not imported: legend position, curve colours, …").
- File ▸ Import SciDAVis Project…; the app also accepts `.sciprj` files dropped on its icon
  (imported document type, viewer role → opens as an untitled project).

**Accept:** tests on the fixtures — `simple-2dplot`: one table 7 × 2 with the S01 values and
roles X, Y; one figure, one scatter series on those columns, title "Simple 2D plot *(from (x,y)
values)*", axis titles "X values" / "Y values", left range −4…6, bottom range 0…10.
`2axes-2dplot`: table with 4 columns (roles X, Y, X, Y), a figure with two series, a matrix.
`exemple-session`: a 30-row table whose `y` column has a formula. `testProject`: version line
1.0.4, table 30 × 2, a figure with one line series. A truncated file gives a readable error,
not a crash.

### M7 · Polish

- **Words:** a test collects every user-visible string literal passed to `String(localized:)`
  and fails on a trailing "!" or the word "Please". Read all strings once against UI design §15.
- **Keyboard:** every command reachable; focus moves between regions; grid and canvas keys work.
- **Accessibility:** labels everywhere; VoiceOver reads the active cell and a figure summary.
- **Appearance:** go through every snapshot in light and dark once more with the §20 checklist.
- **Performance:** run `swift run -c release DavisTool bench` and `Davis --bench-grid`; put the
  table of budgets vs measured times in `STATUS.md`. Fix anything over budget or say why not.
- **Empty and error states:** trigger each one in UI design §15 and
  `04-instruction-and-samples.md` §5 and check the wording.

**Accept:** the string test passes · the measured-times table is in `STATUS.md` · a written
list of what was checked and what was fixed.

### M8 · Release

- App icon: `DavisTool make-icon --out Support/AppIcon.iconset` draws it with Core Graphics — a
  white rounded square (the macOS icon shape, no gloss), an ink L-shaped axis, one blue
  (`#0072B2`) curve with three points — at all required sizes; `iconutil -c icns` makes
  `Support/AppIcon.icns`.
- `Support/Info.plist.template`: name, version, copyright, document type `.davis` (editor,
  package), imported type `.sciprj` (viewer), `CFBundleIconFile`, minimum system 15.0.
- `Scripts/release.sh`: build, bundle, sign (ad hoc, or `$DAVIS_SIGN_ID` with the hardened
  runtime), notarize and staple when `$DAVIS_NOTARY_PROFILE` is set
  (`xcrun notarytool submit --keychain-profile … --wait`, `xcrun stapler staple`), and make
  `build/Davis-<version>.dmg` with `hdiutil create`.
- `README.md` at the repository root: what Davis is, a screenshot (from the snapshot tool), how
  to build, test and run, the layout of the repository, licence placeholder.

**Accept:** `Scripts/release.sh` produces a DMG; mounting it and running
`…/Davis.app/Contents/MacOS/Davis --selftest` prints `ok`; `codesign --verify --deep --strict`
passes · without credentials the script says clearly that the build is ad-hoc signed and not
notarized (it must not pretend otherwise).

## 3. Manual script (the owner will run this too)

1. Install from the DMG and launch: the Welcome window appears.
2. Samples ▸ Fit with Error Bars: an untitled copy opens with the note and the fitted figure.
3. Learn ▸ Your first plot: complete it by hand. Learn ▸ Fit a curve: use Do It for Me on every
   step and watch each one.
4. ⌘? opens the handbook; search "smooth"; follow a link to a sample from a page.
5. Click an ⓘ in the Analysis tab: the matching page opens.
6. ⌘K, type "gauss": commands, a help page and a sample are offered.
7. New ▸ Script: `import davis; t = davis.table("Table1"); print(sum(t["x"]))`, Run. Undo
   removes whatever the script changed.
8. File ▸ Import SciDAVis Project… with `reference/samples/simple-2dplot.sciprj`: table and
   figure appear, with a report of what was not imported.

## 4. Definition of done for Part 4 (and for version 1)

1. `swift build` without warnings; `Scripts/test.sh` passes, including the generated-files,
   tutorial-run, sample and link tests.
2. `Scripts/release.sh` produces a working DMG.
3. All snapshots of all parts regenerated and reviewed; the review is in `STATUS.md`.
4. The manual scripts of Parts 2, 3 and 4 pass (state what you verified and what needs the owner).
5. `STATUS.md` lists every deviation and every open question honestly.

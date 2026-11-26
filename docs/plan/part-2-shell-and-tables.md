# Part 2 · The app shell and the table, matrix and note editors

Turns the engine into an application: the document window with sidebar, tabs, split, inspector,
panel and status bar; one command system behind menus, toolbar, context menus and the command
palette; the spreadsheet grid; table, matrix and note editing; data import and export; settings.
At the end a user can keep real data in the app. Figures arrive in Part 3.

**Read first:** `AGENTS.md`, `docs/01-product-design.md`, `docs/02-ui-design.md` (all of it — it
is the specification for this part), `docs/03-architecture.md` §1–5, §10, §12, and
`docs/04-instruction-and-samples.md` §5. Look at `docs/mockups/01-main-window.png`.
Working code shapes for the document, the resource locator, command-line flags and off-screen
snapshots are in `reference/spike/`.

**Do not build:** the plot engine or figure editor, the Analysis tab, Welcome, tutorials,
handbook, Python. Commands and tabs that belong to those are **not shown** until their part
(no "coming soon" placeholders anywhere in the UI).

## 1. Ground rules for this part

- UI code lives in `Sources/DavisUI/`, one folder per area: `DesignSystem/`, `Shell/`,
  `Commands/`, `Grid/`, `Table/`, `Matrix/`, `Note/`, `Import/`, `Results/`, `Settings/`,
  `Snapshots/`.
- State that views observe is in `@Observable` classes created per window: `ProjectModel` (wraps
  the `ProjectSession`, republishes `revision`) and `WorkspaceModel` (tabs, split, focus,
  selection, panel and sidebar state; saved as `WorkspaceState`).
- Logic that can be tested without a window is written as plain types and tested in
  `DavisUITests`: grid metrics and selection, clipboard, number formatting, fuzzy matching,
  selection statistics, the command table, result formatting, import preview model.
- Every user-visible string follows UI design §15.
- After each milestone run `Scripts/snap.sh`, **look at the PNGs**, and check them against UI
  design §20. Record what you saw in `STATUS.md`.

## 2. Milestones

### M0 · Document, window, snapshot tool

- `DavisDocument: ReferenceFileDocument` (shape: `reference/spike/SpikeDocument.swift`).
  A new document holds one table named "Table1". Reading: collect every regular file of the
  package (`configuration.file`, recursively, relative paths) and call `ProjectCodec.decode`.
  `Snapshot` is `[String: Data]` from `ProjectCodec.encode`; `fileWrapper(snapshot:…)` turns it
  into a directory wrapper (with the `data/` subdirectory).
- `DocumentGroup` scene; app delegate sets `NSWindow.allowsAutomaticWindowTabbing = false`.
  For this part the app opens an untitled project at launch.
- Undo bridge: after each `session.perform`, register one undo with the window's `UndoManager`
  and set its action name (architecture §5).
- `main.swift` flags: `--selftest`; `--selftest-save <dir>` (build a document in memory, write it
  with the same snapshot and file-wrapper code the system uses, read it back, compare, print
  `ok`); `--snapshot <dir> [--scene <name>]`.
- Snapshot tool: `SnapshotScenes` is a list of named scenes, each a function returning a root
  view with an explicit `.frame`. The runner follows architecture §12 "Snapshots" exactly
  (off-screen window, appearance set on `NSApp` and the window, capture `contentView.superview`),
  writing `<scene>.png` and `<scene>-dark.png`. `Scripts/snap.sh` builds the bundle and runs it.
- Event log for automated checks: when the user default `DebugEventLog` is true, append one line
  per event (`opened <name> tables=<n>`, `saved <name>`) to `~/Library/Logs/Davis/events.log`.

**Accept:** `--selftest-save` prints `ok` · `Scripts/snap.sh` writes a non-empty PNG pair of an
empty scene · with `defaults write com.example.davis DebugEventLog -bool YES`, running
`open -g -a build/Davis.app <dir>/roundtrip.davis`, waiting 4 s and reading the log shows
`opened roundtrip tables=1`; then `pkill -x Davis`. (If the system open path fails, this is the
first unverified item from architecture §1 — record the exact error under "Blocked".)

### M1 · Design system and shell

- `DS.swift`: every token of UI design §2 (`Space`, `Size`, `Radius`, `Font`, colours). Custom
  colours are light/dark pairs built with `NSColor(name:dynamicProvider:)`.
- `ProjectWindow`: `NavigationSplitView` (sidebar | detail) with `.inspector`; the detail is the
  editor area above the collapsible panel, above the status bar. Sizes and limits from §2.1.
- `SidebarView`: filter field; tree of folders and items from `ProjectState`; selection opens or
  activates a tab; Return renames in place; context menu of UI design §5; drag to reorder and to
  move into folders; `＋` footer menu.
- `EditorArea`: one or two panes; each pane a `TabStrip` (UI design §6) over the editor supplied
  by `EditorRegistry` for the item's kind.
- `InspectorHost`: the tab control (only tabs the focused editor provides) and the tab content.
- Inspector building blocks used everywhere: `InspectorSection(title:helpTopic:)`,
  `InspectorRow(label:) { control }` with the 88 pt label column, small controls, checkboxes.
- `PanelView` with the Results tab (content in M6) and `StatusBar` with its three slots.
- `WorkspaceModel` / `WorkspaceState` (Codable) and saving it with the project.
- Empty states of UI design §15.

**Accept:** snapshots `shell-empty`, `shell-two-panes`, `shell-min-size` (960 × 600), light and
dark, pass the §20 checklist · tests: `WorkspaceState` round trip; opening, closing, moving
tabs and the split in `WorkspaceModel`; sidebar filter.

### M2 · Commands, menus, toolbar, palette

- `AppCommand`, `CommandRegistry`, `CommandContext`, `CommandAvailability` (architecture §12).
- Register every command of UI design §16 that this part implements: all of **File** (except
  Open Sample, Import SciDAVis Project, Figure exports, Print), **Edit** (except Copy Figure),
  **View**, **Table**, **Matrix**, **Window**, and Help ▸ Keyboard Shortcuts (a window listing
  the registry). Use the titles and shortcuts of §16 exactly.
- Menus are generated from the registry (`Commands` built by menu path), reading the focused
  window's `CommandContext` through a focused scene value. A disabled item's reason is its
  tooltip.
- Toolbar per UI design §4 (New, Import, Export, Quick Actions, Inspector; Plot, Analyze and the
  tool control are added in Part 3).
- **Close Tab (⌘W).** The system gives ⌘W to "Close Window". Replace that item so ⌘W closes the
  active tab and ⇧⌘W closes the project. If SwiftUI does not let you replace it, keep the system
  item, give Close Tab ⌃W, and record this under "Deviations".
- Command palette per §14: overlay, grouped results (Commands, Items), keyboard handling.
  `FuzzyMatcher`: case-insensitive subsequence match; score favours word starts and consecutive
  characters; ties by shorter title.

**Accept:** tests — command ids unique; shortcuts unique; every command has a title and, if it
has a symbol, a tooltip; every title and shortcut listed for this part in §16 exists;
`FuzzyMatcher` ranks "add col" → "Add Column" first and "ic" → "Insert Column Left" above
"Mirror Vertically" · snapshot `palette` · menus visible in the running app match §16.

### M3 · The grid

Implement architecture §10.

- `GridMetrics`, `GridSelection`, `GridClipboard`, `CellFormatter` as plain, tested types.
- `GridContainerView` with corner, header, gutter and body; scroll synchronisation by observing
  the clip view's bounds; only visible cells are drawn; header draws name, meta line, role bar,
  `ƒ` mark, the trailing `＋` cell; column resizing by dragging header edges.
- Mouse and keyboard per UI design §7 and §16 (grid keys). In-place editing with one borderless
  text field.
- `CellFormatter` rules: automatic(n) = up to n significant digits, trailing zeros removed,
  exponent form when the exponent is below −4 or at least n; decimal and scientific as named;
  minus sign shown as U+2212; NaN shown as empty. Copy and edit use the ASCII minus.

| Value | Format | Text |
|---|---|---|
| 0 | automatic(6) | `0` |
| 0.1 + 0.2 | automatic(6) | `0.3` |
| 1234567 | automatic(6) | `1.23457e+06` |
| 0.000012345 | automatic(6) | `1.2345e−05` |
| −3.2 | automatic(6) | `−3.2` |
| 2 | decimal(3) | `2.000` |
| 1500 | scientific(2) | `1.50e+03` |
| NaN | any | (empty) |

**Accept:** tests for the four logic types (including: selection extension with Shift across
columns; ⌘-click on headers; `visibleRows` for a scrolled rectangle; TSV with a quoted cell
containing a tab; the formatter table above) · `Davis --bench-grid` (add this flag) draws the
visible part of a 1,000,000 × 20 table in under 8 ms per frame in a release build; report the
number · snapshot `grid-basic`.

### M4 · Table editor and its inspector

- `TableGridAdapter` implements `GridDataSource` and `GridDelegate` over the session; every edit
  is a `perform` with a readable action name ("Edit Cell", "Paste", "Set Role", "Add Column"…).
- Rejected input (non-number into a numeric column): keep the editor open, shake once, show the
  reason in the status bar. Paste grows the table and adds columns.
- Header and cell context menus of UI design §7.
- Selection drives: the inspector, the right slot of the status bar (`SelectionStatistics`: n,
  mean, SD, min, max, sum of numeric, unmasked, non-empty cells; debounced 150 ms; click to
  copy), and command availability.
- Inspector **Format** tab for tables: Column, Formula and Table sections (UI design §7), with
  multi-column editing.
- `FormulaEditor`: monospaced, grows from 3 to 8 lines, validity line underneath showing the
  `FormulaError` message, the error range underlined. A valid formula is applied as you type
  (coalesced); it creates or updates the column's `columnFormula` derivation. "Remove Formula"
  keeps the current values as plain data.
- `FunctionBrowser` popover generated from `FunctionLibrary` (search, categories, signature,
  summary, example; double-click inserts). Column chips insert `col("name")`.
- Sheets: Sort, Table Dimensions, Go to Cell. Fill ▸ Row Numbers / Random Values. Normalize.
  Mask / Unmask. Statistics ▸ Column Statistics / Row Statistics create the statistics derivation
  and open its table beside the source.

**Accept:** tests — adapter edits change the state and undo restores it; `SelectionStatistics`
on S03 `y` gives n 9, mean 5.18889, SD 2.07933, min 2, max 8.3, sum 46.7; pasting a 3 × 4 block
at the last row grows the table · snapshots `table-s03` (the S03 table with roles, column `y`
selected, inspector on Format) light and dark, `table-formula` (a formula column with the
function browser open), `table-formula-error` · compare `table-s03` with
`docs/mockups/01-main-window.png` (left pane and inspector) and list the differences.

### M5 · Import and export

- `ImportSheet` per UI design §13: options on the left bound to `TextImportOptions`, live preview
  on the right in a grid (first 100 rows), type and role menus in the preview headers, summary
  footer, unreadable cells tinted red, "Remember these options" (user defaults).
- The four "Import as" modes. Several files at once (each becomes a table).
- Drag files from Finder onto the sidebar or the editor area; File ▸ Import Data… (⇧⌘I).
- Export ▸ Table as CSV… and Table as LaTeX… through the system save panel.

**Accept:** tests of the sheet's model (changing separator or header option updates the preview;
overriding a column type) · importing each fixture file of Part 1 M7 through the model gives the
same tables · snapshots `import-sheet`, `import-sheet-european` (semicolon + decimal comma
detected, with a note in the footer).

### M6 · Matrix editor, note editor, results panel

- Matrix editor: the grid with one-line headers (column index and x coordinate); inspector
  sections Dimensions, Coordinates, Format, Formula, Operations (UI design §10). The Data | Image
  switch is added in Part 3. Convert to Table / to Matrix.
- Note editor: `NSTextView` wrapper, body font, system find bar. (Scripts arrive in Part 4.)
- Results panel: cards per UI design §14, newest first, search, Copy / Copy as Markdown / Copy
  as LaTeX / Delete on hover. Determinant and statistics write cards.
- Result formatters as pure functions with tests (text, Markdown table, LaTeX `tabular`).

**Accept:** tests — matrix operations through the adapter; the three formatters against literal
expected strings for a card with four parameters · snapshots `matrix`, `note`, `results-panel`.

### M7 · Settings

`Settings` scene with the General and Tables panes of UI design §17 (other panes are added by
their parts). `AppSettings`: `@Observable`, stored in user defaults, read by Core defaults
(new table size, number format, decimal separator, missing-value words, undo levels).

**Accept:** tests — settings round trip; a new table uses the configured size · snapshot
`settings-tables`.

### M8 · Accessibility, review, clean-up

- Accessibility labels on every control; icon buttons use `Label`; the grid reports row and
  column counts and the active cell (name, row number, value).
- Go through all snapshots once more against §20. Fix what fails. Write a short review in
  `STATUS.md`: one line per snapshot, pass or the remaining issue.
- Remove dead code and unused tokens.

**Accept:** every snapshot listed in this part exists in light and dark and passes §20 · the
manual script in §3 below works in the bundled app.

## 3. Manual script (the owner will run this too)

1. `Scripts/bundle.sh && open build/Davis.app` — an untitled project with Table1 opens.
2. Type numbers into two columns; Tab and Return move as specified; undo and redo work and the
   Edit menu names the action.
3. Paste a block copied from a spreadsheet; the table grows.
4. Set the third column's role to Y error from the header menu; its header shows `yErr`.
5. Add a column with the formula `col("1")*2`; change a value in column 1; the formula column
   follows. Type `sine(1)`: the message suggests `sin`.
6. Export Table1 as CSV, then import that file: the preview is right; Import creates a table
   with the same numbers.
7. ⌘K, type "sort", Return: the Sort sheet opens.
8. Open in Split, drag the divider, close the split.
9. ⌘S, quit, reopen the file: tabs, split, selection and data are as left.
10. Switch the system to dark appearance: everything stays readable.

## 4. Definition of done for Part 2

1. `swift build` without warnings; `Scripts/test.sh` passes.
2. Every milestone's snapshots exist and the review is written in `STATUS.md`.
3. The manual script passes (state which steps you could verify yourself and which need the
   owner).
4. No command, tab or menu of a later part is visible.

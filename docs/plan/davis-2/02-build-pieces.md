# Davis 2.0 · Build pieces

Implement the **Must** scope in the [gap analysis](00-gap-analysis.md) and the shared
[workspace direction](01-ux-direction.md). These are implementation briefs, not completed
features. Estimates are focused engineer-days (S ≈ 1–2, M ≈ 3–5, L ≈ 6–10), not calendar
promises. Further **Should** and **Later** work is a separate batch.

## Shared contracts and ownership

- Proposed interface names below are for coordination, not changes to existing public
  interfaces. Keep dependencies Numerics ← Formula ← Core ← IO ← Plot ← UI ← App (including
  the allowed direct dependencies in [architecture](../../03-architecture.md) §2). Numerics
  takes plain values, not project IDs; Core resolves rows and stores typed results, not user-facing
  SwiftUI views; neither IO nor Plot depends on UI.
- **A** owns `ProjectWindow`, `Menus`, `WorkspaceModel`, the common inspector and command
  registration point. **B** owns new analysis spec/result types and shared runner plumbing;
  **C/D** add methods and forms in new files. **E** owns import and clean-up surfaces.
  **F** owns reusable diagnostic figure composition; **G** owns the Notebook and its editor
  route. **H** owns new teaching content; **I** owns final integration, shared snapshot index,
  and status updates. Avoid parallel edits to `CommandDefinitions.swift`, `DerivationSpec.swift`,
  `DerivationEngine.swift`, `AnalysisTab.swift`, `ProjectState.swift`, `ProjectCodec.swift`, and
  `SnapshotScenes.swift`. New pieces can add fixture builders in separate files; the integrator
  registers the final scenes once. Use feature-local tests, not a new test target/package.
- Agree on the A/B seams before forking dependent work. B owns the Core case for new statistics
  and its central dispatch; C supplies one statistics runner implementation, not another dispatch
  path. D uses existing fit specs. Add one shared A registration hook per feature group rather
  than touching the toolbar or analysis host for each form. A/B can use fixture results while
  the other pieces build their implementations; no dummy tools on a shipped branch.
- Project saves must reopen 1.x packages unchanged in 2.0. Keep optional fields backward
  readable on 2.0; when writing specs the old app cannot decode, use the existing version
  gate so 1.x gives a clear newer-version error rather than corrupting a project or silently
  dropping features. B owns the decoding/version policy and IO fixtures; G owns the optional
  Notebook field and editor path after B lands. Save, undo and replay through `ProjectSession`.
- For every piece run `swift build` and `Scripts/test.sh --filter <suite>` for each listed
  suite. UI pieces add a deterministic scene; once registered run `Scripts/snap.sh` and inspect
  the light/dark PNGs against [UI design](../../02-ui-design.md) §20. Include a 960 × 600 state
  wherever sizing or overflow changes. New statistical references go into feature-local tests
  with derivations or independently computed values documented; don't touch existing goldens
  or widen tolerances.

## A · Function bar and workspace shell (M)

- **Goal/scope:** Implement Data/Explore/Analyze/Plot/Report with native-menu parity, stable
  selection context, figure-local direct tools and one Analysis inspector for tables and figures.
  Route legacy quick fit, summaries and signal operations through common navigation; keep their
  IDs and existing behaviors. Move no calculation into the toolbar.
- **Owner/paths:** `DavisUI/Shell/{ProjectWindow,InspectorHost}.swift`,
  `DavisUI/Models/WorkspaceModel.swift`, `DavisUI/Commands/{Menus,CommandDefinitions}.swift`,
  `DavisUI/Analysis/AnalysisTab.swift`, `DavisUI/Figure/FigureEditor.swift`; add
  `DavisUI/Shell/FunctionBar.swift` and small feature registration points.
- **Adds:** `FunctionBarTask` mapping task labels to existing/new command IDs and
  `AnalysisPresentation` routing for a pinned draft and a result. Use the registry's availability
  data. Separate draft inputs, preview and committed output; forms plug into the host without
  knowing shell layout.
- **Depends on:** none; agree typed presentation data with B. **Accept:** `DavisUITests` check
  identical dispatch/availability from all entry points, no retarget on tab switch, keyboard
  navigation and dirty draft handling. Snapshot empty, table, figure and narrow overflow;
  visually verify local figure tools remain reachable.

## B · Live-analysis and result contracts (M)

- **Goal/scope:** Add typed method settings, inputs by UUID/row scope, used/excluded counts,
  warnings, structured numeric output and provenance for new analyses; integrate with existing
  derivations, undo and persistence. Distinguish invalid preview, failed update and frozen data.
- **Owner/paths:** `DavisCore/Derivations/{DerivationSpec,DerivationEngine,RunInputs,Runners}.swift`,
  `DavisCore/Edits/ProjectState+Derivation.swift`, `DavisCore/Model/ResultCard.swift`,
  `DavisIO/ProjectCodec.swift`; add new Core contract files. Audit exhaustive spec consumers in
  UI, Samples and Tutorials; coordinate shell consumers with A.
- **Adds:** `StudySpec` (question, method, column mapping, row scope, settings),
  `StudyResult`/provenance (typed quantities and diagnostic payloads), one new derivation
  case and a typed Core runner seam; optional structured fields on existing results for D and G.
  Track source revisions and distinguish previous values from current status.
- **Depends on:** none; agree forms/data vocabulary with A and the ID/codec seams with G.
  **Accept:** `DavisCoreTests`, `DavisIOTests`: changes to used data or masks update the same
  result identity; live off/freeze, failed input deletion and recovery, undo/redo, 1.x read and new
  format round-trip/version rejection. No preview publishes or dirties the project.

## C · Descriptive and inferential statistics (L)

- **Goal/scope:** Grouped summaries; one-sample, Welch independent and paired t-tests; one-way
  ANOVA and chi-square independence. Add question-led forms with exclusions, tests' assumptions
  and interpretation. Preserve existing summary, frequency and correlation commands.
- **Owner/paths:** new `DavisNumerics/{Distributions,Inference}.swift` (split by method as
  needed), Core study runners and `DavisUI/Analysis/StudyForms*.swift`. A/B own common dispatch.
- **Adds:** Pure calculation functions with the needed t/F/chi-square tail and quantile
  routines; Core runner implementing B's seam; forms implementing A's presentation. One-way
  ANOVA reports an omnibus effect, not which groups differ. Chi-square reports expected counts
  and Cramér’s V. Label the effect-size definition, units, method and tested contrast.
- **Depends on:** A/B to integrate; math and fixtures can start immediately. **Accept:**
  `DavisNumericsTests`, `DavisCoreTests`, `DavisUITests`: known values/CI/tails, sample sizes,
  row-aligned pairs, masks, missing categories, sparse cells, insufficient data and zero variance.
  Snapshot paired setup, sparse warning and a valid result; do not emit misleading NaN/p-values.

## D · Fit diagnostics and signal workflow (M)

- **Goal/scope:** Reuse existing fits, peak placement, FFT and filters; surface weight choices,
  convergence and residuals in the common inspector. Add simple-linear coefficient inference
  (CI and fit statistics) and expose uncertainty for polynomial/nonlinear fits without promising
  intervals where they aren't supported. No multiple regression or new peak pipeline in Must.
- **Owner/paths:** `DavisCore/Derivations/FitRunner.swift`,
  `DavisNumerics/Fitting.swift` or separate diagnostics files,
  `DavisUI/Commands/{CommandsAnalysis,CommandsSignal}.swift`,
  `DavisUI/Analysis/FitParameterTable.swift` and new fit/signal form extensions.
- **Adds:** fit diagnostics payload (including observed/fitted/residual series and weights
  used) via B; map fit/signal requests through A. If both C/D need tail routines, C owns one
  shared distribution implementation; D can build adapters and use deterministic fixtures first.
- **Depends on:** A/B and C's distribution seam for slope intervals; not C's forms or tests.
  **Accept:** `DavisNumericsTests`, `DavisCoreTests`, `DavisUITests`: reference fit/interval,
  weighted vs unweighted results, singular/no-dof data, no accidental X-error weighting,
  and fit/FFT/smooth edits retaining linkage. Snapshot fit settings, results and failed fit.

## E · Data preparation (M)

- **Goal/scope:** Make CSV/TSV and spreadsheet paste predictable. Show detected types,
  units/roles to confirm, missing values, and an undoable preview of rule-based masks on a
  selection. Never rewrite or delete raw cells for a clean-up preview.
- **Owner/paths:** `DavisUI/Import/`, `DavisUI/Table/{TableClipboard,TableActions}.swift`,
  new UI preparation view and Core cleaning rule, `DavisIO/TextImporter.swift` only if needed.
- **Adds:** `PreparationRule` and preview summary for missing/range masks, with one atomic
  apply via existing table edits; Data registration extension for A.
- **Depends on:** A only at integration; import and rules can start immediately. **Accept:**
  `DavisIOTests`, `DavisCoreTests`, `DavisUITests` for import and paste parity, type override,
  exclusions and undo preserving previous mask flags. Snapshot preview and resulting table.

## F · Statistical and diagnostic plots (M)

- **Goal/scope:** Compose grouped box, normal Q–Q and residual plots, retaining scatter,
  histogram, uncertainty and existing figure exports; show mappings before committing.
  Prefer existing series types and derived source columns where they represent the plot exactly.
- **Owner/paths:** new `DavisCore` diagnostic figure builder, existing box scene plumbing in
  `DavisPlot/SceneBuilder+StatsVectorsPie.swift` if needed, `DavisUI/Figure/` plot gallery
  integration (not A's `FigureEditor.swift`), feature-local tests.
- **Adds:** `DiagnosticFigureRequest` plus figure construction from explicit source/result
  IDs. Use typed values from B/C/D, not formatted UI strings; keep existing export renderers.
- **Depends on:** A/B contracts and C/D to exercise real data; compute/compose against
  fixtures in parallel. **Accept:** `DavisCoreTests`, `DavisPlotTests`, `DavisUITests` for
  groups/labels, expected Q–Q coordinates, residual zero line, mask alignment, source updates,
  nonempty vector export and plot mapping snapshots.

## G · Results notebook and portable export (L)

- **Goal/scope:** One notebook per project with editable prose, ordered result/figure
  blocks, linked status, navigation back to sources, freeze and Markdown export plus figure
  assets. Keep existing result history and clipboard formats.
- **Owner/paths:** new `DavisCore/Model/Notebook.swift` and notebook edits,
  `DavisCore/Model/ProjectState.swift` (after B's format contract), `DavisUI/Notebook/`,
  `DavisUI/Shell/{EditorArea,PanelView,SidebarGroups}.swift`, new `DavisIO` Markdown packet
  writer. Coordinate route and workspace persistence with A.
- **Adds:** `NotebookBlock` (prose or reference/snapshot), `NotebookExportPacket` with resolved
  Markdown and named assets. UI asks Plot to render figures and passes bytes down to IO; IO
  never imports Plot/UI. Export reconciles source status before writing one coherent revision.
- **Depends on:** A/B, not C–F (use existing fit and figure fixtures). **Accept:**
  `DavisCoreTests`, `DavisIOTests`, `DavisUITests` for stable IDs, save/reopen,
  undo/reorder, stale and missing results, freezing and safe asset paths. Snapshot linked and
  frozen states, then open exported Markdown and its referenced figures locally.

## H · Learning content and sample lab (S)

- **Goal/scope:** Guide students from imported measurements to a supported conclusion and
  Notebook export; teach choice of test/fit and interpretation of uncertainty in place.
- **Owner/paths:** `DavisUI/Resources/{Tutorials,Samples}`, `DavisUI/Handbook/`,
  `docs/manual/` if handbook content there is touched, feature-local tutorial tests. Avoid
  editing shared activation code until final command IDs are agreed.
- **Adds:** offline example data and explanation topics keyed to A/C/D tasks; use existing
  tutorial format, extend it only if a named walkthrough step needs a new check.
- **Depends on:** A/C/D/G command/result contracts for tutorial binding, not implementations
  for drafting content. **Accept:** `DavisUITests` for topic links, sample and step resolution;
  run `Scripts/manual.sh` if editing the manual and verify light/dark teaching snapshots.

## I · Integrate and validate the student workflow (M)

- **Goal/scope:** Wire final registrations and snapshots, verify legacy commands and
  migration, and run two walkthroughs: compare groups with a distribution plot, and fit a trend
  with error bars and residuals. Both start with CSV/paste and end in the same project's Notebook.
- **Owner/paths:** shared `DavisUI/Snapshots/SnapshotScenes.swift`, new cross-feature tests in
  `Tests/DavisUITests/`, minimal registration glue with A, `docs/plan/STATUS.md`.
- **Adds:** deterministic workflow regression fixtures; no new runtime interface.
- **Depends on:** A–H. **Accept:** full `Scripts/test.sh`, `Scripts/snap.sh` with §20 visual review,
  and a native keyboard/VoiceOver smoke check. Save/reopen and export both journeys; change a
  source cell, confirm the result updates without an extra notebook entry, undo, freeze and
  re-export; confirm old projects and existing PDF/PNG/SVG/CSV exports still work. Pilot the flow
  as described in the UX plan; log friction and any unrun checks before marking the piece done.

## Suggested sequencing

1. Start A and B together; merge A, then B (resolve their analysis host seam once).
   While they settle, C math, D fixture-driven diagnostics, E import/rules, F scene work, G model
   prototypes and H prose can proceed in parallel without modifying shared entry points.
2. After A/B, merge E and G independently. Land C before D if the tail routines are in C;
   then finish F against C/D outputs. Suggested total order: **A → B → E → G → C → D → F → H → I**.
3. H binds the finished actions and I owns the final build, regression and visual checks.
   Only after that gate schedule Should work (advanced inference, multiple regression, violin,
   simple peak pipeline). The first release is the coherent journey, not OriginPro parity.

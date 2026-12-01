# Davis 2.0 · OriginPro gap analysis

**Goal:** An IB student or first-year university student can turn measurements into a defensible
conclusion and a report without coding. Use OriginPro to identify useful capabilities, not as a
model for how to navigate them. This is a source inventory at Davis commit `1471694`, not an
exhaustive parity audit or a runtime test of either product.

**Have** means Davis already supports the named student workflow, not every OriginPro option.
**Partial** means at least one key step or option is absent; **Missing** means no dedicated
student-facing tool was found. **Must** is the first coherent 2.0 release; **Should** is an optional
follow-on once that release works end to end; **Later** is not a release commitment. Source paths
are relative to `Sources/`.

| Capability | OriginPro reference | Davis today (source evidence) | Status | Priority and decision |
|---|---|---|---|---|
| Import data | CSV/text, Excel and instrument formats; import options and preview | `DavisIO/TextImporter.swift`, `DavisUI/Import/ImportSheet.swift`: delimited text with preview; `DavisUI/Commands/CommandsFile.swift`: image-to-matrix and legacy SciDAVis import. No direct Excel import found. | Partial | **Must** smooth CSV/TSV and spreadsheet paste, with visible type/missing-value preview. **Later** direct Excel and instrument connectors. |
| Clean and organize data | Filter, mask, find, remove/combine duplicates | `DavisUI/Commands/CommandsTable.swift`, `DavisUI/Table/TableClipboard.swift`: masks, sort, clear, paste; no comparable rule-based cleaning flow. | Partial | **Must** preview missing-value and range-based masks and count affected rows; no silent deletion or imputation. **Later** deduplication and saved queries. |
| Worksheet / column operations | Set column values, sort, normalize, group, stack/unstack, join and pivot | `DavisUI/Commands/CommandsTable.swift`, `DavisUI/Table/FormulaEditor.swift`: types/roles, sort, fills, normalization and formulas. | Partial | **Must** surface existing actions with a clear selection; **Later** general joins, reshaping and pivot tables. |
| Matrices | Matrix editing, transforms and image/contour workflows | `DavisUI/Commands/CommandsMatrix.swift`, `DavisUI/Commands/CommandsMatrixRows.swift`, `DavisCore/Model/Matrix.swift`: formulas, coordinates, transforms and row/column editing; matrix/worksheet conversion and image import. | Have | **Should** surface existing tools in context; no new matrix engine. |
| Descriptive statistics | Summary statistics, frequency, correlation, grouped summaries | `DavisUI/Commands/CommandsStatistics.swift`: live column/row summaries, quartiles, frequency count and Pearson/Spearman; `DavisCore/Derivations/Runners+DistributionStatistics.swift`: quartiles and correlation. | Partial | **Must** unify discovery, show included/excluded counts and add by-group summaries. |
| t-tests | One-sample, independent and paired t-tests | `DavisCore/Derivations/DerivationSpec.swift` and `DavisUI/Commands/CommandsStatistics.swift` have no test specs or commands. | Missing | **Must** one-sample, Welch independent, and paired tests with confidence intervals and effect sizes. |
| ANOVA | One-/two-way, interactions, post-hoc comparisons; advanced repeated measures | No ANOVA in `DavisCore/Derivations/DerivationSpec.swift` or `DavisUI/Commands/CommandsStatistics.swift`. | Missing | **Must** one-way independent groups with an omnibus result and effect size; **Should** Tukey follow-ups and balanced two-way with interaction. **Later** repeated measures and unbalanced designs. |
| Categorical tests | Contingency tables and chi-square tests | Frequency count in `DavisCore/Derivations/Runners+FrequencyCount.swift` is not a test of association. | Missing | **Must** chi-square test of independence with observed/expected counts, Cramér’s V and sparse-cell warnings. **Later** exact and goodness-of-fit tests. |
| Nonparametric tests | Mann–Whitney, Wilcoxon signed-rank, Kruskal–Wallis and others | `DavisUI/Commands/CommandsStatistics.swift` has Spearman correlation but no rank-based group comparison. | Missing | **Should** Mann–Whitney and Wilcoxon paired; **Later** Kruskal–Wallis and broader coverage. |
| Regression | Linear, polynomial, multiple linear and nonlinear models with diagnostics | `DavisCore/Derivations/FitRunner.swift`, `DavisCore/Derivations/DerivationSpec.swift`: single-predictor linear/polynomial and nonlinear fits, covariance, fit metrics and optional residuals. No dedicated multiple regression. | Partial | **Must** report coefficient uncertainty and residual diagnostics for existing fits, including slope CI and fit statistics for simple linear regression. **Should** multiple linear regression with coefficient intervals and collinearity/rank checks. |
| Curve fitting tools | Built-in/custom functions, weights, bounds and shared/global fits | `DavisUI/Commands/CommandsAnalysis.swift`, `DavisUI/Analysis/AnalysisTab.swift`, `DavisCore/Derivations/DerivationSpec.swift`: quick fits, model forms, live preview, weighting, fixed parameters, multi-peak fits and custom expressions. | Partial | **Must** retain the current fits and unify setup/results; **Later** global/shared parameters, general constraints, and X/Y orthogonal regression. X error bars are not fit weights. |
| Signal processing / calculus | FFT/IFFT, smoothing, filtering, interpolation, integration, differentiation and peak analysis | `DavisCore/Derivations/DerivationSpec.swift`, `DavisUI/Commands/CommandsSignal.swift`, `DavisUI/Analysis/PeakPicker.swift`: 1D transforms, filtering, smooth/interpolate/calculus, correlation/convolution, and manual peak centers for fitting. No full baseline/peak pipeline found. | Partial | **Must** retain existing tools in one workflow; **Should** add a simple baseline → peaks preview with explicit thresholds and a peak table. **Later** 2D transforms and advanced filters. |
| Basic/statistical graphs | XY, bars, histogram, box, grouped/violin and Q–Q plots; error bars | `DavisCore/Model/Figure.swift`, `DavisPlot/SceneBuilder+StatsVectorsPie.swift`: histogram/box and common 2D types; linked X/Y errors in `SeriesSource`. No violin or native Q–Q plot. | Partial | **Must** retain uncertainty and basic plots, add grouped box and normal Q–Q and residual diagnostic views; **Should** violin. |
| Contour and 3D | Contour/heatmap, surfaces and XYZ plots | `DavisCore/Model/Figure.swift`, `DavisCore/Model/Plot3D.swift`, `DavisPlot/SceneBuilder+Plot3D.swift`: matrix maps/contours, matrix or function surfaces, XYZ scatter/line/bars. | Have | **Should** keep accessible; more 3D types are **Later**. |
| Templates and batch | Reusable analysis/graph templates and batch reapplication to files with summary reports | Figure themes/presets (`DavisCore/FigureTheme.swift`), live within-project recipes (`DavisCore/Derivations/DerivationEngine.swift`), CLI import/render (`DavisTool/main.swift`) and export-all-figures. No equivalent GUI batch analysis. | Partial | **Later** reusable cross-project recipes and batch reapplication. A student can rerun within one project in 2.0. |
| Reporting and export | Linked report sheets, figure export and template-driven report publishing | `DavisUI/Shell/PanelView.swift`, `DavisUI/Results/ResultFormatter.swift`: result cards and text/Markdown/LaTeX; `DavisUI/Commands/CommandsFile.swift`, `DavisPlot/FigureExport.swift`: data/figure export (PDF, SVG, PNG); plain notes exist but no assembled notebook. | Partial | **Must** add a project notebook for explanations, linked results and figures, with portable export; retain existing exports. **Later** Word templates. |
| Learn and find | Help, tutorials and example projects | `DavisUI/Welcome/WelcomeView.swift`, `DavisUI/Tutorials/GuideBar.swift`, `DavisUI/Samples/SampleCatalog.swift`, `DavisUI/Handbook/HandbookWindow.swift`, `DavisUI/Commands/CommandPalette.swift`: samples, guided tutorials, handbook and searchable actions. | Have | **Must** adapt entry points and add teaching in context, with a measurement-to-report lab example. |

**Explicitly out of scope:** LabTalk/Origin C compatibility, Origin project compatibility, an
apps marketplace, cloud connectors/collaboration, and professional breadth (e.g. survival
analysis, multivariate suites and design-of-experiments). Existing local Python remains optional;
no part of the student flow requires it. No third-party app dependencies or in-app networking.

**OriginLab references:** [OriginPro user guide](https://docs.originlab.com/user-guide/originpro/),
[product comparison](https://www.originlab.com/productcomparison),
[worksheet operations](https://docs.originlab.com/user-guide/worksheets-columns/),
[data analysis](https://docs.originlab.com/user-guide/data-analysis/),
[graphing](https://docs.originlab.com/user-guide/graphing/),
[Q–Q plots](https://docs.originlab.com/origin-help/qq-plot/),
[batch processing](https://docs.originlab.com/origin-help/batch-processing/),
and [custom report sheets](https://docs.originlab.com/tutorials/create-custom-report/).

Next: [workspace and function bar](01-ux-direction.md) · [implementation pieces](02-build-pieces.md).

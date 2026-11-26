# Part 1 · The engine

Everything that needs no window: numerics, the formula language, the data model with undo and
live analyses, file formats, and a command-line tool. At the end, `Scripts/test.sh` proves the
mathematics against NumPy/SciPy and `swift run DavisTool demo` fits real data.

**Read first:** `AGENTS.md`, `docs/01-product-design.md`, `docs/03-architecture.md` §1–9.
**Do not build:** any real UI, plotting, Python, legacy import. (A one-line placeholder window
exists only to prove the app bundle script.)

## 1. Ground rules for this part

- The reference values are in `reference/numerics/numeric-goldens.json`. Each group states its
  tolerance and, where a convention matters, the definition in one sentence. Copy the file to
  `Tests/Support/numeric-goldens.json` once; never edit either copy.
- Pure Swift. `import Foundation` only (for `sin`, `erf`, `tgamma`, `lgamma`, `j0`, `jn`, `yn`…).
- Arrays of `Double` in, arrays of `Double` out. No classes in Numerics or Formula.
- Every public function gets at least one test against a reference value.

## 2. Milestones

### M0 · Scaffold

Create the package exactly as in architecture §2.

```swift
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Davis",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "DavisNumerics"),
        .target(name: "DavisFormula", dependencies: ["DavisNumerics"]),
        .target(name: "DavisCore", dependencies: ["DavisFormula", "DavisNumerics"]),
        .target(name: "DavisIO", dependencies: ["DavisCore"]),
        .target(name: "DavisPlot", dependencies: ["DavisCore", "DavisNumerics"]),
        .target(name: "DavisUI",
                dependencies: ["DavisCore", "DavisIO", "DavisPlot", "DavisFormula", "DavisNumerics"],
                resources: [.copy("Resources")]),
        .executableTarget(name: "DavisApp", dependencies: ["DavisUI"]),
        .executableTarget(name: "DavisTool", dependencies: ["DavisCore", "DavisIO", "DavisPlot"]),
        .target(name: "DavisTestSupport", dependencies: [], path: "Tests/Support",
                exclude: ["numeric-goldens.json"]),
        .testTarget(name: "DavisNumericsTests", dependencies: ["DavisNumerics", "DavisTestSupport"]),
        .testTarget(name: "DavisFormulaTests", dependencies: ["DavisFormula", "DavisTestSupport"]),
        .testTarget(name: "DavisCoreTests", dependencies: ["DavisCore", "DavisTestSupport"]),
        .testTarget(name: "DavisIOTests", dependencies: ["DavisIO", "DavisTestSupport"]),
        .testTarget(name: "DavisPlotTests", dependencies: ["DavisPlot", "DavisTestSupport"]),
        .testTarget(name: "DavisUITests", dependencies: ["DavisUI", "DavisTestSupport"]),
    ],
    swiftLanguageModes: [.v5]
)
```

- `Tests/Support/Goldens.swift`: loads the JSON by a path relative to `#filePath` (not through a
  bundle) and offers `Goldens.value("fit_gauss.parameters")`, `doubles(_:)`, `ints(_:)`,
  `strings(_:)`, plus `expectClose(_ a: Double, _ b: Double, rel: Double = 0, abs: Double = 0)`
  and an array version.
- `Scripts/test.sh` as in architecture §3. `Scripts/bundle.sh` adapted from
  `reference/spike/bundle.sh` (names: executable `DavisApp` → `Contents/MacOS/Davis`, bundle id
  `com.example.davis`, resource bundle `Davis_DavisUI.bundle`, document type
  `com.example.davis.project`, extension `davis`).
- `Sources/DavisApp/main.swift` + `App.swift`: a `WindowGroup` with `Text("Davis")`. `main.swift`
  handles `--selftest` (prints `ok` and exits) before starting the app, as in the spike.
- `Sources/DavisUI/Resources/README.txt` (one line) and `Resources.bundle` locator
  (architecture §3). Placeholders (one empty enum) in `DavisPlot` and `DavisUI`.
- `git init`, first commit.

**Accept:** `swift build` clean · `Scripts/test.sh` runs one trivial test per test target ·
`Scripts/bundle.sh` ends with a verified signature · `build/Davis.app/Contents/MacOS/Davis
--selftest` prints `ok`.

### M1 · Numerics A — random numbers, statistics, linear algebra, ticks

Files in `Sources/DavisNumerics/`: `SplitMix64.swift`, `ReferenceData.swift`, `Statistics.swift`,
`Matrix2D.swift`, `LinearAlgebra.swift`, `Ticks.swift`.

- `SplitMix64`: exactly the algorithm in `reference/numerics/make_goldens.py` (state increment
  `0x9E3779B97F4A7C15`, two multiply-xorshift rounds, `uniform = (next >> 11) · 2⁻⁵³`,
  `normal = √(−2 ln(1 − u₁)) · cos(2π u₂)` using two uniforms per normal).
- `ReferenceData`: public functions returning the datasets `S01`, `S02`, `S03` (literal values)
  and `D_exp`, `D_gauss`, `D_lorentz`, `D_boltz`, `D_2peak`, `D_signal` (generated: model + σ ·
  normal, seeds and models as in the JSON group `datasets`). Part 4 builds the samples from these.
- `Statistics.summary`, `percentile`, `histogram`, `automaticBins` (Freedman–Diaconis bin width
  `2·IQR·n^(−1/3)`, at least 5 and at most 100 bins over the data range; fall back to 10 bins when
  IQR is 0).
- `Matrix2D` (rows, columns, row-major `[Double]`), `LinearAlgebra.leastSquares` by Householder
  QR (returns coefficients, unscaled covariance `(XᵀWX)⁻¹`, χ², dof), `solve`, `inverse`,
  `determinant` by LU with partial pivoting.
- `Fitting.polynomial(x:y:sigma:order:errorScaling:)` built on `leastSquares`.
- `Ticks.linear`, `Ticks.niceRange`, `Ticks.log10` exactly as defined in JSON group `ticks`.

**Accept — tests against groups:** `rng` · `datasets` (regenerated `y_first5`, `y_last`, `y_sum`
to 1e-12) · `statistics` · `histogram` · `matrix` · `ticks` (`linear_ticks`, `auto_range`,
`log10_major`; compare with 1e-9 relative) · `linear_fit` · `poly2_unweighted` ·
`poly2_weighted_yerr` · `poly5_unweighted`.

### M2 · Numerics B — transforms and curves

Files: `FFT.swift`, `Spectrum.swift`, `Smoothing.swift`, `Interpolant.swift`, `Calculus.swift`,
`Signal.swift`.

- `FFT.transform`: iterative radix-2 for powers of two; Bluestein (chirp-z through a power-of-two
  FFT) for every other length, including 1.
- `Spectrum.filter`: brick-wall mask on `|frequency|` as defined in group `fft_filter`.
- `Smoothing`: definitions in group `smoothing`. Savitzky–Golay coefficients come from a small
  least-squares solve (`LinearAlgebra`), computed once per call for the centre and for each edge
  offset.
- `Interpolant`: linear; natural cubic spline (tridiagonal solve); Akima as defined in group
  `interpolation`. `value(at:)` outside the data range returns NaN. `integral(from:to:)`
  integrates the piecewise polynomial exactly.
- `Calculus.differentiate`, `Calculus.trapezoid` (definitions in groups `differentiation`,
  `integration`).
- `Signal`: direct O(n·m) sums are fine (`convolveFull`, `convolveSame`, `correlate`);
  `deconvolve` is polynomial long division.

**Accept — groups:** `fft` (n8, n6, n7 and the `D_signal` bins; plus inverse(forward(x)) = x to
1e-10 for lengths 1, 2, 7, 64, 100) · `fft_filter` · `smoothing` · `interpolation` ·
`integration` · `differentiation` · `convolution` · `correlation`.

### M3 · Numerics C — special functions, nonlinear fitting, contours

Files: `SpecialFunctions.swift`, `Fitting.swift`, `NelderMead.swift`, `BuiltinModel.swift`,
`InitialGuess.swift`, `Contours.swift`.

- Special functions: `erfz(x) = e^(−x²/2)/√(2π)`, `erfq(x) = ½·erfc(x/√2)`, `hazard = erfz/erfq`,
  `beta(a,b) = exp(lgamma(a)+lgamma(b)−lgamma(a+b))`, `gammaln = lgamma` (log of |Γ|), Lambert
  `w0`, `wm1` (Halley iteration; NaN outside the real domain), `besselJnZero(n, s)` for integer
  n ≥ 0 (McMahon's asymptotic start, Newton refinement with `J′ₙ = (Jₙ₋₁ − Jₙ₊₁)/2`). Bessel
  functions of integer order come from the C library (`j0`, `j1`, `jn`, `y0`, `y1`, `yn`).
- `Fitting.fit`: Levenberg–Marquardt as in architecture §8. Start λ = 1e-3; on success λ /= 10,
  on failure λ *= 10 (give up at λ > 1e12 → `.failed`). Central-difference Jacobian with step
  `h = 1e-6·max(|p|, 1e-6)`. Fixed parameters are left out of the Jacobian and get error 0.
  Fewer usable points than free parameters + 1 → `.failed("needs at least N points")`.
- `NelderMead`: standard coefficients (1, 2, 0.5, 0.5), initial simplex step 10 % of each
  parameter (0.1 when the parameter is 0), stop when the simplex's χ² spread is below
  `tolerance²·χ²` or at `maxIterations·100` evaluations; then compute covariance and errors from
  one Jacobian at the minimum.
- Reference comparisons in tests run with `tolerance = 1e-10` (the default 1e-4 stops earlier
  than the reference accuracy). Nelder–Mead never asks for a χ² spread below `1e-15·χ²`.
- `BuiltinModel`: formulas exactly as in `reference/legacy/fit-models.md`. Parameter order as in
  that table's "Parameters" column.
- **Initial guesses** (data sorted by x first; `span = xLast − xFirst`; `med` = median of y):

| Model | Guess |
|---|---|
| Exponential decay 1 | `y0 = yLast`; `t = xₑ − xFirst` where xₑ is the first x (linear interpolation) at which `|y − y0| ≤ |yFirst − y0|/e`, or `span/3` if none or not positive; `A = (yFirst − y0)·exp(xFirst/t)` |
| Exponential growth | `y0 = yFirst`; `t = xLast − xₑ` with xₑ the last x at which `|y − y0| ≤ |yLast − y0|/e`, or `span/3`; `A = (yLast − y0)·exp(−xLast/t)` |
| Exponential decay 2 | from the decay-1 guess (y0, A, T): `A1 = A2 = A/2`, `t1 = T/2`, `t2 = 2T` |
| Exponential decay 3 | `A1 = A2 = A3 = A/3`, `t1 = T/3`, `t2 = T`, `t3 = 3T` |
| Boltzmann | `A1 = yFirst`, `A2 = yLast`, `x0` = first x where y crosses `(A1+A2)/2` (else the middle x), `dx = span/10` |
| Peak models | Peak is upward when `yMax − med ≥ med − yMin`. `y0 = yMin` (upward) or `yMax`; `h = yExtreme − y0`; `xc` = x of the extreme; `FWHM` = distance between the half-height crossings on each side of the peak (linear interpolation; the data edge if a side has none; `span/5` if not positive) |
| Gauss | `w = FWHM/√(2 ln 2)`, `A = h·w·√(π/2)` |
| GaussAmp | `w = FWHM/(2√(2 ln 2))`, `A = h` |
| Lorentz | `w = FWHM`, `A = h·π·w/2` |
| Multi-peak (n) | Centres given by the caller; if none, smooth y with a 5-point moving average and take the n highest local maxima at least `span/(4n)` apart. Each peak: `FWHM = span/(4n)`, height = y at the centre − y0, converted as for the single peak; one shared `y0 = yMin` |

- `Contours.lines`: marching squares on the cell grid with linear interpolation along edges;
  resolve the two ambiguous cases with the cell-centre average; join segments into polylines.

**Accept — groups:** `special_functions` · `fit_exp_decay`, `fit_exp_decay_weighted`,
`fit_gauss`, `fit_lorentz`, `fit_boltzmann`, `fit_two_gauss` (start from each group's
`initial_guess`, both algorithms scaled and unscaled; check parameters, both error variants, χ²,
R²) · `fit_exp_decay_simplex`. Also: automatic guesses for D_exp, D_gauss, D_lorentz, D_boltz
and D_2peak (no centres given) converge to the same parameters within 1e-5 relative · fixing
`y0` of D_exp at its reference value leaves `A` and `t` at their reference values (1e-5) · three
points with a four-parameter model returns `.failed` · a contour of `z = x² + y²` on a 21 × 21
grid at level 25 % of the maximum is one closed polyline whose points all satisfy the level to
within one cell.

### M4 · Formula language

Files in `Sources/DavisFormula/`: `Lexer.swift`, `Parser.swift`, `Node.swift`, `Compiler.swift`,
`FunctionLibrary.swift`, `FormulaError.swift`, `Formula.swift`, `Suggestions.swift`.

Grammar, constants, contexts and name resolution: architecture §7.

- `FunctionLibrary.all`: one entry per function with `name`, `arity` (fixed or variadic ≥ 1),
  `category` (Basic, Trigonometric, Exponential, Rounding, Statistics, Special, Table),
  `signature`, `summary` (one sentence, own words), `example`, and the implementation.
- `EvaluationContext`: protocol with `variable(_ name:) -> Double?`,
  `column(named:row:) -> ColumnLookup`, `tableColumn(table:column:row:)`, `cell(i:j:)`, `row`,
  `rowCount`. Formula does not know about `ProjectState`; Core implements the protocol.
- Error messages (exact wording; `range` is the offending characters):

| Input | Message |
|---|---|
| `1+` | The expression ends too soon. |
| `(1+2` | A closing parenthesis is missing. |
| `1 2` | Unexpected "2". |
| `sine(1)` | Unknown function "sine". Did you mean "sin"? |
| `sin()` | "sin" takes 1 argument; 0 were given. |
| `foo+1` (no such name) | Unknown name "foo". |
| `col("nope")` | There is no column "nope" in this table. |
| reference to a text column | Column "label" holds text and cannot be used in a formula. |

  "Did you mean" suggests the nearest known name at edit distance ≤ 2.

**Accept:** every entry of JSON `formula.cases` evaluates to its value (1e-12 relative) · every
`formula.row_cases` entry gives the listed column (`null` = NaN) · the eight messages above ·
every function named in `reference/legacy/formula-functions.md` exists in `FunctionLibrary` with
non-empty signature, summary and example · `references` of `col("x")*y + tablecol("T","z")`
lists column `x`, column `y` (bare name) and table `T` column `z`.

### M5 · Core model and edits

Files in `Sources/DavisCore/`: `Model/` (one file per type of architecture §4),
`Edits/` (`ProjectState+Tree.swift`, `+Table.swift`, `+Matrix.swift`, `+Figure.swift`),
`FigureTheme.swift`, `PlotFactory.swift`, `EditError.swift`, `Naming.swift`.

All types `Codable`, `Equatable`. Mutations are `mutating` methods on `ProjectState` that throw
`EditError` (with a user-readable message following UI design §15):

| Group | Methods |
|---|---|
| Tree | `addFolder`, `addTable(name:rows:columns:in:)`, `addMatrix`, `addFigure`, `addNote`, `rename`, `move(_:to:at:)`, `delete`, `duplicate`, `dependents(of:)`, `uniqueName` |
| Table cells | `setCell(table:column:row:text:)` (parses by column type; throws on a non-number in a numeric column), `setValues`, `paste(table:at:rows:)` (grows the table; adds columns as needed), `clear`, `insertRows`, `removeRows`, `setRowCount` |
| Columns | `addColumn`, `insertColumn`, `removeColumns`, `moveColumn`, `setColumnName`, `setColumnComment`, `setColumnRole`, `setColumnFormat`, `setColumnType` (number ↔ text ↔ date conversion; unparseable → empty), `setColumnWidth`, `mask`, `unmask`, `clearMasks` |
| Table tools | `sort(table:columns:by:ascending:together:)`, `normalize(columns:)` (divide by the largest absolute value), `fill(columns:with:)` (row numbers, or uniform random numbers from a given seed) |
| Matrix | `setMatrixCell`, `setMatrixSize`, `setMatrixCoordinates`, `transpose`, `mirrorHorizontally`, `mirrorVertically`, `invert`, `determinant`, `matrixToTable`, `tableToMatrix` |
| Figure | `addLayer`, `removeLayer`, `arrangeLayers(rows:columns:gap:)`, `addSeries`, `removeSeries`, `updateSeries`, `updateAxis`, `addAnnotation`, `removeAnnotation`, `applyTheme`, `setFigureSize(preset:)` |

Rules to implement and test:

- Defaults: new table 30 rows × 2 columns named `1`, `2` with roles X, Y; new column role Y;
  number format automatic with 6 significant digits; column width 96.
- **Which X goes with a Y:** the nearest X column to its left; else the first X column; else the
  row number. **Error columns** attach to the nearest Y column to their left.
- `FigureTheme`: the four built-in themes and six size presets of UI design §9 as data.
- `PlotFactory.figure(kind:table:columns:theme:)` and `.series(…)` turn a column selection into
  series following the role rules, cycling theme colours and symbols. Selecting only Y columns
  works; error bars are added when error columns are attached.
- Names: unique, trimmed, no tab or newline; a clash appends " 2", " 3", ….

**Accept:** tests for every method (happy path + one failure) · JSON round-trip of a state that
uses every type · the role rules on a table `x, y, dx(xErr), dy(yErr), x2(X), y2` · `PlotFactory`
on that table with `y` and `y2` selected gives two scatter series, the first with both error
columns, bound to `x` and `x2` · deleting a table lists the figure that uses it in `dependents`.

### M6 · Session, undo, live analyses

Files: `ProjectSession.swift`, `Derivations/` (`Derivation.swift`, `DerivationSpec.swift`,
`DerivationEngine.swift`, one runner file per analysis), `ResultCard.swift`,
`FormulaBinding.swift` (the `EvaluationContext` over `ProjectState`).

Implement architecture §5 and §6 completely: `perform`, snapshot undo/redo, coalescing (using the
session's injectable `now` clock so tests do not sleep),
`addDerivation(_:) -> UUID` (creates the output table and columns, marked derived), `updateDerivation`,
`removeDerivation(_:keepOutputs:)`, `freeze`, and the update loop with ordering, cycle detection
and failure handling. Each successful fit or analysis with a result adds or replaces its
`ResultCard` (title such as "Gaussian fit of signal", parameters with errors, statistics line).

**Accept:**

- A formula column `y = 2*x` follows edits of `x`; undo restores both.
- Formula `a = b + 1`, `b = a + 1` → both failed with the cycle message; other columns unaffected.
- A fit derivation on D_gauss with automatic guess produces the reference parameters; editing one
  data value changes them; undo brings back the exact previous numbers.
- Every analysis type in architecture §6 has one test that creates it on reference data and
  checks its first output values against the same reference numbers used in M1–M3.
- Removing an input column marks the dependant failed with the message and keeps its old output.
- 100 single-cell edits with the same coalesce key within a second are one undo step.
- Undo memory: after 50 single-cell edits to one column of a 20-column, 100,000-row table, the
  19 untouched columns are still stored once (check with `withUnsafeBufferPointer` base addresses).

### M7 · Files

Files in `Sources/DavisIO/`: `ProjectCodec.swift`, `TextImporter.swift`, `TextDetection.swift`,
`TextExporter.swift`, `LatexTable.swift`.

Implement architecture §9.1 and §9.2.

**Accept:**

- Round trip: a state with number, text and date columns, a matrix, a figure, a note and a fit
  derivation encodes to files and decodes to an equal state. Data files are raw little-endian
  doubles of the expected byte count.
- A `version: 2` manifest is refused with the message of §9.1. A missing data file loads with
  that column empty and one warning.
- Import fixtures (write them into the tests as string literals):
  comma + header; tab without header; semicolon + decimal comma (detected); space-aligned with
  repeated spaces; quoted fields containing commas and `""`; CRLF line endings; a column with
  `NA` values; a date column; a file with two junk lines to skip; Latin-1 bytes.
  For each: detected options, column names, types, first and last values, unreadable count.
- CSV export then import returns the same numbers exactly (shortest round-trip formatting).
- LaTeX export of a 2 × 3 table matches a literal expected string.

### M8 · Command-line tool

`Sources/DavisTool/main.swift` with subcommands (plain argument parsing, no library):

| Command | Does |
|---|---|
| `demo` | Runs the two fits of §3 and prints them |
| `import <file> --out <project.davis>` | Imports a text file with detected options and saves a project |
| `info <project.davis>` | Lists items, columns, analyses and their status |
| `bench` | Times the operations of architecture §14 that exist so far and prints a table |

**Accept:** `swift run DavisTool demo` prints the numbers of §3 · `import` then `info` on a CSV
written from `ReferenceData.D_exp` shows one table, 2 columns, 81 rows · `swift run -c release
DavisTool bench` meets the budgets for formula recompute, fit and FFT (report the measured times
in `STATUS.md`; if a budget is missed, say by how much — do not hide it).

## 3. Expected output of `DavisTool demo`

Six significant digits; errors scaled by √(χ²/dof).

```
Polynomial fit (order 2) of S03
  a0 = -1.13029 ± 0.654896
  a1 = 2.69357 ± 0.264236
  a2 = -0.205945 ± 0.0212007
  chi2/dof = 0.310142   R2 = 0.946201
Exponential decay fit of D_exp
  y0 = 1.98113 ± 0.0362976
  A = 9.96321 ± 0.0925818
  t = 3.56605 ± 0.0683039
  chi2/dof = 0.0348208   R2 = 0.994524
```

## 4. Definition of done for Part 1

1. `swift build` has no warnings in the six library targets.
2. `Scripts/test.sh` passes; every reference group in the JSON is used by at least one test
   (add a test that lists the JSON's top-level groups and fails if one is never read).
3. `Scripts/bundle.sh` still produces a verified `build/Davis.app`.
4. `DavisTool demo` output equals §3.
5. `docs/plan/STATUS.md` lists every milestone with its commit, the measured `bench` times, and
   any deviation.

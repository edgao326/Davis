# 03 · Architecture

How the app is built. The interfaces here are fixed: an implementer may add to them, but changes
to what is written here go into `docs/plan/STATUS.md` under "Deviations" with the reason.

## 1. Ground truth about the build machine

Checked on this Mac with a throwaway project (`reference/spike/` holds the working code).

| Fact | Status |
|---|---|
| macOS 27.0.1, Apple silicon, Swift 6.2.3, macOS SDK 26.2 | Observed |
| **Only the Command Line Tools are installed — no Xcode, no `xcodebuild`** | Observed |
| A SwiftUI + AppKit app builds with `swift build` (debug and release, zero warnings) | Verified |
| `swift test` with Swift Testing works **only with three extra flags** (§3) | Verified |
| An `.app` assembled by a shell script, ad-hoc signed, passes `codesign --verify --deep --strict` | Verified |
| `DocumentGroup` + `ReferenceFileDocument` + a directory package compile for macOS 15 | Verified (compile only) |
| `NavigationSplitView`, `.inspector`, `Settings`, `CommandMenu`, custom `NSView`s in SwiftUI | Verified |
| PDF and PNG rendering with Core Graphics + Core Text inside `swift test` | Verified |
| Off-screen PNG snapshots of the real window, light and dark, without Xcode | Verified, with caveats (§12) |
| Swift ↔ Python over pipes with JSON lines | Verified |
| The bundled app launches and stays up | Verified |
| Saving and reopening a document through the system | **Not verified** — first milestone of Part 2 |
| Printing, drag and drop, million-row performance | **Not verified** — checked in the part that builds them |

Consequences: the project is a **Swift package with no Xcode project and no third-party
dependencies**. There are no asset catalogs (colours are defined in code, the icon is an `.icns`
made with `iconutil`). Tests use Swift Testing, not XCTest.

## 2. Package layout

```
Package.swift            name "Davis", tools 6.0, platforms [.macOS(.v15)], swiftLanguageModes [.v5]
Sources/
  DavisNumerics/         Foundation only. Pure math.
  DavisFormula/          → Numerics. The expression language.
  DavisCore/             → Formula, Numerics. Model, editing, live analyses.
  DavisIO/               → Core. Project files, text import/export, legacy import.
  DavisPlot/             → Core, Numerics. CoreGraphics, CoreText, ImageIO. No AppKit.
  DavisUI/               → all of the above. SwiftUI, AppKit. Resources: help, tutorials, samples.
  DavisApp/              → DavisUI. `main.swift` and the App scenes (`swift run DavisApp`).
  DavisTool/             → Core, IO, Plot (and UI from Part 4, to generate handbook pages).
                         Command-line tool (`swift run DavisTool`).
Tests/
  DavisNumericsTests/ DavisFormulaTests/ DavisCoreTests/ DavisIOTests/ DavisPlotTests/ DavisUITests/
  Support/               Shared test helpers and the reference values (target `DavisTestSupport`).
Scripts/
  test.sh  bundle.sh  snap.sh  release.sh
Support/
  Info.plist.template  AppIcon.icns  python/davis.py  python/davis_host.py
docs/  reference/
```

Rules:

- Dependencies point one way only, as listed. `DavisNumerics`, `DavisFormula`, `DavisCore` and
  `DavisIO` never import SwiftUI, AppKit or CoreGraphics.
- Swift 5 language mode on purpose: strict concurrency is not worth its cost here. All model and
  UI code runs on the main thread; computation is synchronous (§7).
- No file longer than 400 lines. One primary type per file.

## 3. Commands

| Task | Command |
|---|---|
| Build | `swift build` |
| Test everything | `Scripts/test.sh` |
| Test one target | `Scripts/test.sh --filter DavisNumericsTests` |
| Run from the build folder | `swift run DavisApp` |
| Build the app | `Scripts/bundle.sh` → `build/Davis.app` |
| UI snapshots | `Scripts/snap.sh` → `build/snapshots/*.png` |
| Command-line tool | `swift run DavisTool <subcommand>` |

`Scripts/test.sh` (bare `swift test` fails here with "no such module 'Testing'"):

```bash
#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
F=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
EXTRA=()
if [ -d "$F/Testing.framework" ] && ! xcode-select -p | grep -q Xcode.app; then
  EXTRA=(-Xswiftc -F -Xswiftc "$F" -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays
         -Xlinker -rpath -Xlinker "$F")
fi
swift test ${EXTRA[@]+"${EXTRA[@]}"} "$@"
```

(This exact script is verified and kept in `reference/spike/test.sh`. The odd-looking last line is
needed because the system `bash` is 3.2, where an empty array is an error under `set -u`.)

`Scripts/bundle.sh` follows `reference/spike/bundle.sh`: release build; copy the `DavisApp` executable to
`Contents/MacOS/Davis`; copy `Davis_DavisUI.bundle` and `Support/python`, `AppIcon.icns` into
`Contents/Resources`; write `Info.plist` from the template; `codesign --force --deep --sign -`
(or the Developer ID in `$DAVIS_SIGN_ID`); verify.

Resources are found through one locator (never `Bundle.module` directly):

```swift
public enum Resources {
    /// The DavisUI resource bundle: inside the .app it sits in Contents/Resources;
    /// when run from the build folder SwiftPM's own lookup is used.
    public static var bundle: Bundle {
        if let dir = Bundle.main.resourceURL,
           let b = Bundle(url: dir.appendingPathComponent("Davis_DavisUI.bundle")) { return b }
        return Bundle.module
    }
}
```

Files are addressed inside that bundle as `Resources/<path>` (the target copies its `Resources`
folder as is).

`main.swift` handles command-line flags **before** SwiftUI starts (the App struct has no `@main`):
`--snapshot <dir>`, `--selftest`, otherwise `DavisAppMain.main()`.

## 4. Data model (`DavisCore`)

Value types, `Codable`, `Equatable`. Identifiers are `UUID`s.

```swift
public struct ProjectState {
    public var formatVersion = 1
    public var rootFolder: UUID
    public var folders:     [UUID: Folder]
    public var tables:      [UUID: Table]
    public var matrices:    [UUID: Matrix]
    public var figures:     [UUID: Figure]
    public var notes:       [UUID: Note]
    public var derivations: [UUID: Derivation]     // live formulas and analyses (§6)
    public var results:     [ResultCard]           // oldest first
    public var themes:      [FigureTheme]          // user-saved figure themes
}
public struct Folder { public var id: UUID; var name: String; var children: [NodeRef] }
public enum NodeRef: Hashable { case folder(UUID), table(UUID), matrix(UUID), figure(UUID), note(UUID) }
```

### 4.1 Table

```swift
public struct Table {
    public var id: UUID; var name: String; var label: String
    public var columns: [Column]
    public var rowCount: Int                       // every column has exactly this many values
    public var showComments: Bool
    public var created: Date
}
public struct Column {
    public var id: UUID; var name: String; var comment: String
    public var role: ColumnRole                    // x, y, z, xError, yError, label, none
    public var values: ColumnValues
    public var format: ColumnFormat
    public var width: Double                       // points
    public var masked: RowSet                      // rows excluded from plots and analyses
    public var source: ColumnSource                // .user or .derived(derivationID) — derived is read-only
    public var revision: UInt64                    // +1 on every change of values or masked
}
public enum ColumnValues {
    case number([Double])                          // NaN = empty
    case text([String])                            // ""  = empty
    case date([Double])                            // seconds since 1970-01-01T00:00:00Z; NaN = empty
}
public enum ColumnFormat {
    case automatic(significant: Int)               // default: 6
    case decimal(places: Int), scientific(places: Int)
    case text
    case date(pattern: String)                     // default "yyyy-MM-dd HH:mm:ss"
    case month(short: Bool), weekday(short: Bool)  // number 1…12 / 1…7 shown as a name
}
public struct RowSet { public var ranges: [Range<Int>] }   // sorted, disjoint
```

Names: unique within a project for items, unique within a table for columns; any characters
except newline and tab; trimmed; a clash gets " 2", " 3"… appended.

### 4.2 Matrix, note

```swift
public struct Matrix {
    public var id: UUID; var name: String; var label: String
    public var rows: Int, columns: Int
    public var values: [Double]                    // row-major, count = rows*columns
    public var xFrom: Double, xTo: Double, yFrom: Double, yTo: Double   // default 1…columns, 1…rows
    public var format: ColumnFormat
    public var formula: String?
    public var revision: UInt64
}
public struct Note { public var id: UUID; var name: String; var kind: NoteKind /* text, python */; var text: String }
```

### 4.3 Figure

```swift
public struct Figure {
    public var id: UUID; var name: String; var label: String
    public var width: Double, height: Double       // points (1/72 in)
    public var baseFontSize: Double                // tick labels = base, titles = base+1, title = base+2
    public var fontFamily: String                  // "Helvetica Neue"
    public var background: RGBA
    public var layers: [Layer]
    public var alignPlotAreas: Bool
    public var revision: UInt64
}
public struct Layer {
    public var id: UUID
    public var frame: UnitRect                     // fraction of the page, origin top-left
    public var title: String
    public var frameStyle: FrameStyle              // open, boxed
    public var plotFill: RGBA?
    public var bottom: Axis, left: Axis, top: Axis, right: Axis
    public var series: [Series]
    public var legend: Legend
    public var annotations: [Annotation]
}
public struct Axis {
    public var visible: Bool; var title: String
    public var scale: AxisScale                    // linear, log10
    public var autoRange: Bool; var min: Double; var max: Double; var inverted: Bool
    public var majorStep: Double?                  // nil = automatic
    public var minorCount: Int?                    // nil = automatic
    public var tickDirection: TickDirection        // out, in, both, none
    public var labelsVisible: Bool
    public var labelFormat: AxisLabelFormat        // automatic, decimal(n), scientific(n), date(pattern),
                                                   // month, weekday, text(table: UUID, column: UUID)
    public var labelRotation: Double               // degrees
    public var color: RGBA; var lineWidth: Double
    public var majorGrid: LineStyle?; var minorGrid: LineStyle?
}
public struct Series {
    public var id: UUID; var label: String
    public var kind: SeriesKind
    public var source: SeriesSource
    public var xAxis: HorizontalAxis /* bottom, top */; var yAxis: VerticalAxis /* left, right */
    public var visible: Bool
    public var rows: Range<Int>?                   // nil = all rows
    public var style: SeriesStyle
}
public enum SeriesKind: String {
    case line, scatter, lineSymbol, dropLines, spline, stepsVertical, stepsHorizontal,
         columns, bars, area, pie, vectorsXYXY, vectorsXYAM, histogram, box,
         heatmap, contour, contourFilled, grayscale
}
public enum SeriesSource {
    case columns(table: UUID, x: UUID?, y: UUID, xError: UUID?, yError: UUID?, extra: [UUID])
    case function(FunctionSource)                  // cartesian(expr) | parametric(x:, y:) | polar(r:, theta:); from, to, points
    case matrix(UUID)
}
public struct SeriesStyle {
    public var line: LineStyle                     // visible, color, width, dash (solid, dashed, dotted, dashDot)
    public var symbol: SymbolStyle                 // visible, shape, size, fill, edge, edgeWidth
    public var fill: FillStyle                     // visible, color, opacity
    public var errorBars: ErrorBarStyle            // color (nil = series colour), width, cap, plus, minus
    public var bars: BarStyle                      // gapPercent, offsetPercent
    public var histogram: HistogramOptions         // automatic, binSize, begin, end
    public var box: BoxOptions                     // boxRange, whiskerRange (percentile pairs), boxWidth
    public var colorMap: ColorMapStyle             // name, min, max (nil = data range)
    public var contour: ContourOptions             // levels, lineColor (nil = colour map)
    public var vector: VectorOptions               // headLength, headAngle, filled, anchor (tail, middle, head)
}
public struct Legend { var visible: Bool; var position: LegendPosition /* corner preset or custom fraction */; var columns: Int; var framed: Bool }
public enum Annotation { case text(TextAnnotation), line(LineAnnotation), image(ImageAnnotation) }
```

`RGBA` encodes as `"#RRGGBBAA"`. Text in figures uses the label markup of UI §9. Annotation
positions are in axis coordinates of their layer (so they follow zooming) with a flag for
page-fraction coordinates. A time stamp is a text annotation; an arrow is a line annotation with
heads.

A series reads its data when the figure is drawn. There is no cached copy: this is what keeps
figures linked to tables.

## 5. Editing, undo, saving

```swift
public final class ProjectSession {                 // main thread only
    public private(set) var state: ProjectState
    public private(set) var revision: Int           // +1 after every successful change
    public var onChange: ((_ actionName: String) -> Void)?
    public init(state: ProjectState)
    /// Runs `change` on a copy. If it throws, nothing changes. Otherwise live analyses are
    /// brought up to date (§6), the old state goes on the undo stack, and `onChange` fires.
    @discardableResult
    public func perform(_ actionName: String, coalesce key: String? = nil,
                        _ change: (inout ProjectState) throws -> Void) -> Result<Void, EditError>
    public var canUndo: Bool { get }; public var canRedo: Bool { get }
    public func undo(); public func redo()
    public var undoLimit: Int                        // default 100
    public var now: () -> Date                       // injectable clock, so tests control coalescing
}
```

- **Undo is by snapshot.** The undo stack holds earlier `ProjectState` values. Swift arrays are
  copy-on-write, so a snapshot shares every column that did not change; only edited columns cost
  memory. This removes a whole class of "inverse command" bugs.
- `coalesce`: successive changes with the same key within one second merge into one undo step
  (dragging a slider, typing in a field).
- All mutations are methods in extensions of `ProjectState`
  (`mutating func setCell(…)`, `addColumn(…)`, `moveNode(…)`, …) that validate and throw
  `EditError`. Views never touch `state` except through `perform`.
- The UI layer registers each step with the window's `UndoManager` (so Edit ▸ Undo shows the
  action name and the document is marked edited); the handler calls `session.undo()` and
  registers the redo.
- **Workspace state** — open tabs, split, panel and sidebar visibility, tree expansion — is a
  separate `WorkspaceState`, saved with the project but not undoable.

## 6. Live formulas and analyses (`Derivation`)

```swift
public struct Derivation {
    public var id: UUID; var name: String
    public var spec: DerivationSpec
    public var live: Bool                           // recompute when inputs change
    public var status: DerivationStatus             // ok, failed(message)
    public var output: OutputTarget                 // table + the column IDs this derivation owns
    public var result: AnalysisResult?              // numbers shown in the Analysis tab and Results
    public var inputRevisions: [UUID: UInt64]       // column revisions at the last run
}
public enum DerivationSpec {
    case columnFormula(ColumnFormulaSpec), matrixFormula(MatrixFormulaSpec)
    case fit(FitSpec), statistics(StatisticsSpec), fft(FFTSpec), fftFilter(FFTFilterSpec)
    case smooth(SmoothSpec), interpolate(InterpolateSpec), integrate(IntegrateSpec)
    case differentiate(DifferentiateSpec), correlate(CorrelateSpec), convolve(ConvolveSpec)
}
public struct DataRange {                            // the "Input" block of every curve analysis
    public var table: UUID; var x: UUID?; var y: UUID; var yError: UUID?
    public var rows: Range<Int>?; var xMin: Double?; var xMax: Double?
}
```

Rows that are empty (NaN) or masked in any used column are skipped. With `x == nil` the row
number (1-based) is x.

| Analysis | Input | Parameters | Output columns (in a new table unless noted) | Result |
|---|---|---|---|---|
| Column formula | the table | expression | the column itself (same table) | — |
| Matrix formula | the matrix | expression | the matrix values | — |
| Fit | `DataRange`, weighting (none, yError column, Poisson √y, any column) | model (built-in or expression + parameter names), initial values, fixed flags, algorithm, tolerance, max iterations, error scaling, curve (`uniform(points)` or `sameX`), residuals | `x`, `fit` [, `x data`, `residual`] | parameters ± errors, χ², dof, χ²/dof, R², iterations, status, covariance |
| Column statistics | table, columns, rows | — | `Column`, `n`, `Mean`, `SD`, `Variance`, `SE`, `Sum`, `Min`, `iMin`, `Max`, `iMax`, `Median` | — |
| Row statistics | table, columns | — | `Row`, `n`, `Mean`, `SD`, `Variance`, `Sum`, `Min`, `Max` | — |
| FFT | real column, optional imaginary column, sampling (x column or interval) | inverse, normalize amplitude, shift | `Frequency` (or `Time`), `Real`, `Imaginary`, `Amplitude`, `Phase` (degrees) | — |
| FFT filter | `DataRange` | kind (low, high, band pass, band block), f1, f2, keep DC | `x`, `filtered` | settings |
| Smooth | `DataRange` | Savitzky–Golay (left, right, order) · moving average (points) · FFT (points) | `x`, `smoothed` | settings |
| Interpolate | `DataRange` | method (linear, cubic, Akima), from, to, points | `x`, `interpolated` | — |
| Integrate | `DataRange` | method, from, to | `x`, `integral` (running) | area, x and y of the maximum |
| Differentiate | `DataRange` | — | `x`, `derivative` | — |
| Correlate / autocorrelate | two columns (or one) | — | `Lag`, `Correlation` | — |
| Convolve / deconvolve | signal column, response column | — | `Index`, `Result` | — |

Sort, normalize, fill, translate and matrix operations are ordinary edits, not derivations.

**Bringing analyses up to date** (`DerivationEngine.update(&state)`, called by `perform`):

1. A derivation is stale when a column it reads has a revision different from the recorded one,
   or its spec changed.
2. Order the stale ones so that producers come before consumers (output columns of one may be
   inputs of another). A cycle marks every member `failed("These formulas refer to each other.")`.
3. Run each: compute, write the output columns (bumping their revisions), store `result`, set
   `status`. A failure keeps the previous output values and sets `status` to the message.
4. Repeat until nothing is stale (bounded by the number of derivations).

Deleting an input column marks dependants failed ("Column 'y' no longer exists."); it does not
delete them. Deleting a derivation offers to keep its outputs as plain data ("Freeze Results").

Computation is synchronous on the main thread in version 1. `DerivationEngine` is the only place
that would change to move it off the main thread later.

## 7. Formula language (`DavisFormula`)

Compatible with the prototype's functions (`reference/legacy/formula-functions.md`), with exact
expected values in `reference/numerics/numeric-goldens.json` → `formula`.

```
expr    := or ( "?" expr ":" expr )?            ternary, right-associative
or      := and ( "||" and )*
and     := cmp ( "&&" cmp )*
cmp     := add ( ("==" | "!=" | "<" | "<=" | ">" | ">=") add )?
add     := mul ( ("+" | "-") mul )*
mul     := unary ( ("*" | "/") unary )*
unary   := ("-" | "+" | "!") unary | power
power   := primary ( "^" unary )?               so  -2^2 = -4,  2^-1 = 0.5,  2^3^2 = 512
primary := number | string | name | name "(" (expr ("," expr)*)? ")" | "(" expr ")"
number  := digits ("." digits)? (("e"|"E") ("+"|"-")? digits)?  |  "." digits …
string  := '"' any characters except '"' '"'
name    := letter or "_" followed by letters, digits, "_"
```

- All values are doubles. Comparisons and logic give 1 or 0; anything non-zero is true.
- NaN in → NaN out (an empty cell stays empty).
- Constants: `pi`, `PI`, `Pi`, `_pi`; `e`, `E`, `_e`.
- Functions (the 46 legacy functions): `abs acos acosh asin asinh atan atanh avg bessel_j0 bessel_j1
  bessel_jn bessel_jn_zero bessel_y0 bessel_y1 bessel_yn beta ceil cos cosh erf erfc erfz erfq exp
  floor gamma gammaln hazard ln log log10 log2 min max mod pow rint sign sin sinh sqrt sum tan
  tanh w0 wm1`. `log` is base 10; `ln` is natural. `bessel_jn(x, n)` and `bessel_yn(x, n)` take
  x first.
- Each function is one entry in `FunctionLibrary` with name, arity, category, signature, summary
  and example. The function browser, autocomplete and the handbook's reference page are all
  generated from that table.

Names available by context:

| Context | Variables | Table access |
|---|---|---|
| Column formula | `i` (row, from 1), `n` (row count) | `col("name")`, `col("name", row)`, `col(k)`, `tablecol("Table", "name")`; a bare name that is a column name means `col("name")` unless a variable or constant has that name |
| Matrix formula | `i`, `j`, `x`, `y`, `rows`, `cols` | `cell(i, j)` |
| Function plot | `x` (Cartesian), `t` (parametric, polar) | — |
| Fit model | `x` and the declared parameter names | — |

```swift
public struct Formula {
    public init(_ source: String) throws            // throws FormulaError(message, range)
    public var references: Set<FormulaReference>    // columns and tables it reads (for the engine)
    public func evaluate(_ context: EvaluationContext) -> Double
}
```

The parser produces a tree that is compiled once into closures; evaluating a column is a loop
over rows. `FormulaError` carries the character range so the editor can underline the problem
and say what is wrong ("Unknown function 'sine'. Did you mean 'sin'?").

## 8. Numerics (`DavisNumerics`)

Pure Swift, no Accelerate, so results are the same everywhere and the code is testable in
isolation. Every routine has reference values in `numeric-goldens.json` (computed with NumPy and
SciPy by `reference/numerics/make_goldens.py`).

```swift
public struct SplitMix64 { init(seed: UInt64); mutating func next() -> UInt64; mutating func uniform() -> Double; mutating func normal() -> Double }
public enum Statistics {
    static func summary(_ v: [Double]) -> Summary          // n, sum, mean, sd, variance, se, min, max, iMin, iMax, median
    static func percentile(_ v: [Double], _ p: Double) -> Double   // linear interpolation at rank p·(n−1)
    static func histogram(_ v: [Double], begin: Double, end: Double, binSize: Double) -> [Int]
    static func automaticBins(_ v: [Double]) -> (begin: Double, end: Double, binSize: Double)
}
public enum LinearAlgebra {
    static func leastSquares(design: Matrix2D, y: [Double], weights: [Double]?) -> LeastSquaresResult   // Householder QR
    static func solve(_ a: Matrix2D, _ b: [Double]) -> [Double]?    // LU with partial pivoting
    static func inverse(_ a: Matrix2D) -> Matrix2D?
    static func determinant(_ a: Matrix2D) -> Double
}
public struct FitProblem { var x, y: [Double]; var sigma: [Double]?; var model: FitModel; var initial: [Double]; var fixed: [Bool] }
public struct FitModel { var parameterNames: [String]; var value: (_ x: Double, _ p: [Double]) -> Double }
public struct FitOptions { var algorithm: FitAlgorithm; var tolerance = 1e-4; var maxIterations = 1000; var errorScaling: ErrorScaling = .automatic }
public struct FitOutcome { var parameters, errors: [Double]; var covariance: Matrix2D; var chi2: Double; var dof: Int; var r2: Double; var iterations: Int; var status: FitStatus }
public enum Fitting {
    static func fit(_ problem: FitProblem, _ options: FitOptions) -> FitOutcome
    static func polynomial(x: [Double], y: [Double], sigma: [Double]?, order: Int, errorScaling: ErrorScaling) -> FitOutcome
}
public enum BuiltinModel: CaseIterable { /* linear, polynomial, expDecay1…3, expGrowth, boltzmann, gauss, gaussAmp, lorentz, multiGauss(n), multiLorentz(n) */
    var formula: String; var parameterNames: [String]; var parameterMeaning: [String]
    func model() -> FitModel
    func initialGuess(x: [Double], y: [Double]) -> [Double]
}
public enum FFT { static func transform(re: [Double], im: [Double], inverse: Bool) -> (re: [Double], im: [Double]) }   // any length
public enum Spectrum { static func filter(_ y: [Double], dt: Double, kind: FilterKind, f1: Double, f2: Double?, keepDC: Bool) -> [Double] }
public enum Smoothing {
    static func savitzkyGolay(_ y: [Double], left: Int, right: Int, order: Int) -> [Double]
    static func movingAverage(_ y: [Double], points: Int) -> [Double]
    static func fft(_ y: [Double], dt: Double, points: Int) -> [Double]
}
public struct Interpolant { init?(x: [Double], y: [Double], method: InterpolationMethod); func value(at x: Double) -> Double; func integral(from a: Double, to b: Double) -> Double }
public enum Calculus { static func differentiate(x: [Double], y: [Double]) -> [Double]; static func trapezoid(x: [Double], y: [Double]) -> Double }
public enum Signal {
    static func convolveSame(_ s: [Double], _ r: [Double]) -> [Double]; static func convolveFull(_ s: [Double], _ r: [Double]) -> [Double]
    static func deconvolve(_ c: [Double], _ r: [Double]) -> [Double]; static func correlate(_ x: [Double], _ y: [Double]) -> (lags: [Int], values: [Double])
}
public enum Ticks { static func linear(min: Double, max: Double, target: Int = 5) -> TickSet; static func log10(min: Double, max: Double) -> TickSet; static func niceRange(min: Double, max: Double) -> (Double, Double) }
public enum Contours { static func lines(values: [Double], rows: Int, columns: Int, level: Double) -> [[(x: Double, y: Double)]] }   // marching squares, in cell coordinates
```

Conventions (all pinned by the reference values):

- **FFT**: forward `X[k] = Σ x[n]·e^(−2πikn/N)`, no scaling; inverse `+` and `1/N`. Power-of-two
  lengths use radix-2; other lengths use Bluestein's algorithm.
- **Fitting**: Levenberg–Marquardt on `χ² = Σ ((y − f)/σ)²` (σ = 1 when unweighted), numerical
  Jacobian by central differences. *Scaled* damps with `λ·diag(JᵀWJ)`, *unscaled* with `λ·I`.
  Stops when the relative change of χ² and of every parameter is below `tolerance`, or at
  `maxIterations`. Covariance `(JᵀWJ)⁻¹`. Errors are its diagonal's square roots, multiplied by
  `√(χ²/dof)` when scaled. `ErrorScaling.automatic` = scaled when unweighted, unscaled when σ is
  given. `R² = 1 − χ²/Σw(y − ȳ_w)²`. Nelder–Mead minimises the same χ² and takes its covariance
  from one numerical Jacobian at the minimum.
- **Initial guesses** for built-in models are deterministic functions of the data (peak position
  = x of the extreme y, width from the half-maximum crossings, offset = minimum, decay time from
  the 1/e point, sigmoid centre from the half-height crossing). They are specified in
  `docs/plan/part-1-engine.md` and tested by "automatic guess converges to the reference fit".
- **Percentiles**, **histogram bins**, **Savitzky–Golay edges**, **moving-average edges**,
  **Akima end slopes**, **differentiation at the ends**, **convolution alignment** and **tick
  selection** are each defined in one sentence next to their reference values in the JSON.

## 9. Files (`DavisIO`)

### 9.1 Project file

A document **package** (a folder that Finder shows as one file), extension `.davis`, type
`com.example.davis.project` conforming to `com.apple.package`.

```
Experiment.davis/
  manifest.json      { "format": "davis-project", "version": 1, "app": "Davis 1.0", "saved": "<ISO date>" }
  project.json       ProjectState; column values replaced by {"kind","file","count"}
  workspace.json     WorkspaceState
  data/<uuid>.f64    raw little-endian doubles: number and date columns, matrices
  data/<uuid>.json   JSON array of strings: text columns
  preview.png        thumbnail of the first figure (512 px wide)
```

```swift
public enum ProjectCodec {
    static func encode(_ state: ProjectState, workspace: WorkspaceState) throws -> [String: Data]   // relative path → bytes
    static func decode(_ files: [String: Data]) throws -> (ProjectState, WorkspaceState)
}
```

JSON is written with sorted keys and ISO-8601 dates. Unknown keys are ignored on read. A
`version` greater than 1 is refused with "This project was saved by a newer version of Davis."
A missing data file makes that column empty and adds a warning, not a failure.

### 9.2 Delimited text

```swift
public struct TextImportOptions {
    var separator: Separator          // automatic, tab, comma, semicolon, space, custom(String)
    var skipLines = 0; var firstRowIsHeader = true
    var decimal: DecimalSeparator     // period, comma
    var mergeRepeatedSeparators = false; var trimWhitespace = true
    var missingTokens = ["NA", "NaN", "-"]
    var encoding: TextEncoding        // automatic, utf8, utf16, latin1
}
public enum TextImporter {
    static func detect(_ data: Data) -> TextImportOptions
    static func read(_ data: Data, options: TextImportOptions, maxRows: Int? = nil) throws -> ImportedTable
}
```

- Quoted fields follow RFC 4180. Line endings: LF, CRLF, CR.
- **Automatic separator**: over the first 50 non-empty lines, the candidate (tab, comma,
  semicolon, space — in that order of preference) that gives the same field count, greater than
  one, on every line. A semicolon-separated file whose fields look like `12,5` sets the decimal
  separator to comma.
- **Header**: automatic detection says "has header" when the first row contains no number and
  the second contains at least one.
- **Column type**: number when at least 90 % of the non-missing fields parse as numbers (the
  rest become empty and are counted as unreadable); date when all parse as `yyyy-MM-dd`,
  `yyyy-MM-dd HH:mm[:ss]` or `yyyy/MM/dd`; otherwise text.
- **Roles**: first column X, the others Y; a single column is Y.

Export: CSV/TSV with header row, numbers at full precision (shortest round-trip) or as
displayed; LaTeX `tabular`; figures in `DavisPlot`.

### 9.3 Legacy `.sciprj` (import only, Part 4)

Observed structure (fixtures in `reference/samples/`): a text file whose first line is
`SciDAVis <version> project file`, then `<scripting-lang>`, `<windows>`, then blocks. A
`<table>` block is a byte count followed by one line of XML
(`<table name columns rows>` → `<column name type mode plot_designation>` → `<row index>value</row>`,
optional `<formula>`). A `<multiLayer>` block holds `<graph>` sections of tab-separated records
(`PlotTitle`, `AxesTitles`, `EnabledAxes`, `scale`, `curve`, `<legend>` …). gzip-compressed
files (`.sciprj.gz`) are the same after decompression.

Tables, matrices, notes and folders import fully. Figures import best effort: series (table and
columns, kind), axis titles, title, axis ranges. Everything not understood is listed in an
import report shown to the user — nothing is dropped silently.

## 10. Table grid (`DavisUI/Grid`)

A custom AppKit view, because SwiftUI `Table` and `NSTableView` have no cell-range selection and
the app needs spreadsheet behaviour at a million rows.

```
GridContainerView (NSView)
├── GridCornerView          select-all corner
├── GridHeaderView          column headers; its bounds follow the horizontal scroll
├── GridGutterView          row numbers; its bounds follow the vertical scroll
└── NSScrollView → GridBodyView (document view; draws only the visible cells)
```

Logic is separated from drawing and tested without a window:

| Type | Responsibility |
|---|---|
| `GridMetrics` | Column x-offsets (prefix sums), row ↔ y, visible range for a rectangle, hit testing |
| `GridSelection` | `.cells(anchor, active)`, `.columns(set, active)`, `.rows(set, active)`, `.all`; move, extend, toggle |
| `GridClipboard` | Selection ↔ tab-separated text (RFC 4180 quoting when needed) |
| `CellFormatter` | Value + `ColumnFormat` → string (true minus sign), with a cache for the visible window |

```swift
public protocol GridDataSource: AnyObject {
    var rowCount: Int { get }; var columnCount: Int { get }
    func header(_ column: Int) -> GridColumnHeader          // name, meta line, role, isDerived, width
    func text(row: Int, column: Int) -> String
    func cellStyle(row: Int, column: Int) -> GridCellStyle  // alignment, masked, readOnly
}
public protocol GridDelegate: AnyObject {
    func grid(_ g: GridContainerView, commit text: String, row: Int, column: Int) -> Bool   // false = rejected
    func grid(_ g: GridContainerView, paste rows: [[String]], at origin: (row: Int, column: Int))
    func gridDeleteSelection(_ g: GridContainerView)
    func gridSelectionChanged(_ g: GridContainerView)
    func grid(_ g: GridContainerView, menuFor target: GridMenuTarget) -> NSMenu?
    func grid(_ g: GridContainerView, resize column: Int, to width: CGFloat)
    func gridAddColumn(_ g: GridContainerView)
}
```

One borderless `NSTextField` is placed over the active cell for editing. The same grid shows
tables, matrices and the import preview.

## 11. Plot engine (`DavisPlot`)

```
Figure + DataProvider ──▶ FigureLayout ──▶ Scene (display list) ──▶ CGSceneRenderer ──▶ screen, PDF, PNG
     (model)               (ticks, text        [SceneItem]         SVGSceneWriter  ──▶ SVG
                            sizes, margins)
```

- `DataProvider` gives column and matrix values by ID. `ProjectState` implements it; tests use a
  stub.
- `FigureLayout` resolves automatic ranges and ticks (`Ticks`), measures text with Core Text,
  computes margins, and places each layer's plot area. With `alignPlotAreas`, layers in the same
  row or column of the layout share margins.
- `Scene` is a flat, ordered list. Each item has the model element it came from, so the same
  list is used for drawing, hit testing, selection outlines and export:

```swift
public struct Scene { public var size: CGSize; public var items: [SceneItem] }
public struct SceneItem {
    public var element: ElementRef          // figure, layer(id), axis(layer, position), axisTitle, tickLabels,
                                            // series(layer, id), point(series, row), legend, annotation(id) …
    public var shape: SceneShape            // path(ScenePath), text(TextBlock, anchor point, angle), image(CGImage, rect)
    public var stroke: StrokeStyle?; public var fill: RGBA?
    public var clip: CGRect?
}
public enum SceneBuilder { static func build(_ figure: Figure, data: DataProvider) -> Scene }
public enum FigureExport {
    static func pdf(_ scene: Scene) -> Data
    static func png(_ scene: Scene, dpi: Double, transparent: Bool) -> Data
    static func svg(_ scene: Scene) -> String
}
public func hitTest(_ scene: Scene, at point: CGPoint, tolerance: CGFloat) -> ElementRef?
```

- `ScenePath` is the package's own path type (move, line, curve, close) so that the SVG writer
  and the tests do not depend on `CGPath`.
- Text is a `TextBlock` of runs (string, size, weight, italic, baseline shift) produced by the
  label-markup parser; in PDF and SVG it stays text.
- A line series with more points than four times the plot width in pixels is drawn as a
  min/max envelope per pixel column; export uses the same rule at the export resolution.
- Colour maps come from `reference/numerics/colormaps.json` (17 stops each, linear in sRGB).
- Nothing in `DavisPlot` knows about screens, windows or the mouse. The on-screen view
  (`FigureCanvasView`, an `NSView` in `DavisUI`) draws the scene, draws selection handles on top,
  and turns mouse events into edits through the active tool object.

## 12. App, documents, windows (`DavisApp`, `DavisUI`)

- `DocumentGroup(newDocument: { DavisDocument() }) { file in ProjectWindow(document: file.document) }`.
  `DavisDocument: ReferenceFileDocument` owns a `ProjectSession`; `snapshot(contentType:)`
  returns the encoded file dictionary; `fileWrapper(snapshot:configuration:)` builds the package.
  (API shape as in `reference/spike/SpikeDocument.swift` — note `configuration.file` and
  `file.document`.)
- Window tabbing is turned off (`NSWindow.allowsAutomaticWindowTabbing = false`); the app has its
  own tabs.
- The **Welcome window** is an `NSWindow` owned by the app delegate (not a SwiftUI scene), so
  the app decides exactly when it appears: at launch when the setting is on and no document was
  reopened, and from Window ▸ Welcome to Davis. `applicationShouldOpenUntitledFile` returns false.
- The **Handbook** is a SwiftUI `Window` scene; **Settings** is a `Settings` scene.
- **Commands**: one registry.

```swift
public struct AppCommand {
    public let id: String                   // "table.addColumn"
    public let title: String; let menuPath: [String]; let shortcut: KeyboardShortcut?; let symbol: String?
    public let isEnabled: (CommandContext) -> CommandAvailability    // .enabled or .disabled(reason)
    public let run: (CommandContext) -> Void
}
```

  Menus, toolbar items, context menus and the command palette are all built from this registry,
  so a command is defined once and its "why disabled" reason is shown everywhere. `CommandContext`
  gives the session, the focused editor, and the current selection.
- **Editors** register by item kind (`EditorRegistry`), so Part 3 adds the figure editor without
  touching the shell. The inspector asks the focused editor for its tabs.

**Snapshots.** `Davis --snapshot <dir>` renders a list of named scenes (`SnapshotScenes`) off
screen, in light and dark, to PNG. What the spike established:

- Create an `NSWindow` that is never ordered front, set an `NSHostingView` as content, set the
  appearance on `NSApp` **and** the window, lay out, run the run loop briefly, then capture
  `contentView.superview` (this includes title bar and toolbar) with
  `bitmapImageRepForCachingDisplay` / `cacheDisplay`.
- The window renders in its inactive look (dimmed selection and toolbar). That is expected.
- SwiftUI may resize the hosting view to fit its content; set explicit `.frame` sizes on the
  root view of each scene.
- A `Form` hosted alone, outside a window, can lose its labels; always snapshot inside a window.

## 13. Python (`DavisUI/Scripting`, `Support/python`)

Python runs **outside** the app, as a child process. The app stays small, the user's own
packages (NumPy, SciPy, pandas) are available, and a crash in a script cannot take the app down.

- **Finding Python**: the path in Settings; else `$DAVIS_PYTHON`; else the first of
  `/opt/homebrew/bin/python3`, `/usr/local/bin/python3`, `~/.pyenv/shims/python3`,
  `/usr/bin/python3` that answers `-c "import sys; print(sys.version_info[:2])"` within 3 s with
  3.9 or newer. None found → the console shows how to install it; nothing else in the app
  depends on Python.
- **Start**: `python3 -u Support/python/davis_host.py` with `PYTHONPATH` set to that folder.
- **Protocol**: JSON-RPC 2.0, one JSON object per line, over the child's stdin/stdout. The host
  script replaces `sys.stdout`/`sys.stderr` so that `print` becomes `output` notifications on the
  same channel and never corrupts it.

| Direction | Message | Meaning |
|---|---|---|
| app → Python | `exec {code, name}` | Run code in the session namespace; reply when finished (`ok` or `error` with traceback) |
| app → Python | `interrupt` (also sends SIGINT), `shutdown` | |
| Python → app | `output {stream, text}` | Notification |
| Python → app | `project.list`, `table.read`, `table.write`, `table.create`, `matrix.read`, `matrix.write`, `figure.create`, `figure.addSeries`, `figure.export`, `analysis.fit`, `results.add` | Requests answered by the app on the main thread |

- The Swift side reads with a `FileHandle` readability handler, splits lines, and dispatches to
  the main thread. Each `exec` is wrapped in one `perform("Run Script")`, so a whole script run
  is one undo step.
- The Python module:

```python
import davis
t = davis.table("Table1")              # proxy
x = t["x"]                             # list of floats (numpy array when numpy is importable)
t["y2"] = [v * 2 for v in x]           # create or replace a column
r = davis.new_table("Result", {"x": xs, "y": ys}, roles={"x": "X", "y": "Y"})
fig = davis.plot(t, x="x", y="y", kind="scatter", title="Decay")
fit = davis.fit(t, x="x", y="y", model="exp_decay")     # dict: parameters, errors, chi2, r2
fig.export("~/Desktop/decay.pdf")
```

## 14. Performance budgets

| Operation | Budget |
|---|---|
| Scroll a 1,000,000 × 20 table | 60 frames per second; only visible cells are formatted |
| Paste 100,000 × 10 cells | under 1 s |
| Recompute a column formula over 1,000,000 rows | under 0.5 s |
| Nonlinear fit, 100,000 points, 4 parameters | under 0.5 s |
| FFT of 1,048,576 points | under 0.2 s |
| Redraw a figure with 5 series × 10,000 points | under 16 ms |
| Open a project with 50 tables of 10,000 rows | under 1 s |

## 15. Rules for code

1. No third-party packages. No network access anywhere in the app.
2. No size, colour or font literal outside `DS` (UI) or `FigureTheme` (figures).
3. User-visible strings go through `String(localized:)`. They follow UI design §15.
4. No `!` force unwraps and no `try!` outside tests. No `print` in library targets.
5. Views do not mutate the model directly; they call commands or `session.perform`.
6. Every public function in Numerics and Formula has a test against a reference value.
7. Files stay under 400 lines; split by responsibility, not by line count alone.

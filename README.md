# Davis

Davis is a native macOS scientific data-analysis and plotting application (SwiftUI, AppKit, Core Graphics, Core Text), designed as a clean-room macOS redesign of SciDAVis. It builds with Swift Package Manager and Apple's Command Line Tools — no Xcode project and no third-party Swift packages.

![Davis main window with table and fitted figure](docs/screenshots/davis-main.png)

## Features

- **Tables & Formulas:** High-speed native grid (`NSView`), column roles (`X`, `Y`, `Z`, `xErr`, `yErr`, `Lbl`), masked cells, CSV/TSV/whitespace import with automatic European delimiter/decimal detection, LaTeX export, and live formula columns with 46 scientific functions.
- **Publication Figures:** Vector Core Graphics / Core Text renderer (PDF, SVG, PNG, print, copy), 16 plot types, error bars, dual axes, multi-panel grids, matrix heatmaps & contours, Plain/Dark/Minimal themes, interactive tools (Pointer, Zoom, Pan, Data Reader, Range, Text, Arrow), and a structured Format/Data inspector.
- **Live Analyses:** Built-in and custom nonlinear curve fitting (Levenberg–Marquardt and Nelder–Mead), multi-peak fitting, FFT, FFT filtering, smoothing (Savitzky–Golay, moving average, FFT), interpolation, integration, differentiation, correlation, convolution, and statistics — all live-updating on data edits and undoable in one step.
- **Learning Built In:** Welcome window with 10 deterministic sample projects, 6 interactive step-by-step tutorials with a live Guide Bar, and a 44-page native Handbook (`⌘?`) with live search and auto-generated command/function/fit-model references.
- **Python Scripting:** Out-of-process JSON-RPC 2.0 Python 3 bridge (`davis` module with optional NumPy), interactive Console, and script notes where each run is a single Undo step.
- **Legacy Import:** Imports SciDAVis `.sciprj` and `.sciprj.gz` projects with a summary report of any unimported styling.

## Requirements

- macOS 15 or later
- Xcode Command Line Tools (`swift` 6.0+ toolchain)
- Optional: Python 3.9+ for scripting

## Build, Test, and Run

```bash
# Build
swift build

# Run the full test suite (use Scripts/test.sh on Command Line Tools machines)
Scripts/test.sh

# Build build/Davis.app
Scripts/bundle.sh

# Build, sign, and package build/Davis-1.0.0.dmg
Scripts/release.sh

# Regenerate all light + dark UI snapshots into build/snapshots/
Scripts/snap.sh
```

## Repository Layout

| Path | Contents |
|---|---|
| `Sources/DavisNumerics/` | Curve fitting (LM, Nelder–Mead), FFT, filters, smoothing, statistics, ticks, contours |
| `Sources/DavisFormula/` | Formula lexer, parser, evaluator, and 46-function library |
| `Sources/DavisCore/` | Project data model, undo/redo, live derivation engine, sample builders |
| `Sources/DavisIO/` | `.davis` package codec, CSV/TSV/LaTeX I/O, legacy `.sciprj` importer |
| `Sources/DavisPlot/` | Core Graphics / Core Text figure layout, 16 plot types, heatmaps, PDF/PNG/SVG export |
| `Sources/DavisUI/` | SwiftUI/AppKit workspace, grid, figure canvas, inspectors, tutorials, Handbook, Python bridge |
| `Sources/DavisApp/` | macOS application entry point and `--selftest` / `--bench-grid` harness |
| `Sources/DavisTool/` | CLI tool (`bench`, `render`, `gallery`, `make-samples`, `docs`, `make-icon`) |
| `Support/` | `Info.plist.template`, `AppIcon.icns`, and `python/` host & `davis` module |
| `Scripts/` | `test.sh`, `bundle.sh`, `release.sh`, `snap.sh` |
| `docs/` | Product, UI, architecture, instruction specs, mockups, and implementation status |
| `Tests/` | Swift Testing suites across all modules |

## License

License TBD.

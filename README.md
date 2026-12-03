# Davis

Davis is a native macOS app for exploring scientific data, fitting models, and making publication-quality figures. It reimagines the [SciDAVis](https://scidavis.sourceforge.net/) workflow for the Mac and can import existing SciDAVis projects.

![Davis main window with table and fitted figure](docs/screenshots/davis-main.png)

## Download and install

The prebuilt app requires **macOS 15 or later** and a Mac with **Apple silicon**.

1. Download `Davis-2.0.0.dmg` from [GitHub Releases](https://github.com/edgao326/scidavis-redesign/releases/latest).
2. Open the disk image and drag **Davis** into **Applications**.
3. On the first launch, right-click **Davis** in Applications and choose **Open**. The app is ad hoc signed and the download is not notarized. If macOS still blocks it, try opening it once, then go to **System Settings → Privacy & Security** and click **Open Anyway** for Davis.

## Features

- **Tables & Formulas:** High-speed native grid (`NSView`), column roles (`X`, `Y`, `Z`, `xErr`, `yErr`, `Lbl`), masked cells, CSV/TSV/whitespace import with automatic European delimiter/decimal detection, LaTeX export, and live formula columns with 46 scientific functions.
- **Publication Figures:** Vector Core Graphics / Core Text renderer (PDF, SVG, PNG, print, copy), 16 plot types, error bars, dual axes, multi-panel grids, matrix heatmaps & contours, Plain/Dark/Minimal themes, interactive tools (Pointer, Zoom, Pan, Data Reader, Range, Text, Arrow), and a structured Format/Data inspector.
- **Live Analyses:** Built-in and custom nonlinear curve fitting (Levenberg–Marquardt and Nelder–Mead), multi-peak fitting, FFT, FFT filtering, smoothing (Savitzky–Golay, moving average, FFT), interpolation, integration, differentiation, correlation, convolution, and statistics — all live-updating on data edits and undoable in one step.
- **Statistics & Reporting:** Run hypothesis tests and regression, check model assumptions with residual plots, and export an analysis notebook as Markdown.
- **Learning Built In:** Sample projects, interactive tutorials with a live Guide Bar, and a searchable native Handbook (`⌘?`) with command, function, and fit-model references.
- **Python Scripting:** Out-of-process JSON-RPC 2.0 Python 3 bridge (`davis` module with optional NumPy), interactive Console, and script notes where each run is a single Undo step.
- **Legacy Import:** Imports SciDAVis `.sciprj` and `.sciprj.gz` projects with a summary report of any unimported styling.

## Build from source

Use macOS 15 or later and Apple's Command Line Tools or Xcode with Swift 6.2 or later. Davis is a Swift package with no third-party Swift dependencies. Python 3.9 or later is optional for scripting.

```bash
# Build
swift build

# Run the full test suite (use Scripts/test.sh on Command Line Tools machines)
Scripts/test.sh

# Build build/Davis.app
Scripts/bundle.sh

# Build, sign, and package build/Davis-2.0.0.dmg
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

Davis is licensed under the [GNU General Public License, version 2 or later](LICENSE) (`GPL-2.0-or-later`).

Thanks to the [SciDAVis contributors](https://github.com/highperformancecoder/scidavis) for the original application. The upstream reference materials in [`reference/`](reference/README.md) are not bundled with Davis and retain their original licenses, including GPL-2.0-or-later for SciDAVis code and GFDL-1.1-or-later for its handbook.

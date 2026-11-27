# AGENTS.md — rules for anyone (human or model) working in this repository

This repository is the redesign of SciDAVis as a native macOS app, working name **Davis**.
Read `docs/plan/README.md` first; it says which document to read for which job.

## Facts about this machine (verified — do not "fix" them)

- Only the Xcode **Command Line Tools** are installed. There is no Xcode and no `xcodebuild`.
  Never create an `.xcodeproj`, asset catalog or storyboard. Never try to install Xcode.
- The project is a Swift package. Swift 6.2, language mode 5, deployment target macOS 15.
- Bare `swift test` fails ("no such module 'Testing'"). **Always use `Scripts/test.sh`.**
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`), not XCTest.
- Python for helper scripts: `/opt/homebrew/bin/python3`; `uv` is available for one-off tools.

## Commands

| Task | Command |
|---|---|
| Build | `swift build` |
| All tests | `Scripts/test.sh` |
| One test target | `Scripts/test.sh --filter DavisNumericsTests` |
| Build the app bundle | `Scripts/bundle.sh` (→ `build/Davis.app`) |
| UI snapshots (PNG, light + dark) | `Scripts/snap.sh` (→ `build/snapshots/`) |
| Command-line tool | `swift run DavisTool --help` |
| Operation manual PDF (after editing `docs/manual/`) | `Scripts/manual.sh` |

## Rules

1. **No third-party packages.** No network access in the app.
2. Module dependencies go one way: Numerics ← Formula ← Core ← IO ← Plot ← UI ← App
   (`docs/03-architecture.md` §2). Numerics, Formula, Core and IO never import SwiftUI, AppKit or
   CoreGraphics.
3. Never edit `reference/` or the reference values in tests, and never loosen a tolerance to make
   a test pass. If a reference value looks wrong, stop and write it in `docs/plan/STATUS.md`.
4. Interfaces in `docs/03-architecture.md` are fixed. You may add; if you must change one, record
   it under "Deviations" in `docs/plan/STATUS.md` with the reason.
5. UI: no size, colour or font literal outside `DS`; follow `docs/02-ui-design.md` and check
   every snapshot against its §20 checklist.
6. Files under 400 lines. No force unwraps or `try!` outside tests. No `print` in libraries.
7. Run `swift build` and the relevant tests after every change; a milestone is done only when
   its acceptance checks pass. Commit after each milestone.
8. If a check still fails after three real attempts, stop. Write what you tried and the exact
   error under "Blocked" in `docs/plan/STATUS.md`. Do not work around it by weakening the check.

## Where things are

| Path | What |
|---|---|
| `docs/00-prototype-analysis.md` | What SciDAVis 2.8 is and what is wrong with it |
| `docs/01-product-design.md` | Scope, principles, vocabulary |
| `docs/02-ui-design.md` | The UI specification |
| `docs/03-architecture.md` | Modules, data model, algorithms, file formats, interfaces |
| `docs/04-instruction-and-samples.md` | Welcome, tutorials, samples, handbook |
| `docs/plan/` | The four implementation parts and `STATUS.md` |
| `docs/mockups/` | Drawings of the main screens |
| `reference/` | Evidence from the prototype, reference numbers, the build spike. Read-only |

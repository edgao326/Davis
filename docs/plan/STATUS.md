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
| 1 | M5 Core model and edits | done | c91db11 | Codable model round trip and tree, table, column, matrix, figure and plot-factory edits pass happy-path and failure tests. |
| 1 | M6 Session, undo, live analyses | done | 756e59f | Session undo/coalescing, live formulas, cycle failure, fit derivation, analysis outputs and deleted-input failure tests pass. |
| 1 | M7 Files | in progress | dcd9adb | Project package round trip, version refusal, missing-data warning, text import/export and LaTeX export tests pass. |
| 1 | M8 Command-line tool | in progress | dcd9adb | Demo output matches the required text; import/info/bench subcommands are implemented. |

(Add a row per milestone as you go. State: not started · in progress · done · blocked.)

## Deviations

Changes to anything fixed in `docs/` — what, where, why.

The architecture says “47 legacy” formula functions, but `reference/legacy/formula-functions.md` and the architecture list itself contain 46 names. All 46 are implemented.

## Blocked

Checks that still fail after three attempts — what was tried, exact error text.

_None._

## Open questions for the owner

_None._

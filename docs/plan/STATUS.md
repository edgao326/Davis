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
| 1 | M5 Core model and edits | done | (this round) | Rework: RGBA "#RRGGBBAA" hex codec, FigureTheme per UI §9 (4 themes + 6 size presets), Figure 432x324/open-frame defaults, applyTheme/setFigureSize, PlotFactory role rules + mappingDescription, WorkspaceState Codable. |
| 1 | M6 Session, undo, live analyses | done | (this round) | Rework: ProjectSession class (snapshot undo, coalescing via injected clock, undoLimit), derivation edits (add/update/remove/freeze), DerivationEngine staleness + topological order + per-member cycle failure "These formulas refer to each other." + failure keeps output, DataRange masking, all §6 analyses + ResultCards. |
| 1 | M7 Files | done | (this round) | Rework: ProjectCodec package layout (manifest/project/workspace/data files; columns/matrices encode {kind,file,count} refs via userInfo box; version refusal; missing data -> empty column + warning). TextImporter all §9.2 rules; TextExporter CSV/TSV; LatexTable. |
| 1 | M8 Command-line tool | done | (this round) | demo output equals §3 exactly; import/info verified (81 rows x 2 cols on D_exp CSV); bench below. |

(Add a row per milestone as you go. State: not started · in progress · done · blocked.)

## Deviations

Changes to anything fixed in `docs/` — what, where, why.

The architecture says “47 legacy” formula functions, but `reference/legacy/formula-functions.md` and the architecture list itself contain 46 names. All 46 are implemented.

ProjectCodec shape: `[UUID: T]` dictionaries encode as flat alternating `[key, value, ...]` arrays in project.json (Swift synthesis); the codec replaces `values` inside that shape rather than re-keying to objects — the package layout and `{kind,file,count}` references are as specified.

Interpolate/integrate `from`/`to`/`points` produce a uniform grid (architecture §6); the golden interpolation `query_x` values are checked through a 0.01-step grid that contains them.

## Bench (DavisTool bench, release, arm64)

| operation | budget | measured |
|---|---|---|
| Formula recompute, 1,000,000 rows | 0.50s | 0.282s |
| Nonlinear fit, 100,000 points, 4 parameters | 0.50s | 0.051s |
| FFT, 1,048,576 points | 0.20s | 0.038s |
| Paste 100,000 x 10 cells | 1.00s | 0.026s |
| Encode+decode, 50 tables x 10,000 rows | 1.00s | 0.008s |

## Blocked

Checks that still fail after three attempts — what was tried, exact error text.

_None._

## Open questions for the owner

_None._

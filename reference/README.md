# Reference material (read-only)

Evidence and reference data behind the design. Nothing here is shipped in the app, and nothing
here should be edited by an implementer.

## Where it comes from

| Folder | Content | Source |
|---|---|---|
| `legacy/ui-strings.json` | All 2,557 user-visible strings of SciDAVis 2.8 in 109 contexts (class names), each with source file and line | **The dmg**: `Contents/MacOS/translations/scidavis_de.ts` |
| `legacy/ui-strings-by-dialog.txt` | The same, one block per dialog, compact | derived |
| `legacy/main-window-strings.txt` | Main-window strings in source order: menus, actions, shortcuts, messages | derived |
| `legacy/main-window-methods.txt` | 417 method names of the main window class | **The dmg**: exported symbols of `Contents/MacOS/scidavis` |
| `legacy/classes.txt` | 222 application classes with member counts | **The dmg**: exported symbols |
| `legacy/formula-functions.md` | The 46 formula functions and the conditional operator, with the legacy descriptions | **The dmg**: translation sources |
| `legacy/fit-models.md` | Built-in fit formulas and options | **The dmg**: strings of the executable + translation sources |
| `legacy/settings-keys.txt` | Preference keys the legacy app stores | **The dmg**: strings of the executable |
| `legacy/menus-*.menudat` | Exact legacy menu trees (no window / graph active) | Upstream repository, `test/menuData/` |
| `legacy/scidavisrc.py`, `scidavisUtil.py` | Legacy Python start-up scripts (show the scripting API) | Upstream repository |
| `handbook-src/` | The legacy handbook sources (LaTeX and DocBook) | Upstream repository, `doc/` |
| `samples/` | Three tutorial projects and one test project (`.sciprj`) | Upstream repository, `doc/tutorial/`, `test/` |
| `screenshots/`, `tutorial-screenshots/` | Legacy UI pictures from the handbook | Upstream repository, `doc/pics/`, `doc/tutorial/` |
| `numerics/numeric-goldens.json` | Reference values for every numeric routine | Computed here by `numerics/make_goldens.py` with NumPy and SciPy |
| `numerics/colormaps.json` | Colour-map stops | Computed here by `numerics/make_colormaps.py` from matplotlib |
| `spike/` | The throwaway project that proved the build approach on this Mac, with two snapshots | Built here |

**The dmg** is `scidavis-2.8-mac-dist.dmg` in the repository root
(SHA-256 `921b597237a97b3a734cb9b50aaa233822856c4fa90e42f90a7b25e8beaa6b23`); its executable
`scidavis.app/Contents/MacOS/scidavis` has SHA-256
`70eb9d54af59329e58efc4f02623c73085e261d045d9b2a592e1459c9d752de9`.
**Upstream** is `https://github.com/highperformancecoder/scidavis` (branch `master`), the
repository the executable itself names in its update check.

## Licences

- SciDAVis is licensed under the GNU GPL, version 2 or later; its handbook under the GNU Free
  Documentation License. The files under `legacy/`, `handbook-src/`, `samples/`, `screenshots/`
  and `tutorial-screenshots/` are upstream material or derived from the shipped application and
  remain under those terms. They are here for study.
- The new application copies no legacy code, text or data files. Its handbook is newly written
  and its samples are generated from the definitions in `docs/04-instruction-and-samples.md`.
  The three small tutorial datasets (7, 13 and 9 pairs of numbers) are re-typed values.
- `numerics/` and `spike/` are original to this project.

## Regenerating the reference numbers

```
cd reference/numerics
uv run --with numpy --with scipy python make_goldens.py
uv run --with matplotlib python make_colormaps.py
```

The outputs must not change unless a definition in `make_goldens.py` is deliberately changed —
in which case every dependent test and document changes with it.

## Limits of the inspection

No disassembler was available and the prototype could not be run on this Mac (Intel-only binary,
no Rosetta). Conclusions about behaviour rest on symbols, strings, resources and the upstream
handbook, not on reading code or watching the app. Numeric conventions of the new app are
therefore defined in `make_goldens.py` and are not claimed to reproduce the prototype's results
digit for digit.

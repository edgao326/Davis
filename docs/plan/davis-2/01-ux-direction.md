# Davis 2.0 · One workspace, one function bar

Keep the data and figures central. A student can go **Data → Explore → Analyze → Plot → Report**
without losing their place. These are entry points, not a wizard or modes: they can start with a
plot, return to their table, or adjust the analysis from a report block. Each project stays in its
own window. Keep the project sidebar, editor tabs/split, inspector, status bar and native menus.

## Main window

```text
┌──────────────────────────── Cooling experiment.davis ──────────────────────────┐
│ [Data ▾] [Explore ▾] [Analyze ▾] [Plot ▾] [Report ▾]       [Quick Actions] [▤] │
├──────────────┬──────────────────────────────────────┬─────────────────────────┤
│ Project      │ Cooling data | Temperature vs time  │ Analysis                │
│  Cooling data│                                      │ Fit a relationship      │
│  Temperature │  Active table or figure              │ X: Time (s)             │
│    vs time   │                                      │ Y: Temperature (°C)     │
│  Notebook    │  Selection stays in view             │ [Change inputs]         │
│              │                                      │ [Run analysis]          │
├──────────────┴──────────────────────────────────────┴─────────────────────────┤
│ Selected: Time, Temperature                              27 rows · 2 masked   │
└───────────────────────────────────────────────────────────────────────────────┘
```

Use one native toolbar row with these **visible text labels** and stable order. Each opens a
short list of tasks with a sentence of context where needed; keep uncommon tools behind a
logical subgroup or searchable Quick Actions (⌘K). At the minimum window width, move lower
frequency actions into a labeled More overflow if needed; never send users to a second toolbar.
Opening a menu alone never changes document, selection or tool. Below is the first-release
mapping; only show real actions, not placeholders for deferred features.

| Function | Student question | Top actions |
|---|---|---|
| **Data** | How do I get my data ready? | Import, New Table, Paste, Prepare Data (types, roles, missing values and masking); advanced table/matrix commands remain in the menus. |
| **Explore** | What is in my data? | Summarize, Summarize by Group, Count Values, Check a Relationship; context suggests histogram/box or scatter before a test when applicable. |
| **Analyze** | What can I conclude? | Compare with a Value, Compare Two Groups, Compare Three or More Groups, Test an Association, Fit a Relationship, Process a Signal. Ask whether groups are independent or paired before suggesting a test. |
| **Plot** | How do I show it? | Create Graph, add series on a figure, add uncertainty, visualize distributions/diagnostics. Show X/Y/group/error assignments before creating. |
| **Report** | How do I share it? | Open Notebook, add the current result/figure, export notebook or active table/figure. |

Native menus, context menus and Quick Actions still dispatch through `CommandRegistry`. Showing
an action in two places must not create two implementations. Remove the separate primary
Statistics toolbar, route its tasks to Explore/Analyze, and keep the Statistics menu and shortcut
IDs. Quick fits may run with the existing defaults from explicit quick-fit commands, but the
question-led Analyze path opens the same inspector with setup visible first. Put direct figure
tools in the figure canvas context (and keep keyboard/menu access), not across the project
function bar. Keep Save in the native File menu/shortcut and the document title's Edited state.

With no compatible selection, show the empty state or a precise reason (e.g. “Choose two numeric
columns for paired measurements”). Use current table rows or the selected series as initial
inputs, not permanent implicit bindings. After the student starts a draft, pin its project item,
columns and range by ID; switching tabs does not silently change them. A result/plot/Notebook block
can return directly to its exact source. Allow intentional **Use Current Selection** and preserve
the draft through navigation; replacing a dirty draft needs inline confirmation. On a narrow
workspace, the inspector can collapse and reopen with keyboard access without losing a draft.

## Analysis inspector

Evolve the existing Analysis tab into the common host for tables and figures. Reuse Input →
Method → Output/Result rather than creating a new panel for each test. There is no new modal
analysis dialog; keep system open/save and existing task-edge import/export sheets.

```text
┌────────── Analysis ──────────────┐
│ Compare two groups               │
│ Input         [Change inputs]    │
│   Lab data · treatment/control   │
│   18 + 20 usable · 2 excluded    │
│ Method        Welch t-test  ▾    │
│   Groups      Independent   ▾    │
│   [Why this test?] [Assumptions] │
│   ▸ Advanced (confidence, tail) │
│ Result        Live · up to date  │
│   Estimated difference: 2.1 °C  │
│   95% CI: 0.6 to 3.6 °C         │
│   [What this means] ▸ Details   │
│   [View plot]  [Add to notebook] │
├──────────────────────────────────┤
│ ☑ Update when data changes       │
│                       [Run]      │
└──────────────────────────────────┘
```

- **Before running:** state the question, required inputs and null hypothesis where relevant.
  Preflight inputs and show the row policy: skip masked/non-finite used numeric values, omit
  incomplete pairs together by original row, and show exclusions. Do not guess group ordering,
  pairing, or which tail the student intended. Default to two-sided, 95% confidence where applicable.
- **Checking assumptions:** separate what Davis can check (sample counts, degenerate variance,
  ill-conditioned fits, expected cell counts) from what the student must confirm (independence,
  sampling and pairing design). Show diagnostic views rather than claiming that an assumption
  was proved by a test. Blocking conditions disable Run with a remedy; warnings stay next to the
  output and export with it. Never quietly switch the method.
- **After running:** lead with the estimate and its uncertainty when defined, then test statistic,
  degrees of freedom, exact p-value (or documented display limit), effect size and sample sizes.
  For example: “The estimated mean difference is 2.1 °C. Under the assumptions of this test, the
  95% interval for the difference is 0.6 to 3.6 °C.” Explain that a p-value is not the probability
  that the null is true, non-significance is not equivalence, and association is not causation.
  Never use a red/green verdict or let prose replace numeric results.
- **Preview, live and freeze:** previews don't edit raw data or publish results; no save or undo
  until Run. Run commits a derivation with a stable identity, output and result, undoable together.
  Keep existing live-by-default behavior, show preview/running/live/paused/failed states in
  text, and preserve old output on failure but label it stale. Include mask/range edits in
  invalidation; don't append a new notebook entry on every recompute. Freeze captures values and
  provenance; don't relabel a stale result as current.

## Notebook and the teaching loop

Open **Notebook** as a project editor tab, not a separate window. Add a short title, method notes
and interpretation alongside selected result and figure blocks. Each linked block says where
its values come from, when last computed, and whether live, paused, frozen, or unavailable;
student prose never changes automatically. Support reorder/remove/undo and explicit freeze.
Retain existing result history, copy formats, console and logging; use “Open Notebook” and
source links so history and reporting don't become two competing navigation systems.
Export a Markdown report with figure assets from one revision (or refuse stale/unavailable
links with an actionable list); keep figure PDF/SVG/PNG export separately. Include methods,
units, missing/excluded counts, warnings and settings with the numbers, not just the conclusion.
Don't overwrite a student's explanation when the source data updates.

A bundled lab example should take a novice through CSV/paste, confirming units and exclusion
counts, either comparing groups or fitting a trend, creating a suitable figure, and exporting
a report. Place small “Why?” explanations at the point of choice; link to the existing handbook
for depth. Pilot the flow on a second, unseen dataset: complete it without switching project
windows, relying on a hidden menu, re-selecting unchanged inputs, or copying numbers by hand.
Record prompt/help needed and where the student got stuck; don't claim a student trial until run.

## Changes to the existing UI spec

This plan supersedes the **2.0** layout/navigation decisions in
[UI design](../../02-ui-design.md) §4 (task labels/order, no primary figure tool segments),
§8.3 (local figure tools), §12 (question-led analysis, shared inspector, result explanation) and
§14 (project notebook alongside existing diagnostic history). §3, accessibility, task-edge
sheets, figure styling and the design system otherwise carry forward. At implementation record
fixed-interface deviations in [Status](../STATUS.md). Use `DS` for all size/colour/font values,
respect focus order, VoiceOver, native key equivalents and visible disabled reasons. Verify in
light/dark at normal size and 960 × 600, including draft, warning, result, notebook and narrow
overflow states, against §20. Wireframes are interaction direction, not rendered snapshots.

Next: [build pieces](02-build-pieces.md).

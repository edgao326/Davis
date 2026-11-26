---
title: Formulas
summary: Fill a column from the row number, other columns, and functions.
keywords: formula, expression, column, live, col, row, calculate
---

Select a column, type an expression in the formula bar above the grid, and press Return. Davis fills every row and keeps the column current when its inputs change.

```
sin(col("x")) / col("x")
```

- `i` is the row number, starting at 1.
- Refer to another column by name with `col("x")`.
- Errors and cycles are shown in the formula bar. Existing values stay until the formula works.

[Start Plotting a function](davis://tutorial/plot-function) [Open the Function Plots sample](davis://sample/function-plots)

See [Writing formulas](formulas-writing) and [Function reference](reference-functions).

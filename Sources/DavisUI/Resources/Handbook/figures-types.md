---
title: Plot types
summary: When to use basic, statistical, diagnostic and matrix plots.
keywords: plot types, line, scatter, spline, steps, area, bar, column, histogram, box, Q-Q, residuals, pie, vector, heatmap, contour
---

- **Lines and points**: Line, Scatter, Line + Symbol, Spline, Steps, Drop Lines, Area.
- **Bars and statistics**: Columns, Bars, Histogram, Box, Pie.
- **Vectors and functions**: Vectors and Function curves.
- **Matrices**: Heatmap and Contour.

Histograms choose a bin width automatically. To compare distributions with the same bins, select a histogram, go to **Format ▸ Series ▸ Histogram Bins**, turn off **Automatic bins**, then enter a start, end and positive width and click **Apply Bins**. Box plots show quartiles, whiskers, the mean, and outliers.

From a table or a figure with a completed fit, open **Plot ▸ Create Graph… ▸ Statistical & Diagnostic Plots…** to check the mapping before creating a plot. If you start from a fit figure, Davis opens the residual mapping directly.

- **Grouped Box Plot**: Compare a numeric measurement across categories in another column. Group labels follow their first usable row, and both columns must be present and unmasked in that row.
- **Normal Q–Q Plot**: Compare sorted measurements with the expected quantiles of a standard normal distribution. A roughly straight pattern is consistent with normality; it does not prove the assumption.
- **Residual Plot**: Plot observed minus fitted values against the fit's input X values. The dashed zero line helps you look for patterns such as curvature or changing spread. The plot follows the fit without needing a residual column in the results table.

[Open the Statistics sample](davis://sample/statistics) [Open the Matrix sample](davis://sample/matrix-contour)

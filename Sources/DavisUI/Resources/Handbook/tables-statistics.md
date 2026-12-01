---
title: Statistics
summary: Summarize and compare numeric columns using the Statistics menu.
keywords: statistics, frequency count, bins, distribution, mean, standard deviation, quartiles, percentile, correlation, Pearson, Spearman
---

Select one or more numeric column headers, then open **Statistics** in the menu bar, the table toolbar, or the column header's context menu.

- **Column Statistics** summarizes each selected numeric column; **Row Statistics** summarizes each row across those columns. Both report count, mean, sample standard deviation, variance, sum, minimum and maximum. Column Statistics also lists standard error and median.
- **Quartiles** reports the minimum, first quartile, median, third quartile, maximum, and interquartile range (Q3 − Q1). It interpolates linearly between sorted values.
- **Pearson Correlation** measures linear association; **Spearman Correlation** measures rank association, averaging ranks for ties. Select two numeric columns. Only rows with two usable values count; a constant column or fewer than two pairs leaves the coefficient blank.
- **Frequency Count** bins one selected numeric column. The table shows bin starts, counts, running totals, and running percentages. Clear **Automatic** in the Analysis inspector to set your own bins.

These tools skip empty, masked and non-finite values. Output tables update when source data changes.

The status bar also shows quick statistics for the current selection.

[Open the Statistics sample](davis://sample/statistics)

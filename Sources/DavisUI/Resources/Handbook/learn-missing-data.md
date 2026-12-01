---
title: Missing and excluded data
summary: How Davis counts and reports values it leaves out.
keywords: missing, NA, blank, empty cell, excluded, outlier, mask, rows used, n
---

## Missing values

An empty cell, or `NA`, `NaN` or `-` in an imported file, is missing. Davis leaves missing values out of calculations and fits, and every result reports the number used and the number missing. Do not type 0 for a reading you did not take: 0 is a measurement.

## Excluding a value on purpose

If you know a reading is wrong, for example the thermometer slipped, mask it instead of deleting it: select the cells and choose Table ▸ Mask, or use **Data ▸ Prepare Data…** to mask every value outside a range. Prepare Data shows how many rows a rule will exclude before you apply it, and Undo removes it. The value stays visible but is left out of analyses, and results count it as excluded. Write down why in your report.

[Data ▸ Prepare Data…](davis://command/table.prepare)

## Outliers

An unusual value is not automatically a mistake. Check your notes from the experiment. If there is no reason to remove it, report the result with it, and if it matters, with and without it.

## Where the counts appear

- **Explore ▸ Summarize** shows the count and the missing count for each column.
- Each result in the bottom panel lists the rows used and left out.
- Exported results include the same counts, so a reader can see them.

[Explore ▸ Summarize](davis://command/table.statisticsColumns)

See [Estimates and uncertainty](learn-uncertainty).

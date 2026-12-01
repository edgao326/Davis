---
title: Writing a supported conclusion
summary: What a reader needs to check your conclusion, and how to export it.
keywords: report, conclusion, notebook, export, results, method, internal assessment, write-up, freeze
---

A conclusion is supported when a reader can see what you measured, how you analysed it, what you found with its uncertainty, and what you checked.

## What to include

- **Method**: the analysis or model, and any weighting.
- **Data**: how many values were used, how many were missing or excluded, and why.
- **Result**: each estimate with its uncertainty and units, rounded to match.
- **Check**: what the residuals or the data plot showed.
- **Conclusion**: what the result means for your question, in plain words, and its limits.

## Example

> **Example** The 20 readings used (one missing at 330 s) fit an exponential decay weighted by dT = 0.5 °C, with time constant τ = 412 ± 9 s and room temperature 21.6 ± 0.4 °C. The residuals scatter evenly around zero. The readings are consistent with Newton's law of cooling for this beaker.

## Words to avoid

- "Proves": data support or contradict a model; they do not prove it.
- "No difference" from a large p-value: say the data did not show a clear difference, and give the interval.
- "Causes" from a correlation: say "is associated with". See [Relationships and causes](learn-relationships).

## Results stay linked

A result in Davis is live: change a value in the table and it updates. Add results and figures to the Notebook with **Report ▸ Add to Notebook**; a linked block updates with them and can take you back to its data. When the numbers in your report are final, choose **Freeze** on a block so it keeps a fixed copy. **Report ▸ Export Notebook…** writes a Markdown report with its figures and carries the method, settings and counts with the numbers. Davis does not export a block whose analysis is out of date, so a report never shows numbers the data no longer give. **Report ▸ Export Results…** saves the results alone.

[Report ▸ Add to Notebook](davis://command/report.addToNotebook) [Report ▸ Export Notebook…](davis://command/file.exportNotebook) [Report ▸ Export Results…](davis://command/file.exportResults)

See [Estimates and uncertainty](learn-uncertainty).

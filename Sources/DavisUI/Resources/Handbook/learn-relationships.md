---
title: Relationships and causes
summary: What a correlation or a fit can and cannot tell you.
keywords: correlation, causation, association, confounding, Pearson, Spearman, scatter, relationship
---

## Look first

Plot the two measurements as a scatter plot before computing anything. A curve, clusters or one far point can all give a misleading single number.

## Correlation

**Pearson's r** measures how closely points follow a straight line, from −1 to 1. Spearman's ρ measures how closely they follow a ranking, so it also suits curved but steadily rising data. Both come with a confidence interval; quote it.

[Statistics ▸ Pearson Correlation](davis://command/statistics.pearson)

## Association is not causation

Two measurements that rise together may both be driven by a third, such as temperature, time of day or who did the measuring. Only a controlled experiment, where you change one variable and hold the others fixed, supports a claim that one causes the other. In a report, write "is associated with" unless your method controlled the other variables.

## Categories

For two category columns, such as hand used and whether the reaction was under 250 ms, the question is whether the categories are associated. Davis counts the combinations in a table and reports the test with the counts, so small cells are visible.

See [Choosing an analysis](learn-choosing).

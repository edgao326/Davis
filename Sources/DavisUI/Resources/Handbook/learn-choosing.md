---
title: Choosing an analysis
summary: Start from the question; Davis suggests the method and says why.
keywords: choose test, which test, question, t-test, ANOVA, chi-square, regression, correlation, compare groups, summarize
---

Every analysis in the **Explore** and **Analyze** menus starts from a question. Pick the question, choose the columns, and Davis suggests a method with a short reason. You can change the method; the reason updates to match.

| Your question | Data you need | Typical method |
|---|---|---|
| What are the typical values and how much do they vary? | One number column | Mean, standard deviation, median and quartiles |
| How do typical values differ by group? | A number column and a group column | Summary for each group |
| How often does each value occur? | One column | Frequency count or histogram |
| How do two measurements vary together? | Two number columns | Scatter plot, then a fit or a correlation |
| How does the typical value compare with a reference value? | One number column and the value | One-sample t interval |
| How large is the difference between two groups? | A number column and a two-level group column | Welch's two-sample t interval |
| Is there evidence of a difference among groups? | A number column and a group column | One-way ANOVA |
| Is one category associated with another? | Two category columns | Chi-square test of a contingency table |

Each question is a command: **Explore ▸ Summarize** and **Summarize by Group…**, and **Analyze ▸ Compare with a Value…**, **Compare Two Groups…**, **Compare Groups…** and **Test Association…**.

[Explore ▸ Summarize by Group…](davis://command/study.summarizeByGroup) [Analyze ▸ Compare Two Groups…](davis://command/study.compareTwoGroups) [Analyze ▸ Compare Groups…](davis://command/study.compareGroups) [Analyze ▸ Test Association…](davis://command/study.testAssociation)

## Why a question first

The same pair of columns can answer different questions. Reaction times with each hand can be summarised by hand, compared between hands, or plotted against trial number. Naming the question first makes the result answer it.

## Two groups or paired

If each person was measured twice, once with each hand, the measurements are paired: analyse the differences. If different people used each hand, the groups are independent. Davis cannot tell this from the table; you know how the data were collected.

## When a method does not fit the data

Before an analysis runs, Davis lists the rows it will use, the rows it will leave out and anything that may make the method a poor choice, such as very few values in a group. These are notes to think about, not verdicts. See [Estimates and uncertainty](learn-uncertainty).

## Relationships

For two measurements, look at the scatter plot first. A [fit](analysis-fit-builtin) describes how one changes with the other and gives parameters with uncertainties; a [correlation](tables-statistics) gives one number for how closely they follow a line or a ranking. See [Relationships and causes](learn-relationships).

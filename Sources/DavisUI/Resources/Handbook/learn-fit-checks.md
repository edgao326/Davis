---
title: Checking a fit
summary: Choose a model from the science, weight it by the uncertainty, and read the residuals.
keywords: fit, residuals, weighting, chi-square, reduced chi-square, R squared, model, extrapolation, diagnostics, linearisation
---

## Choose the model first

Pick the model your theory predicts: a straight line for a spring that obeys Hooke's law, an exponential decay for cooling. Trying models until one looks good finds patterns in the noise. See [Built-in fit models](reference-fit-models).

## Weight by the uncertainty

Set the uncertainty column's role to **yErr**, then choose **Y error bars** under **Weighting**. Each point receives weight 1/σ², where σ is its measurement uncertainty. Reduced χ² compares the scatter with the uncertainties you stated. See [Built-in fits](analysis-fit-builtin).

## Read the parameters

In the Analysis inspector, read the parameter and its standard error when available. Quote both, rounded to match: τ = 412 ± 9 s, not τ = 411.8347 s. A large standard error tells you the data do not pin down the parameter precisely. The inspector shows confidence intervals only for an unweighted line with two free coefficients and estimated residual variance.

## Read the residuals

A residual is a reading minus the fitted value. The Analysis inspector previews **Residuals vs X**; to make a figure, choose **Plot ▸ Create Graph… ▸ Statistical & Diagnostic Plots… ▸ Residual Plot**. Check how the points sit around zero:

- Scattered evenly around zero: the model describes the data within the noise.
- A curve or a trend: the model misses something, even if R² is close to 1.
- One large residual: look at that reading in your notes.

## Goodness of fit

- **R²** is the fraction of the variation the model explains. A high R² does not show the model is right; a curved pattern in the residuals can still be there.
- **Reduced χ²** near 1 means the scatter matches the stated uncertainties. Much larger: the uncertainties are too small or the model is wrong. Much smaller: the uncertainties are probably overestimated.

## Stay inside the data

A fit describes the range you measured. Predicting far outside it assumes the model still holds there.

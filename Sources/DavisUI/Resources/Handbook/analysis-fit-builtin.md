---
title: Fitting a built-in model
summary: Fit linear, polynomial, exponential, and peak models.
keywords: fit, gauss, gaussian, lorentz, linear, polynomial, exponential, boltzmann, chi2, r2, weighting
---

Select a series and open the **Analysis** tab, or choose a model from **Analysis ▸ Quick Fit**.

Davis guesses starting values and fits with the Levenberg–Marquardt method.

## Reading the result

- **Parameter ± error**: the standard error of each parameter.
- **χ²/dof**: near 1 means the curve fits within the stated errors. Much larger than 1 means the model is wrong or the errors are too small.
- **R²**: near 1 means the model explains most of the variation.

Turn on weighting by a Y Error column when points have different uncertainties.

[Start Fitting a curve](davis://tutorial/fit-curve) [Open the Fit with Error Bars sample](davis://sample/fit-error-bars)

See [Fit models](reference-fit-models) for every formula.

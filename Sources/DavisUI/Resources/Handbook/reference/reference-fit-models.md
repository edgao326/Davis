---
title: Fit models
summary: Built-in regression and nonlinear fit models with formulas and parameters.
keywords: fit, models, linear, polynomial, exponential, decay, boltzmann, gaussian, lorentz, multipeak
---

Built-in models compute automatic initial parameter guesses before running Levenberg–Marquardt optimization. See [Fitting a built-in model](analysis-fit-builtin).

| Model | Formula | Parameters |
|---|---|---|
| Linear | `A*x+B` | `A, B` |
| Polynomial (order 2) | `a0+a1*x+a2*x^2` | `a0, a1, a2` |
| Exponential growth | `y0+A*exp(x/t)` | `y0, A, t` |
| Exponential decay (1st order) | `y0+A*exp(-x/t)` | `y0, A, t` |
| Exponential decay (2nd order) | `y0+A1*exp(-x/t1)+A2*exp(-x/t2)` | `y0, A1, t1, A2, t2` |
| Exponential decay (3rd order) | `y0+A1*exp(-x/t1)+A2*exp(-x/t2)+A3*exp(-x/t3)` | `y0, A1, t1, A2, t2, A3, t3` |
| Boltzmann sigmoidal | `(A1-A2)/(1+exp((x-x0)/dx))+A2` | `A1, A2, x0, dx` |
| Gaussian (area) | `y0+A*sqrt(2/PI)/w*exp(-2*((x-xc)/w)^2)` | `y0, A, xc, w` |
| Gaussian (amplitude) | `y0+A*exp(-(x-xc)^2/(2*w^2))` | `y0, A, xc, w` |
| Lorentzian | `y0+2*A/PI*w/(4*(x-xc)^2+w^2)` | `y0, A, xc, w` |
| Multi-peak Gaussian (2 peaks) | `y0+A1*sqrt(2/PI)/w1*exp(-2*((x-xc1)/w1)^2)+A2*sqrt(2/PI)/w2*exp(-2*((x-xc2)/w2)^2)` | `y0, A1, xc1, w1, A2, xc2, w2` |
| Multi-peak Lorentzian (2 peaks) | `y0+2*A1/PI*w1/(4*(x-xc1)^2+w1^2)+2*A2/PI*w2/(4*(x-xc2)^2+w2^2)` | `y0, A1, xc1, w1, A2, xc2, w2` |

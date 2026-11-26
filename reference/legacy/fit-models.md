# Built-in fit models of the legacy app (formula strings found in the executable)

| Model | Formula | Parameters |
|---|---|---|
| Linear | `A*x+B` (reported as slope, y-intercept) | A (slope), B (y-intercept) |
| Polynomial (order 1-9) | `a0+a1*x+a2*x^2+...` | a0..aN |
| Exponential growth | `y0+A*exp(x/t)` | y0 (offset), A (amplitude), t (lifetime) |
| Exponential decay 1 | `y0+A*exp(-x/t)` | y0 (offset), A (amplitude), t (e-folding time) |
| Exponential decay 2 | `y0+A1*exp(-x/t1)+A2*exp(-x/t2)` | y0, A1, t1, A2, t2 |
| Exponential decay 3 | `y0+A1*exp(-x/t1)+A2*exp(-x/t2)+A3*exp(-x/t3)` | y0, A1, t1, A2, t2, A3, t3 |
| Boltzmann (sigmoidal) | `(A1-A2)/(1+exp((x-x0)/dx))+A2` | A1 (init value), A2 (final value), x0 (center), dx (time constant) |
| Gauss | `y0+A*sqrt(2/PI)/w*exp(-2*((x-xc)/w)^2)` | y0 (offset), A (area), xc (center), w (width) |
| GaussAmp | `y0+A*exp(-(x-xc)^2/(2*w^2))` | y0 (offset), A (height), xc (center), w (width) |
| Lorentz | `y0+2*A/PI*w/(4*(x-xc)^2+w^2)` | y0 (offset), A (area), xc (center), w (width) |
| Multi-peak Gauss / Lorentz | sum of N peaks + y0 | per peak: A (area), xc (center), w (width); y0 |
| User-defined | any expression in `x` with named parameters | user list |

Algorithms offered: Scaled Levenberg-Marquardt, Unscaled Levenberg-Marquardt, Nelder-Mead Simplex.
Y error source: Errors Unknown, Associated (error-bar column), Statistical (Poisson), Arbitrary Dataset.
Options: tolerance, iterations, from x / to x, "Scale Errors with sqrt(Chi^2/doF)", generated curve as
"Uniform X Function" with N points or "Same X as Fitting Data", "2 points for linear fits",
write parameters to result log, paste parameters to plot, parameters table, covariance matrix.

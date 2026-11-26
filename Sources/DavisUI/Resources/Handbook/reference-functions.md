---
title: Function reference
summary: Every built-in function available in column, matrix, and curve formulas.
keywords: functions, formula, sin, cos, exp, log, bessel, gamma, erf, col, cell
---

Use these functions in table column formulas, matrix formulas, function plots, and custom fit expressions. See [Writing formulas](formulas-writing) for column variables and operators.

## Basic

| Signature | Description | Example |
|---|---|---|
| `abs(x)` | Returns the magnitude of x. | `abs(-3.5)` |
| `mod(x,y)` | Returns the remainder of x divided by y with truncation toward zero. | `mod(7,3)` |
| `pow(x,y)` | Raises x to the power y. | `pow(2,10)` |
| `sign(x)` | Returns -1, 0, or 1 according to the sign of x. | `sign(-2)` |
| `sqrt(x)` | Returns the square root of x. | `sqrt(16)` |

## Trigonometric

| Signature | Description | Example |
|---|---|---|
| `acos(x)` | Returns the inverse cosine of x in radians. | `acos(1)` |
| `acosh(x)` | Returns the inverse hyperbolic cosine of x. | `acosh(1)` |
| `asin(x)` | Returns the inverse sine of x in radians. | `asin(1)` |
| `asinh(x)` | Returns the inverse hyperbolic sine of x. | `asinh(0)` |
| `atan(x)` | Returns the inverse tangent of x in radians. | `atan(1)` |
| `atanh(x)` | Returns the inverse hyperbolic tangent of x. | `atanh(0)` |
| `cos(x)` | Returns the cosine of x radians. | `cos(0)` |
| `cosh(x)` | Returns the hyperbolic cosine of x. | `cosh(0)` |
| `sin(x)` | Returns the sine of x radians. | `sin(pi/2)` |
| `sinh(x)` | Returns the hyperbolic sine of x. | `sinh(0)` |
| `tan(x)` | Returns the tangent of x radians. | `tan(pi/4)` |
| `tanh(x)` | Returns the hyperbolic tangent of x. | `tanh(0)` |

## Exponential

| Signature | Description | Example |
|---|---|---|
| `exp(x)` | Raises e to the power x. | `exp(1)` |
| `ln(x)` | Returns the natural logarithm of x. | `ln(e)` |
| `log(x)` | Returns the base-10 logarithm of x. | `log(1000)` |
| `log10(x)` | Returns the base-10 logarithm of x. | `log10(1000)` |
| `log2(x)` | Returns the base-2 logarithm of x. | `log2(8)` |

## Rounding

| Signature | Description | Example |
|---|---|---|
| `ceil(x)` | Rounds x upward to an integer. | `ceil(-1.5)` |
| `floor(x)` | Rounds x downward to an integer. | `floor(-1.5)` |
| `rint(x)` | Rounds x to the nearest integer, halves to even. | `rint(2.5)` |

## Statistics

| Signature | Description | Example |
|---|---|---|
| `avg(x,y,...)` | Returns the mean of its arguments. | `avg(1,2,3)` |
| `min(x,y,...)` | Returns the smallest argument. | `min(3,1,2)` |
| `max(x,y,...)` | Returns the largest argument. | `max(3,1,2)` |
| `sum(x,y,...)` | Returns the sum of its arguments. | `sum(1,2,3,4)` |

## Special

| Signature | Description | Example |
|---|---|---|
| `bessel_j0(x)` | Evaluates the Bessel function J0. | `bessel_j0(1)` |
| `bessel_j1(x)` | Evaluates the Bessel function J1. | `bessel_j1(1)` |
| `bessel_jn(x,n)` | Evaluates the integer-order Bessel function Jn at x. | `bessel_jn(3,2)` |
| `bessel_jn_zero(n,s)` | Returns the s-th positive zero of Jn. | `bessel_jn_zero(0,1)` |
| `bessel_y0(x)` | Evaluates the Bessel function Y0. | `bessel_y0(1)` |
| `bessel_y1(x)` | Evaluates the Bessel function Y1. | `bessel_y1(1)` |
| `bessel_yn(x,n)` | Evaluates the integer-order Bessel function Yn at x. | `bessel_yn(3,2)` |
| `beta(a,b)` | Evaluates the beta function. | `beta(2.5,1.5)` |
| `erf(x)` | Evaluates the error function. | `erf(0.5)` |
| `erfc(x)` | Evaluates the complementary error function. | `erfc(0.5)` |
| `erfz(x)` | Evaluates the standard normal density. | `erfz(1)` |
| `erfq(x)` | Evaluates the standard normal upper-tail probability. | `erfq(1)` |
| `gamma(x)` | Evaluates the gamma function. | `gamma(5)` |
| `gammaln(x)` | Returns the logarithm of the absolute gamma function. | `gammaln(10.3)` |
| `hazard(x)` | Evaluates the standard normal hazard function. | `hazard(1)` |
| `w0(x)` | Evaluates the principal branch of Lambert W. | `w0(1)` |
| `wm1(x)` | Evaluates the negative-one branch of Lambert W. | `wm1(-0.2)` |

## Table

| Signature | Description | Example |
|---|---|---|
| `col(name[, row])` | Reads a column value in the current table. | `col("y", i+1)` |
| `tablecol(table, column[, row])` | Reads a column value in another table. | `tablecol("T", "z")` |
| `cell(i,j)` | Reads a matrix cell. | `cell(i,j)` |

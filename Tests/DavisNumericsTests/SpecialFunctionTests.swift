import Foundation
import Testing
@testable import DavisNumerics
import DavisTestSupport

@Test func specialFunctionsMatchReference() {
    let checks: [(String, Double)] = [
        ("erf(0.5)", erf(0.5)),
        ("erfc(0.5)", erfc(0.5)),
        ("erfz(1)", SpecialFunctions.erfz(1)),
        ("erfq(1)", SpecialFunctions.erfq(1)),
        ("hazard(1)", SpecialFunctions.hazard(1)),
        ("gamma(4.5)", tgamma(4.5)),
        ("gamma(-1.5)", tgamma(-1.5)),
        ("gammaln(10.3)", SpecialFunctions.gammaln(10.3)),
        ("gammaln(-1.5)", SpecialFunctions.gammaln(-1.5)),
        ("beta(2.5,1.5)", SpecialFunctions.beta(2.5, 1.5)),
        ("bessel_j0(1)", j0(1)),
        ("bessel_j1(1)", j1(1)),
        ("bessel_jn(3,2)", SpecialFunctions.besselJ(2, 3)),
        ("bessel_y0(1)", y0(1)),
        ("bessel_y1(1)", y1(1)),
        ("bessel_yn(3,2)", SpecialFunctions.besselY(2, 3)),
        ("bessel_jn_zero(0,1)", SpecialFunctions.besselJnZero(0, 1)),
        ("bessel_jn_zero(0,3)", SpecialFunctions.besselJnZero(0, 3)),
        ("bessel_jn_zero(2,2)", SpecialFunctions.besselJnZero(2, 2)),
        ("w0(1)", SpecialFunctions.w0(1)),
        ("w0(-0.2)", SpecialFunctions.w0(-0.2)),
        ("wm1(-0.2)", SpecialFunctions.wm1(-0.2)),
        ("w0(10)", SpecialFunctions.w0(10)),
    ]
    for (key, actual) in checks {
        Goldens.expectClose(actual, Goldens.value("special_functions.\(key)"), rel: 1e-12)
    }
    #expect(SpecialFunctions.w0(-1).isNaN)
    #expect(SpecialFunctions.wm1(0.1).isNaN)
}

import Testing
import DavisNumerics
import DavisTestSupport

private func checkPolynomial(group: String, x: [Double], y: [Double], sigma: [Double]?, order: Int, tolerance: Double) {
    for scaling in [ErrorScaling.unscaled, ErrorScaling.scaled] {
        let outcome = Fitting.polynomial(x: x, y: y, sigma: sigma, order: order, errorScaling: scaling)
        #expect(outcome.status == .success)
        Goldens.expectClose(outcome.parameters, Goldens.doubles("\(group).coefficients_a0_first"), rel: tolerance)
        Goldens.expectClose(outcome.chi2, Goldens.value("\(group).chi2"), rel: tolerance)
        #expect(outcome.dof == Int(Goldens.value("\(group).dof")))
        Goldens.expectClose(outcome.r2, Goldens.value("\(group).r2"), rel: tolerance)
        let errorKey = scaling == .unscaled ? "errors_unscaled" : "errors_scaled_by_sqrt_chi2_per_dof"
        Goldens.expectClose(outcome.errors, Goldens.doubles("\(group).\(errorKey)"), rel: tolerance)
        Goldens.expectClose(outcome.covariance.values, Goldens.matrix("\(group).covariance_unscaled").flatMap { $0 }, rel: tolerance)
    }
}

@Test func linearFitMatchesReference() {
    let data = ReferenceData.S01()
    checkPolynomial(group: "linear_fit", x: data.x, y: data.y, sigma: nil, order: 1, tolerance: 1e-9)
}

@Test func quadraticUnweightedFitMatchesReference() {
    let data = ReferenceData.S03()
    checkPolynomial(group: "poly2_unweighted", x: data.x, y: data.y, sigma: nil, order: 2, tolerance: 1e-9)
}

@Test func quadraticWeightedFitMatchesReference() {
    let data = ReferenceData.S03()
    checkPolynomial(group: "poly2_weighted_yerr", x: data.x, y: data.y, sigma: data.yError, order: 2, tolerance: 1e-9)
}

@Test func fifthOrderFitMatchesReference() {
    let data = ReferenceData.D_exp()
    checkPolynomial(group: "poly5_unweighted", x: data.x, y: data.y, sigma: nil, order: 5, tolerance: 1e-6)
}

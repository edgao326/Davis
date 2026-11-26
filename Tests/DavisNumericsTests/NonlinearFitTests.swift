import Testing
@testable import DavisNumerics
import DavisTestSupport

private func referenceFit(group: String, model: BuiltinModel, data: ReferenceXY, sigma: [Double]?) {
    let initial = Goldens.doubles("\(group).initial_guess")
    for algorithm in [FitAlgorithm.scaledLevenbergMarquardt, .unscaledLevenbergMarquardt] {
        for scaling in [ErrorScaling.unscaled, .scaled] {
            let outcome = Fitting.fit(
                FitProblem(x: data.x, y: data.y, sigma: sigma, model: model.model(), initial: initial),
                FitOptions(algorithm: algorithm, tolerance: 1e-10, maxIterations: 2000, errorScaling: scaling)
            )
            #expect(outcome.status == .success)
            Goldens.expectClose(outcome.parameters, Goldens.doubles("\(group).parameters"), rel: 1e-6)
            Goldens.expectClose(outcome.chi2, Goldens.value("\(group).chi2"), rel: 1e-8)
            #expect(outcome.dof == Int(Goldens.value("\(group).dof")))
            Goldens.expectClose(outcome.r2, Goldens.value("\(group).r2"), rel: 1e-8)
            let key = scaling == .unscaled ? "errors_unscaled" : "errors_scaled_by_sqrt_chi2_per_dof"
            Goldens.expectClose(outcome.errors, Goldens.doubles("\(group).\(key)"), rel: 1e-4)
        }
    }
}

@Test func exponentialDecayFitMatchesReference() {
    referenceFit(group: "fit_exp_decay", model: .expDecay1, data: ReferenceData.D_exp(), sigma: nil)
}

@Test func weightedExponentialDecayFitMatchesReference() {
    let data = ReferenceData.D_exp()
    referenceFit(group: "fit_exp_decay_weighted", model: .expDecay1, data: data,
                 sigma: [Double](repeating: 0.2, count: data.y.count))
}

@Test func gaussianFitMatchesReference() {
    referenceFit(group: "fit_gauss", model: .gauss, data: ReferenceData.D_gauss(), sigma: nil)
}

@Test func lorentzFitMatchesReference() {
    referenceFit(group: "fit_lorentz", model: .lorentz, data: ReferenceData.D_lorentz(), sigma: nil)
}

@Test func boltzmannFitMatchesReference() {
    referenceFit(group: "fit_boltzmann", model: .boltzmann, data: ReferenceData.D_boltz(), sigma: nil)
}

@Test func twoGaussianFitMatchesReference() {
    referenceFit(group: "fit_two_gauss", model: .multiGauss(count: 2), data: ReferenceData.D_2peak(), sigma: nil)
}

@Test func nelderMeadFitMatchesReference() {
    let data = ReferenceData.D_exp()
    let outcome = Fitting.fit(
        FitProblem(x: data.x, y: data.y, model: BuiltinModel.expDecay1.model(),
                   initial: Goldens.doubles("fit_exp_decay_simplex.initial_guess")),
        FitOptions(algorithm: .nelderMead, tolerance: 1e-10, maxIterations: 1000)
    )
    #expect(outcome.status == .success)
    Goldens.expectClose(outcome.parameters, Goldens.doubles("fit_exp_decay_simplex.parameters"), rel: 1e-4)
    Goldens.expectClose(outcome.chi2, Goldens.value("fit_exp_decay_simplex.chi2"), rel: 1e-6)
}

@Test func automaticGuessesConvergeToReferenceParameters() {
    let cases: [(BuiltinModel, ReferenceXY, String)] = [
        (.expDecay1, ReferenceData.D_exp(), "fit_exp_decay"),
        (.gauss, ReferenceData.D_gauss(), "fit_gauss"),
        (.lorentz, ReferenceData.D_lorentz(), "fit_lorentz"),
        (.boltzmann, ReferenceData.D_boltz(), "fit_boltzmann"),
        (.multiGauss(count: 2), ReferenceData.D_2peak(), "fit_two_gauss"),
    ]
    for (model, data, group) in cases {
        let initial = model.initialGuess(x: data.x, y: data.y)
        let outcome = Fitting.fit(
            FitProblem(x: data.x, y: data.y, model: model.model(), initial: initial),
            FitOptions(algorithm: .scaledLevenbergMarquardt, tolerance: 1e-10, maxIterations: 2000)
        )
        #expect(outcome.status == .success)
        Goldens.expectClose(outcome.parameters, Goldens.doubles("\(group).parameters"), rel: 1e-5)
    }
}

@Test func fixedParameterStaysFixedAndOthersMatchReference() {
    let data = ReferenceData.D_exp()
    var initial = Goldens.doubles("fit_exp_decay.initial_guess")
    initial[0] = Goldens.doubles("fit_exp_decay.parameters")[0]
    let outcome = Fitting.fit(
        FitProblem(x: data.x, y: data.y, model: BuiltinModel.expDecay1.model(),
                   initial: initial, fixed: [true, false, false]),
        FitOptions(algorithm: .scaledLevenbergMarquardt, tolerance: 1e-10, maxIterations: 2000)
    )
    #expect(outcome.status == .success)
    let expected = Goldens.doubles("fit_exp_decay.parameters")
    Goldens.expectClose(outcome.parameters[0], expected[0], abs: 0)
    Goldens.expectClose(outcome.parameters[1], expected[1], rel: 1e-5)
    Goldens.expectClose(outcome.parameters[2], expected[2], rel: 1e-5)
    #expect(outcome.errors[0] == 0)
}

@Test func tooFewPointsReturnFailure() {
    let data = ReferenceData.D_gauss()
    let outcome = Fitting.fit(
        FitProblem(x: Array(data.x.prefix(3)), y: Array(data.y.prefix(3)),
                   model: BuiltinModel.gauss.model(), initial: [0, 1, 0, 1]),
        FitOptions(tolerance: 1e-10)
    )
    #expect(outcome.status == .failed("needs at least 5 points"))
}

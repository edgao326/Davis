import Testing
@testable import DavisNumerics
import DavisTestSupport

@Test func interpolationMatchesReference() {
    let data = ReferenceData.S03()
    let query = Goldens.doubles("interpolation.query_x")
    let linear = Interpolant(x: data.x, y: data.y, method: .linear)
    let cubic = Interpolant(x: data.x, y: data.y, method: .cubicNatural)
    let akima = Interpolant(x: data.x, y: data.y, method: .akima)
    #expect(linear != nil && cubic != nil && akima != nil)
    if let linear, let cubic, let akima {
        Goldens.expectClose(query.map { linear.value(at: $0) }, Goldens.doubles("interpolation.linear"), abs: 1e-10)
        Goldens.expectClose(query.map { cubic.value(at: $0) }, Goldens.doubles("interpolation.cubic_natural_spline"), abs: 1e-10)
        Goldens.expectClose(query.map { akima.value(at: $0) }, Goldens.doubles("interpolation.akima"), abs: 1e-10)
        #expect(linear.value(at: data.x[0] - 0.1).isNaN)
        #expect(linear.value(at: data.x[data.x.count - 1] + 0.1).isNaN)
    }
}

@Test func integrationMatchesReference() {
    let data = ReferenceData.S03()
    Goldens.expectClose(Calculus.trapezoid(x: data.x, y: data.y), Goldens.value("integration.trapezoid"), rel: 1e-10)
    let linear = Interpolant(x: data.x, y: data.y, method: .linear)
    let cubic = Interpolant(x: data.x, y: data.y, method: .cubicNatural)
    let akima = Interpolant(x: data.x, y: data.y, method: .akima)
    #expect(linear != nil && cubic != nil && akima != nil)
    if let linear, let cubic, let akima {
        Goldens.expectClose(linear.integral(from: 2.5, to: 8.0), Goldens.value("integration.trapezoid_partial_2.5_to_8.0"), rel: 1e-10)
        Goldens.expectClose(cubic.integral(from: 1, to: 11), Goldens.value("integration.cubic_natural_spline"), rel: 1e-10)
        Goldens.expectClose(cubic.integral(from: 2.5, to: 8.0), Goldens.value("integration.cubic_partial_2.5_to_8.0"), rel: 1e-10)
        Goldens.expectClose(akima.integral(from: 1, to: 11), Goldens.value("integration.akima"), rel: 1e-10)
    }
}

@Test func differentiationMatchesReference() {
    let data = ReferenceData.S03()
    Goldens.expectClose(Calculus.differentiate(x: data.x, y: data.y), Goldens.doubles("differentiation.dy_dx"), abs: 1e-12)
}

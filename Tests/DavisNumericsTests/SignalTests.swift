import Testing
@testable import DavisNumerics
import DavisTestSupport

@Test func convolutionMatchesReference() {
    let signal = Goldens.doubles("convolution.signal")
    let response = Goldens.doubles("convolution.response")
    Goldens.expectClose(Signal.convolveSame(signal, response), Goldens.doubles("convolution.convolve_same"), abs: 1e-10)
    let full = Signal.convolveFull(signal, response)
    Goldens.expectClose(full, Goldens.doubles("convolution.convolve_full"), abs: 1e-10)
    Goldens.expectClose(Signal.deconvolve(full, response), Goldens.doubles("convolution.deconvolve_full_recovers_signal"), abs: 1e-10)
}

@Test func correlationMatchesReference() {
    let x = Goldens.doubles("correlation.x")
    let y = Goldens.doubles("correlation.y")
    let correlation = Signal.correlate(x, y)
    #expect(correlation.lags == Goldens.ints("correlation.lags"))
    Goldens.expectClose(correlation.values, Goldens.doubles("correlation.correlate_full"), abs: 1e-10)

    let autocorrelation = Signal.correlate(y, y)
    #expect(autocorrelation.lags == Goldens.ints("correlation.autocorrelate_y_lags"))
    Goldens.expectClose(autocorrelation.values, Goldens.doubles("correlation.autocorrelate_y"), abs: 1e-10)
}

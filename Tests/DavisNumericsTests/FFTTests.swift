import Testing
@testable import DavisNumerics
import DavisTestSupport

@Test func fftMatchesReferenceForPowerAndNonPowerLengths() {
    for name in ["n8", "n6", "n7"] {
        let object = Goldens.object("fft.\(name)")
        let input = Goldens.doubleArray(object["input"])
        let output = FFT.transform(re: input, im: [Double](repeating: 0, count: input.count), inverse: false)
        Goldens.expectClose(output.re, Goldens.doubleArray(object["re"]), abs: 1e-10)
        Goldens.expectClose(output.im, Goldens.doubleArray(object["im"]), abs: 1e-10)
        let amplitude = zip(output.re, output.im).map { ($0 * $0 + $1 * $1).squareRoot() }
        Goldens.expectClose(amplitude, Goldens.doubleArray(object["amplitude"]), abs: 1e-10)
    }
}

@Test func fftInverseRoundTripsAnyLength() {
    for length in [1, 2, 7, 64, 100] {
        var rng = SplitMix64(seed: UInt64(1000 + length))
        let input = (0..<length).map { _ in rng.uniform() * 2 - 1 }
        let forward = FFT.transform(re: input, im: [Double](repeating: 0, count: length), inverse: false)
        let backward = FFT.transform(re: forward.re, im: forward.im, inverse: true)
        Goldens.expectClose(backward.re, input, abs: 1e-10)
        Goldens.expectClose(backward.im, [Double](repeating: 0, count: length), abs: 1e-10)
    }
}

@Test func fftOfReferenceSignalMatchesReference() {
    let signal = ReferenceData.D_signal().y
    let output = FFT.transform(re: signal, im: [Double](repeating: 0, count: signal.count), inverse: false)
    let amplitude = zip(output.re, output.im).map { ($0 * $0 + $1 * $1).squareRoot() }
    let object = Goldens.object("fft.D_signal")
    Goldens.expectClose(Array(amplitude.prefix(13)), Goldens.doubleArray(object["amplitude_bins_0_to_12"]), abs: 1e-10)
    let firstPeak = (1..<128).max(by: { amplitude[$0] < amplitude[$1] }) ?? -1
    let secondPeak = (30..<60).max(by: { amplitude[$0] < amplitude[$1] }) ?? -1
    #expect(firstPeak == Int(Goldens.number(object["argmax_amplitude_in_bins_1_to_127"])))
    #expect(secondPeak == Int(Goldens.number(object["second_peak_bin_between_30_and_60"])))
    Goldens.expectClose(output.re[5], Goldens.number(object["re_bin5"]), abs: 1e-10)
    Goldens.expectClose(output.im[5], Goldens.number(object["im_bin5"]), abs: 1e-10)
}

@Test func spectrumFiltersMatchReference() {
    let signal = ReferenceData.D_signal().y
    let dt = 0.004
    Goldens.expectClose(
        Array(Spectrum.filter(signal, dt: dt, kind: .lowPass, f1: 10).prefix(5)),
        Goldens.doubles("fft_filter.low_pass_10Hz_first5"), abs: 1e-9
    )
    Goldens.expectClose(
        Array(Spectrum.filter(signal, dt: dt, kind: .highPass, f1: 20, keepDC: false).prefix(5)),
        Goldens.doubles("fft_filter.high_pass_20Hz_noDC_first5"), abs: 1e-9
    )
    Goldens.expectClose(
        Array(Spectrum.filter(signal, dt: dt, kind: .bandPass, f1: 30, f2: 50, keepDC: false).prefix(5)),
        Goldens.doubles("fft_filter.band_pass_30_50Hz_noDC_first5"), abs: 1e-9
    )
    Goldens.expectClose(
        Array(Spectrum.filter(signal, dt: dt, kind: .bandBlock, f1: 30, f2: 50).prefix(5)),
        Goldens.doubles("fft_filter.band_block_30_50Hz_first5"), abs: 1e-9
    )
}

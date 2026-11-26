import Testing
@testable import DavisNumerics
import DavisTestSupport

@Test func savitzkyGolayCoefficientsMatchReference() {
    let cases: [(String, Int, Int, Int)] = [
        ("savgol_coeffs_2_2_order2", 2, 2, 2),
        ("savgol_coeffs_3_1_order2", 3, 1, 2),
        ("savgol_coeffs_5_5_order3", 5, 5, 3),
    ]
    for (key, left, right, order) in cases {
        Goldens.expectClose(
            Smoothing.savitzkyGolayCoefficients(left: left, right: right, order: order, at: 0),
            Goldens.doubles("smoothing.\(key)"), abs: 1e-12
        )
    }
}

@Test func savitzkyGolaySmoothingMatchesReference() {
    let y = ReferenceData.D_signal().y
    let first = Smoothing.savitzkyGolay(y, left: 2, right: 2, order: 2)
    Goldens.expectClose(Array(first.prefix(8)), Goldens.doubles("smoothing.savgol_D_signal_2_2_order2_first8"), abs: 1e-9)
    Goldens.expectClose(Array(first.suffix(3)), Goldens.doubles("smoothing.savgol_D_signal_2_2_order2_last3"), abs: 1e-9)

    let second = Smoothing.savitzkyGolay(y, left: 3, right: 1, order: 2)
    Goldens.expectClose(Array(second.prefix(8)), Goldens.doubles("smoothing.savgol_D_signal_3_1_order2_first8"), abs: 1e-9)
    Goldens.expectClose(Array(second.suffix(3)), Goldens.doubles("smoothing.savgol_D_signal_3_1_order2_last3"), abs: 1e-9)
}

@Test func movingAverageAndFFTSmoothingMatchReference() {
    let y = ReferenceData.D_signal().y
    let moving = Smoothing.movingAverage(y, points: 5)
    Goldens.expectClose(Array(moving.prefix(6)), Goldens.doubles("smoothing.moving_average_D_signal_5_first6"), abs: 1e-9)
    Goldens.expectClose(Array(moving.suffix(3)), Goldens.doubles("smoothing.moving_average_D_signal_5_last3"), abs: 1e-9)

    let fft = Smoothing.fft(y, dt: 0.004, points: 5)
    Goldens.expectClose(Array(fft.prefix(5)), Goldens.doubles("smoothing.fft_smooth_D_signal_5_first5"), abs: 1e-9)
}

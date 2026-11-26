import Testing
import DavisNumerics
import DavisTestSupport

@Test func splitMix64MatchesReference() {
    var first = SplitMix64(seed: 42)
    #expect(String(first.next()) == Goldens.strings("rng.first_u64")[0])

    var rng = SplitMix64(seed: 42)
    let uniforms = (0..<5).map { _ in rng.uniform() }
    Goldens.expectClose(uniforms, Goldens.doubles("rng.uniform_first5"), abs: 1e-15)

    var normalRNG = SplitMix64(seed: 42)
    let normals = (0..<5).map { _ in normalRNG.normal() }
    Goldens.expectClose(normals, Goldens.doubles("rng.normal_first5_seed42"), abs: 1e-15)
}

@Test func literalDatasetsMatchReference() {
    let s01 = ReferenceData.S01()
    Goldens.expectClose(s01.x, Goldens.doubles("datasets.S01_first_plot.x"), abs: 0)
    Goldens.expectClose(s01.y, Goldens.doubles("datasets.S01_first_plot.y"), abs: 0)

    let s03 = ReferenceData.S03()
    Goldens.expectClose(s03.x, Goldens.doubles("datasets.S03_fit_errorbars.x"), abs: 0)
    Goldens.expectClose(s03.y, Goldens.doubles("datasets.S03_fit_errorbars.y"), abs: 0)
    Goldens.expectClose(s03.xError ?? [], Goldens.doubles("datasets.S03_fit_errorbars.xerr"), abs: 0)
    Goldens.expectClose(s03.yError ?? [], Goldens.doubles("datasets.S03_fit_errorbars.yerr"), abs: 0)

    let s02 = ReferenceData.S02()
    Goldens.expectClose(s02.x1, Goldens.doubles("datasets.S02_two_axes.x1"), abs: 0)
    Goldens.expectClose(s02.y1, Goldens.doubles("datasets.S02_two_axes.y1"), abs: 0)
    Goldens.expectClose(s02.x2, Goldens.doubles("datasets.S02_two_axes.x2"), abs: 0)
    Goldens.expectClose(s02.y2, Goldens.doubles("datasets.S02_two_axes.y2"), abs: 0)
}

@Test func generatedDatasetsMatchReference() {
    let datasets: [(String, ReferenceXY)] = [
        ("D_exp", ReferenceData.D_exp()),
        ("D_gauss", ReferenceData.D_gauss()),
        ("D_lorentz", ReferenceData.D_lorentz()),
        ("D_boltz", ReferenceData.D_boltz()),
        ("D_2peak", ReferenceData.D_2peak()),
        ("D_signal", ReferenceData.D_signal()),
    ]
    for (name, dataset) in datasets {
        let object = Goldens.object("datasets.\(name)")
        #expect(dataset.x.count == Int(Goldens.number(object["n"])))
        Goldens.expectClose(dataset.x.first ?? .nan, Goldens.number(object["x_first"]), abs: 1e-15)
        if dataset.x.count > 1 {
            Goldens.expectClose(dataset.x[1] - dataset.x[0], Goldens.number(object["x_step"]), abs: 1e-15)
        }
        Goldens.expectClose(Array(dataset.y.prefix(5)), Goldens.doubleArray(object["y_first5"]), abs: 1e-12)
        Goldens.expectClose(dataset.y.last ?? .nan, Goldens.number(object["y_last"]), abs: 1e-12)
        Goldens.expectClose(dataset.y.reduce(0, +), Goldens.number(object["y_sum"]), abs: 1e-12)
    }
}

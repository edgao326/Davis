import Testing
import DavisNumerics
import DavisTestSupport

@Test func linearTicksMatchReference() {
    let cases = Goldens.object("ticks.linear_ticks")
    #expect(!cases.isEmpty)
    for (key, object) in cases {
        let parts = key.split(separator: ",").map { Double($0) ?? .nan }
        let expected = Goldens.objectAny(object)
        let ticks = Ticks.linear(min: parts[0], max: parts[1])
        Goldens.expectClose(ticks.step, Goldens.number(expected["step"]), rel: 1e-9)
        Goldens.expectClose(ticks.major, Goldens.doubleArray(expected["ticks"]), rel: 1e-9)
    }
}

@Test func automaticRangeMatchesReference() {
    let cases = Goldens.object("ticks.auto_range")
    #expect(!cases.isEmpty)
    for (key, object) in cases {
        let parts = key.split(separator: ",").map { Double($0) ?? .nan }
        let range = Ticks.niceRange(min: parts[0], max: parts[1])
        Goldens.expectClose([range.0, range.1], Goldens.doubleArray(object), rel: 1e-9)
    }
}

@Test func log10MajorTicksMatchReference() {
    let cases = Goldens.object("ticks.log10_major")
    #expect(!cases.isEmpty)
    for (key, object) in cases {
        let parts = key.split(separator: ",").map { Double($0) ?? .nan }
        Goldens.expectClose(Ticks.log10(min: parts[0], max: parts[1]).major,
                            Goldens.doubleArray(object), rel: 1e-9)
    }
}

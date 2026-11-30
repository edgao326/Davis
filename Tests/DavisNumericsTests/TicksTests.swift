import Testing
import DavisNumerics
import DavisTestSupport

@Test func linearTicksHandleExtremeBoundsAndTargets() {
    #expect(Ticks.linear(min: 0, max: .infinity).major.isEmpty)
    #expect(Ticks.stepped(min: -9e18, max: 9e18, step: 1) == nil)
    #expect(Ticks.stepped(min: 0.1, max: 0.2, step: 1) == [])
    let huge = Ticks.linear(min: -.greatestFiniteMagnitude, max: .greatestFiniteMagnitude, target: .max)
    #expect(!huge.major.isEmpty && huge.major.count <= 500)
    #expect(huge.major.allSatisfy { $0.isFinite })
    let tiny = Ticks.niceRange(min: 1e-310, max: 2e-310)
    #expect(tiny.0 > 0 && tiny.0 < tiny.1 && tiny.1.isFinite)
}

@Test func logTicksStayFiniteAndBounded() {
    #expect(Ticks.log10(min: 1, max: .infinity).major.isEmpty)
    let ticks = Ticks.log10(min: .leastNonzeroMagnitude, max: .greatestFiniteMagnitude)
    #expect(!ticks.major.isEmpty && ticks.major.count <= 500 && ticks.minor.count <= 2_000)
    #expect((ticks.major + ticks.minor).allSatisfy { $0.isFinite && $0 > 0 })
}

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

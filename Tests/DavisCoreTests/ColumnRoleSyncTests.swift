import DavisCore
import Foundation
import Testing

private func roleFixture() throws -> (ProjectState, table: UUID, figure: UUID, ids: [UUID]) {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 3, columns: 3)
    for c in 0..<3 {
        for r in 0..<3 { try p.setCell(table: t, column: c, row: r, text: "\(c + r)") }
    }
    let table = try #require(p.tables[t])
    let ids = table.columns.map(\.id)
    let f = try p.addFigure(name: "F")
    let layer = try p.figures[f]?.layers.first?.id ?? p.addLayer(figure: f)
    let series = PlotFactory.series(kind: .scatter, table: table, columns: [ids[1], ids[2]])
    for s in series {
        try p.addSeries(figure: f, layer: layer, series: s)
    }
    if let first = series.first {
        let titles = PlotFactory.defaultAxisTitles(of: first, in: table)
        try p.updateAxis(figure: f, layer: layer, position: .bottom) { $0.title = titles.bottom ?? "" }
        try p.updateAxis(figure: f, layer: layer, position: .left) { $0.title = titles.left ?? "" }
    }
    return (p, t, f, ids)
}

private func sources(_ p: ProjectState, _ f: UUID) -> [(y: UUID, yError: UUID?)] {
    (p.figures[f]?.layers.flatMap(\.series) ?? []).compactMap { s in
        if case .columns(_, _, let y, _, let yError, _) = s.source { return (y, yError) }
        return nil
    }
}

@Test func roleChangeToYErrorUpdatesOpenFigures() throws {
    var (p, t, f, ids) = try roleFixture()
    #expect(sources(p, f).map(\.y) == [ids[1], ids[2]])
    let revision = p.figures[f]?.revision ?? 0

    try p.setColumnRole(table: t, column: 2, role: .yError)
    let after = sources(p, f)
    #expect(after.map(\.y) == [ids[1]])
    #expect(after.first?.yError == ids[2])
    #expect(p.figures[f]?.layers.first?.series.first?.style.errorBars.plus == true)
    #expect((p.figures[f]?.revision ?? 0) > revision)

    try p.setColumnRole(table: t, column: 2, role: .y)
    #expect(sources(p, f).first?.yError == nil)
}

@Test func roleChangeToXRemapsSeriesX() throws {
    var (p, t, f, ids) = try roleFixture()
    try p.setColumnRole(table: t, column: 1, role: .x)
    let series = p.figures[f]?.layers.flatMap(\.series) ?? []
    #expect(series.count == 1)
    if case .columns(_, let x, let y, _, _, _) = series.first?.source {
        #expect(y == ids[2])
        #expect(x == ids[1])
    } else {
        Issue.record("Expected a column series")
    }
    let table = try #require(p.tables[t])
    #expect(p.figures[f]?.layers.first?.bottom.title == table.columns[1].axisTitle)
    #expect(p.figures[f]?.layers.first?.left.title == table.columns[2].axisTitle)
}

@Test func roleChangeKeepsCustomAxisTitles() throws {
    var (p, t, f, _) = try roleFixture()
    let layer = try #require(p.figures[f]?.layers.first?.id)
    try p.updateAxis(figure: f, layer: layer, position: .bottom) { $0.title = "Time (s)" }
    try p.setColumnRole(table: t, column: 1, role: .x)
    #expect(p.figures[f]?.layers.first?.bottom.title == "Time (s)")
}

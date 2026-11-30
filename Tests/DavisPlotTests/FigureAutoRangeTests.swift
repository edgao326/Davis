import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import Testing

@Suite("FigureAutoRangeTests")
struct FigureAutoRangeTests {
    @Test(arguments: [
        SeriesKind.line, .stepsVertical, .stepsHorizontal, .scatter, .lineSymbol, .spline, .dropLines,
        .area, .columns, .bars, .histogram, .box, .vectorsXYXY, .vectorsXYAM, .pie,
    ])
    func emptyRowsDoNotChangeTablePlotRanges(kind: SeriesKind) throws {
        let full = try filledTable(rows: 6)
        let sparse = try filledTable(rows: 30)
        let expected = try layout(kind, state: full.0, id: full.1)
        let actual = try layout(kind, state: sparse.0, id: sparse.1)
        #expect(domain(actual.bottomMap) == domain(expected.bottomMap))
        #expect(domain(actual.leftMap) == domain(expected.leftMap))
    }

    @Test(arguments: [SeriesKind.line, .stepsVertical, .stepsHorizontal, .scatter, .area])
    func onlyValidPairsAffectBothRanges(kind: SeriesKind) throws {
        var (state, id) = try filledTable(rows: 30)
        try state.setColumnRole(table: id, column: 0, role: .x)
        state.tables[id]?.columns[0].masked.insert(8)
        state.tables[id]?.columns[1].masked.insert(9)
        state.tables[id]?.columns[0].values = .number(
            [1, 2, 3, 4, 5, 6, 1000, .nan, 3000, 4000, .infinity, 6000]
                + Array(repeating: .nan, count: 18))
        state.tables[id]?.columns[1].values = .number(
            [10, 20, 30, 40, 50, 60, .nan, 2000, 3000, 4000, 5000, -.infinity]
                + Array(repeating: .nan, count: 18))

        let maps = try layout(kind, state: state, id: id)
        #expect(domain(maps.bottomMap) == [1, 6])
        #expect(domain(maps.leftMap) == [10, 60])
    }

    @Test func rowNumbersKeepGapsAndRespectSelectedRowsAndAssignedAxes() throws {
        var (state, id) = try filledTable(rows: 30)
        try state.setCell(table: id, column: 1, row: 17, text: "75")
        try state.setCell(table: id, column: 1, row: 27, text: "1000")
        let table = try #require(state.tables[id])
        var figure = PlotFactory.figure(kind: .stepsVertical, table: table, columns: [table.columns[1].id])
        figure.layers[0].series[0].rows = 4..<20
        figure.layers[0].series[0].xAxis = .top
        figure.layers[0].series[0].yAxis = .right
        let maps = try #require(FigureLayout.compute(figure, data: state).first)
        let expected = Ticks.niceRange(min: 5, max: 18)
        #expect(domain(maps.topMap) == [expected.0, expected.1])
        #expect(domain(maps.rightMap) == [50, 75])
        #expect(domain(maps.bottomMap) == [figure.layers[0].bottom.min, figure.layers[0].bottom.max])
    }

    @Test func rangesUseOnlyDrawableErrorBarsWithoutDroppingTheirPoints() throws {
        var (state, id) = try filledTable(rows: 30)
        try state.setColumnRole(table: id, column: 0, role: .x)
        state.tables[id]?.columns[2].values = .number(
            [2, .infinity, .nan, 1000, 0, 2] + Array(repeating: .nan, count: 24))
        state.tables[id]?.columns[2].masked.insert(3)
        state.tables[id]?.columns[3].values = .number(
            [0, .nan, .nan, .nan, .nan, 20] + Array(repeating: .nan, count: 24))
        let table = try #require(state.tables[id])
        var series = PlotFactory.boundSeries(
            kind: .line, table: table, x: table.columns[0].id, y: table.columns[1],
            xError: table.columns[2].id, yError: table.columns[3].id, index: 0, theme: .modern)
        series.style.errorBars.minus = false
        var figure = Figure(id: UUID(), name: "Errors")
        figure.layers[0].series = [series]
        let maps = try #require(FigureLayout.compute(figure, data: state).first)
        #expect(domain(maps.bottomMap) == [1, 8])
        #expect(domain(maps.leftMap) == [10, 80])
    }

    @Test(arguments: [SeriesKind.line, .columns, .bars, .histogram, .box, .vectorsXYXY, .pie])
    func fullyEmptySeriesLeaveAxisFallbacksUnchanged(kind: SeriesKind) throws {
        var state = ProjectState()
        let id = try state.addTable(name: "Empty", rows: 30, columns: 4)
        let table = try #require(state.tables[id])
        let columns = kind == .vectorsXYXY ? table.columns.map(\.id) : [table.columns[1].id]
        var figure = PlotFactory.figure(kind: kind, table: table, columns: columns)
        figure.layers[0].bottom.min = 4
        figure.layers[0].bottom.max = 8
        figure.layers[0].left.min = 10
        figure.layers[0].left.max = 20
        let maps = try #require(FigureLayout.compute(figure, data: state).first)
        #expect(domain(maps.bottomMap) == [4, 8])
        #expect(domain(maps.leftMap) == [10, 20])
    }

    @Test func functionsExcludeSamplesWhereEitherCoordinateIsNotFinite() throws {
        var figure = Figure(id: UUID(), name: "Square root")
        figure.layers[0].series = [
            PlotFactory.functionSeries(
                .cartesian(expression: "sqrt(x)", from: -100, to: 100, points: 201),
                label: "sqrt(x)", index: 0, theme: .modern)
        ]
        let maps = try #require(FigureLayout.compute(figure, data: ProjectState()).first)
        #expect(domain(maps.bottomMap) == [0, 100])
        #expect(domain(maps.leftMap) == [0, 10])
    }

    @Test func pointsOutsideALogAxisDomainDoNotStretchTheOtherAxis() throws {
        var (state, id) = try filledTable(rows: 30)
        try state.setCell(table: id, column: 1, row: 29, text: "-1000")
        let table = try #require(state.tables[id])
        var figure = PlotFactory.figure(kind: .scatter, table: table, columns: [table.columns[1].id])
        figure.layers[0].left.scale = .log10
        let maps = try #require(FigureLayout.compute(figure, data: state).first)
        #expect(domain(maps.bottomMap) == [1, 6])
        #expect(domain(maps.leftMap) == [10, 100])
    }

    private func filledTable(rows: Int) throws -> (ProjectState, UUID) {
        var state = ProjectState()
        let id = try state.addTable(name: "Data", rows: rows, columns: 4)
        try state.setColumnRole(table: id, column: 0, role: .none)
        for row in 0..<6 {
            try state.setCell(table: id, column: 0, row: row, text: "\(row + 1)")
            try state.setCell(table: id, column: 1, row: row, text: "\((row + 1) * 10)")
            try state.setCell(table: id, column: 2, row: row, text: "0")
            try state.setCell(table: id, column: 3, row: row, text: "5")
        }
        return (state, id)
    }

    private func layout(_ kind: SeriesKind, state: ProjectState, id: UUID) throws -> LayerLayout {
        let table = try #require(state.tables[id])
        let columns = kind == .vectorsXYXY || kind == .vectorsXYAM
            ? table.columns.map(\.id) : [table.columns[1].id]
        let figure = PlotFactory.figure(kind: kind, table: table, columns: columns, theme: .modern)
        return try #require(FigureLayout.compute(figure, data: state).first)
    }

    private func domain(_ map: ScaleMap) -> [Double] {
        [map.domainMin, map.domainMax]
    }
}

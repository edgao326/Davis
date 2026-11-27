import DavisCore
import Testing

@Test func reapplyingModernRestoresCreationTimeColumnRoleColors() throws {
    var state = ProjectState()
    let tid = try state.addTable(name: "Data", rows: 2, columns: 3)
    try state.setColumnRole(table: tid, column: 0, role: .x)
    try state.setColumnRole(table: tid, column: 1, role: .y)
    try state.setColumnRole(table: tid, column: 2, role: .yError)
    let table = try #require(state.tables[tid])
    let figure = PlotFactory.figure(kind: .lineSymbol, table: table, columns: [table.columns[1].id], theme: .modern)
    state.figures[figure.id] = figure
    let original = try #require(figure.layers.first?.series.first?.style)
    #expect(original.line.color == ColumnRolePalette.plotColor(for: .y))
    #expect(original.errorBars.color == ColumnRolePalette.plotColor(for: .yError))

    try state.applyTheme(figure: figure.id, theme: .plain)
    #expect(state.figures[figure.id]?.layers.first?.series.first?.style.line.color != original.line.color)
    try state.applyTheme(figure: figure.id, theme: .modern)
    let restored = try #require(state.figures[figure.id]?.layers.first?.series.first?.style)
    #expect(restored.line.color == original.line.color)
    #expect(restored.symbol.fill == original.symbol.fill)
    #expect(restored.symbol.edge == original.symbol.edge)
    #expect(restored.fill.color == original.fill.color)
    #expect(restored.errorBars.color == original.errorBars.color)
}

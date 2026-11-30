import DavisCore
import Foundation
import Testing

@testable import DavisUI

/// M3 accept: GridMetrics, GridSelection, GridClipboard, CellFormatter.
@Suite struct GridMetricsTests {
    @Test func invalidCoordinatesDoNotProduceRowIndices() {
        var metrics = GridMetrics(rowHeight: .leastNonzeroMagnitude)
        metrics.rowCount = 10
        #expect(metrics.row(at: .infinity) == nil)
        #expect(metrics.row(at: 100) == nil)
        #expect(metrics.visibleRows(in: .null).isEmpty)
        #expect(metrics.visibleRows(in: CGRect(x: 0, y: 0, width: 100, height: 100)) == 0..<10)
    }
    @Test func visibleRowsForScrolledRect() {
        var metrics = GridMetrics(rowHeight: 22)
        metrics.rowCount = 100
        let rows = metrics.visibleRows(in: CGRect(x: 0, y: 100, width: 500, height: 100))
        #expect(rows == 4..<10)
    }

    @Test func cellAndColumnHitTesting() {
        var metrics = GridMetrics(rowHeight: 22)
        metrics.setColumns(widths: [96, 96, 48])
        metrics.rowCount = 10
        #expect(metrics.column(at: 0) == 0)
        #expect(metrics.column(at: 97) == 1)
        #expect(metrics.column(at: 193) == 2)
        #expect(metrics.column(at: 999) == nil)
        #expect(metrics.cell(at: CGPoint(x: 97, y: 45)) == GridPoint(row: 2, column: 1))
    }

    @Test func resizeEdgeHitTest() {
        var metrics = GridMetrics(rowHeight: 22)
        metrics.setColumns(widths: [96, 96])
        #expect(metrics.resizeColumn(at: 96, tolerance: 4) == 0)
        #expect(metrics.resizeColumn(at: 192, tolerance: 4) == 1)
        #expect(metrics.resizeColumn(at: 120, tolerance: 4) == nil)
    }
}

@Suite struct GridSelectionTests {
    @Test func shiftExtendsAcrossColumns() {
        var selection = GridSelection.cells(
            anchor: GridPoint(row: 1, column: 1), active: GridPoint(row: 1, column: 1))
        selection = selection.extended(
            to: GridPoint(row: 3, column: 4), rows: 10, columns: 10)
        #expect(selection.columnSet(limit: 10) == IndexSet(1...4))
        #expect(selection.rowSet(limit: 10) == IndexSet(1...3))
        #expect(selection.activeCell == GridPoint(row: 3, column: 4))
    }

    @Test func commandClickTogglesColumns() {
        var selection = GridSelection.columns([1], active: 1)
        selection = selection.columnClicked(3, shift: false, command: true)
        #expect(selection == .columns([1, 3], active: 3))
        selection = selection.columnClicked(1, shift: false, command: true)
        #expect(selection == .columns([3], active: 1))
    }

    @Test func shiftExtendsColumnSelection() {
        var selection = GridSelection.columns([2], active: 2)
        selection = selection.columnClicked(5, shift: true, command: false)
        #expect(selection == .columns([2, 3, 4, 5], active: 5))
    }

    @Test func arrowsMoveAndShiftExtends() {
        var selection = GridSelection.cells(
            anchor: GridPoint(row: 0, column: 0), active: GridPoint(row: 0, column: 0))
        selection = selection.moved(
            dRow: 1, dColumn: 1, extend: false, rows: 10, columns: 10)
        #expect(selection.activeCell == GridPoint(row: 1, column: 1))
        selection = selection.moved(
            dRow: 0, dColumn: 1, extend: true, rows: 10, columns: 10)
        #expect(selection.columnSet(limit: 10) == IndexSet(1...2))
    }
}

@Suite struct GridClipboardTests {
    @Test func csvAndTSVPreserveQuotesAndEmptyFields() {
        #expect(GridClipboard.tableRows("Name,Value,\r\n\"a,b\",2,") == [["Name", "Value", ""], ["a,b", "2", ""]])
        #expect(GridClipboard.tableRows("Name\tValue\r\na,b\t2") == [["Name", "Value"], ["a,b", "2"]])
    }

    @Test func quotedCellContainingTabRoundTrips() {
        let rows = [["plain", "a\tb"], ["with \"quote\"", "line\nbreak"]]
        let text = GridClipboard.write(rows)
        #expect(text.contains("\"a\tb\""))
        #expect(GridClipboard.parse(text) == rows)
    }

    @Test func copyOfSelectionProducesTSV() {
        let selection = GridSelection.cells(
            anchor: GridPoint(row: 0, column: 0), active: GridPoint(row: 1, column: 1))
        let text = GridClipboard.copy(selection, rows: 5, columns: 5) { r, c in
            "\(r),\(c)"
        }
        #expect(text == "0,0\t0,1\n1,0\t1,1")
    }
}

@Test func cellSelectionHighlightsBothHeadersWithoutSelectingTheEntireRowOrColumn() {
    let selection = GridSelection.cells(
        anchor: GridPoint(row: 1, column: 2), active: GridPoint(row: 3, column: 4))
    #expect(selection.highlights(row: 1))
    #expect(selection.highlights(column: 4))
    #expect(!selection.highlights(row: 0))
    #expect(!selection.highlights(column: 5))
    #expect(!selection.contains(column: 4))
    #expect(selection.rowSet(limit: 0).isEmpty)
    #expect(selection.columnSet(limit: 2).isEmpty)
    #expect(selection.bounds(rows: 0, columns: 2).rows.isEmpty)
}

@Suite struct CellFormatterTests {
    @Test func tableNumberFormatsUseTheirShownDigitUnits() {
        #expect(CellFormatter.display(123.456, format: TableNumberStyle.automatic.format(digits: 2)) == "123.46")
        #expect(CellFormatter.display(123.4, format: TableNumberStyle.automatic.format(digits: 2)) == "123.4")
        #expect(CellFormatter.display(123.4, format: TableNumberStyle.decimal.format(digits: 2)) == "123.40")
        #expect(CellFormatter.display(123.4, format: TableNumberStyle.scientific.format(digits: 3)) == "1.23e+02")
        #expect(CellFormatter.display(12.345, format: TableNumberStyle.significant.format(digits: 3)) == "12.3")
        #expect(TableNumberStyle.digits(for: .scientific(places: 2)) == 3)
        #expect(TableNumberStyle(format: .automatic(significant: 6)) == .significant)
    }

    @Test func formatterTableMatchesBrief() {
        let auto = ColumnFormat.automatic(significant: 6)
        #expect(CellFormatter.display(0, format: auto) == "0")
        #expect(CellFormatter.display(0.1 + 0.2, format: auto) == "0.3")
        #expect(CellFormatter.display(1_234_567, format: auto) == "1.23457e+06")
        #expect(CellFormatter.display(0.000012345, format: auto) == "1.2345e\u{2212}05")
        #expect(CellFormatter.display(-3.2, format: auto) == "\u{2212}3.2")
        #expect(CellFormatter.display(2, format: .decimal(places: 3)) == "2.000")
        #expect(CellFormatter.display(1500, format: .scientific(places: 2)) == "1.50e+03")
        #expect(CellFormatter.display(.nan, format: auto) == "nan")
    }

    @Test func automaticNonFiniteValuesUseDefaultNumericStrings() {
        let format = ColumnFormat.automatic(significant: 6)
        for (value, expected) in [(Double.infinity, "inf"), (-Double.infinity, "-inf"), (.nan, "nan")] {
            #expect(CellFormatter.display(value, format: format) == expected)
            #expect(CellFormatter.editable(value, format: format) == expected)
            #expect(CellFormatter.automatic(value, significant: 6) == expected)
        }
        #expect(CellFormatter.automatic(0.001, significant: .max) == CellFormatter.automatic(0.001, significant: 324))
        #expect(CellFormatter.display(.nan, format: .decimal(places: 2)).isEmpty)
    }

    @Test func editableUsesAsciiMinus() {
        #expect(
            CellFormatter.editable(-3.2, format: .automatic(significant: 6)) == "-3.2")
    }
}

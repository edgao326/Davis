import Foundation
import Testing

@testable import DavisCore
@testable import DavisIO

@Test func textImportLimitsAndInvalidCalendarValues() throws {
    let data = Data("x,y\n1,2\n".utf8)
    #expect(try TextImporter.read(data, options: TextImporter.detect(data), maxRows: -1).rowCount == 0)

    var state = ProjectState()
    let id = try state.addTable(name: "Calendar", rows: 3, columns: 1)
    state.tables[id]?.columns[0].values = .number([1.5, .infinity, -1e30])
    state.tables[id]?.columns[0].format = .month(short: true)
    let table = try #require(state.tables[id])
    let csv = TextExporter.csv(table, displayed: true)
    #expect(csv.contains("\nJan\ninf\n-1e+30\n"))
}

private func importText(_ text: String) throws -> ImportedTable {
    let data = Data(text.utf8)
    let options = TextImporter.detect(data)
    return try TextImporter.read(data, options: options)
}

private func numbers(_ table: ImportedTable, _ column: Int) -> [Double] {
    guard case .number(let a) = table.columns[column].column.values else { return [] }
    return a
}

@Test func commaWithHeader() throws {
    let table = try importText("x,y\n1,2.5\n3,4.5\n")
    #expect(table.hasHeader)
    #expect(table.columns.map { $0.column.name } == ["x", "y"])
    #expect(table.columns[0].column.role == .x)
    #expect(table.columns[1].column.role == .y)
    #expect(numbers(table, 0) == [1, 3])
    #expect(numbers(table, 1) == [2.5, 4.5])
    #expect(table.rowCount == 2)
}

@Test func tabWithoutHeader() throws {
    let data = Data("1\t2\n3\t4\n".utf8)
    let options = TextImporter.detect(data)
    #expect(options.separator == .tab)
    #expect(options.firstRowIsHeader == false)
    let table = try TextImporter.read(data, options: options)
    #expect(table.columns.map { $0.column.name } == ["A", "B"])
    #expect(numbers(table, 0) == [1, 3])
    #expect(numbers(table, 1) == [2, 4])
}

@Test func semicolonDecimalCommaDetected() throws {
    let data = Data("x;y\n1,5;2,5\n3,5;4,5\n".utf8)
    let options = TextImporter.detect(data)
    #expect(options.separator == .semicolon)
    #expect(options.decimal == .comma)
    let table = try TextImporter.read(data, options: options)
    #expect(numbers(table, 0) == [1.5, 3.5])
    #expect(numbers(table, 1) == [2.5, 4.5])
}

@Test func spaceAlignedWithRepeatedSpaces() throws {
    let text = "a    b\n1    2\n10   20\n"
    let data = Data(text.utf8)
    let options = TextImporter.detect(data)
    #expect(options.separator == .space)
    #expect(options.mergeRepeatedSeparators)
    let table = try TextImporter.read(data, options: options)
    #expect(table.columns.count == 2)
    #expect(numbers(table, 0) == [1, 10])
    #expect(numbers(table, 1) == [2, 20])
}
@Test func quotedFieldsWithCommasAndEscapedQuotes() throws {
    // No header per the automatic rule (the second row has no number); the
    // quoted fields must still decode correctly.
    let text = "name,note\n\"doe, john\",\"he said \"\"hi\"\"\"\n\"a\",\"b\"\n"
    let data = Data(text.utf8)
    let options = TextImporter.detect(data)
    #expect(options.separator == .comma)
    #expect(options.firstRowIsHeader == false)
    let table = try TextImporter.read(data, options: options)
    #expect(table.columns.map { $0.column.name } == ["A", "B"])
    #expect(table.rowCount == 3)
    guard case .text(let names) = table.columns[0].column.values,
        case .text(let notes) = table.columns[1].column.values
    else {
        Issue.record()
        return
    }
    #expect(names == ["name", "doe, john", "a"])
    #expect(notes == ["note", "he said \"hi\"", "b"])
}

@Test func crlfLineEndings() throws {
    let table = try importText("a,b\r\n1,2\r\n3,4\r\n")
    #expect(table.rowCount == 2)
    #expect(numbers(table, 0) == [1, 3])
}

@Test func quotedMultilineFieldsAndBlankSpreadsheetRows() throws {
    let text = "Note\tValue\r\n\"first\r\nsecond\"\t2\r\n\t\r\nlast\tNA"
    let data = Data(text.utf8)
    let options = TextImporter.detect(data)
    #expect(options.separator == .tab)
    #expect(options.firstRowIsHeader)
    let table = try TextImporter.read(data, options: options)
    #expect(table.rowCount == 3)
    #expect(table.columns[0].column.values == .text(["first\r\nsecond", "", "last"]))
    #expect(table.columns[1].column.values == .number([2, .nan, .nan]))
    let parsed = TextImporter.parseColumn(
        index: 0, fields: ["", "NA", "oops", "4"], name: "Value", options: options,
        columnCount: 1, typeOverride: .number)
    #expect(parsed.missingRows == [0, 1])
    #expect(parsed.unreadableRows == [2])
}

@Test func raggedHeaderAndLateFieldsAreNotLost() throws {
    let data = Data("Label,Value\na,1\nb\nc,3,4".utf8)
    let options = TextImporter.detect(data)
    #expect(options.separator == .comma)
    #expect(options.skipLines == 0)
    let preview = try TextImporter.readRaw(data, options: options, maxRows: 1)
    #expect(preview.columnCount == 3)
    #expect(preview.rows == [["a", "1"]])
    #expect(preview.totalRowCount == 3)
}

@Test func naValuesBecomeEmpty() throws {
    let table = try importText("x,y\n1,NA\n2,3\n")
    let y = numbers(table, 1)
    #expect(y[0].isNaN)
    #expect(y[1] == 3)
}

@Test func dateColumnParses() throws {
    let table = try importText("day,v\n2024-01-02,1\n2024-01-03,2\n")
    guard case .date(let days) = table.columns[0].column.values else {
        Issue.record()
        return
    }
    #expect(days[0] == 1_704_153_600)  // 2024-01-02T00:00:00Z
    #expect(days[1] - days[0] == 86400)
    #expect(table.columns[0].column.role == .x)
}

@Test func junkLinesAreSkippedByDetection() throws {
    let text = "Some free text header\nnot a table either\na,b\n1,2\n3,4\n"
    let data = Data(text.utf8)
    let options = TextImporter.detect(data)
    #expect(options.skipLines == 2)
    let table = try TextImporter.read(data, options: options)
    #expect(table.columns.map { $0.column.name } == ["a", "b"])
    #expect(numbers(table, 0) == [1, 3])
}

@Test func latin1BytesDecode() throws {
    // "olé" in Latin-1: o l E9
    var bytes = Data("name,value\n".utf8)
    bytes.append(contentsOf: [0x6F, 0x6C, 0xE9, 0x2C, 0x31, 0x0A])  // "olé,1\n"
    let options = TextImporter.detect(bytes)
    let table = try TextImporter.read(bytes, options: options)
    guard case .text(let names) = table.columns[0].column.values else {
        Issue.record()
        return
    }
    #expect(names == ["olé"])
    #expect(numbers(table, 1) == [1])
}

@Test func unreadableCountForMixedColumn() throws {
    // 1 of 11 non-missing fields is not a number → still numeric, 1 unreadable.
    let body = (0..<10).map { "\($0),v\($0)" }.joined(separator: "\n")
    let table = try importText("x,y\n\(body)\noops,3.5\n")
    #expect(table.columns[0].unreadable == 1)
    let x = numbers(table, 0)
    #expect(x[10].isNaN)
}

@Test func csvExportImportRoundTripsExactly() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 3, columns: 2)
    let values = [0.1, 2.5, -3.75e-4]
    p.tables[t]?.columns[0].values = .number(values)
    p.tables[t]?.columns[1].values = .number(values)
    try p.setColumnName(table: t, column: 0, name: "x")
    try p.setColumnName(table: t, column: 1, name: "y")
    let csv = TextExporter.csv(try #require(p.tables[t]))
    let imported = try importText(csv)
    #expect(numbers(imported, 0) == values)
    #expect(numbers(imported, 1) == values)
}

@Test func latexTableEscapesAndFormats() throws {
    var p = ProjectState()
    let t = try p.addTable(name: "T", rows: 2, columns: 3)
    try p.setColumnName(table: t, column: 0, name: "a_b")
    try p.setColumnName(table: t, column: 1, name: "50%")
    try p.setCell(table: t, column: 0, row: 0, text: "1")
    try p.setCell(table: t, column: 1, row: 0, text: "2")
    let out = LatexTable.export(try #require(p.tables[t]))
    let expected = """
        \\begin{tabular}{lll}
        a\\_b & 50\\% & C \\\\
        \\hline
        1 & 2 &  \\\\
         &  &  \\\\
        \\end{tabular}
        """
    #expect(out == expected + "\n")
}

import DavisCore
import DavisFormula
import Foundation

/// Parses XML `<table>...</table>` and `<matrix>...</matrix>` blocks embedded
/// inside SciDAVis `.sciprj` project files.
enum SciprjTableXML {
    struct ParsedTable {
        var table: Table
        var formulas: [(columnID: UUID, expression: String)]
        var unparsedFormulas: [String]
    }

    static func parseTable(xml: String) throws -> ParsedTable {
        let delegate = TableXMLDelegate()
        let parser = XMLParser(data: Data(xml.utf8))
        parser.delegate = delegate
        guard parser.parse(), let result = delegate.build() else {
            let reason = parser.parserError?.localizedDescription ?? "incomplete <table> element"
            throw SciprjError.xmlParseFailed(reason)
        }
        return result
    }

    static func parseMatrix(xml: String) throws -> Matrix {
        let delegate = MatrixXMLDelegate()
        let parser = XMLParser(data: Data(xml.utf8))
        parser.delegate = delegate
        guard parser.parse(), let mat = delegate.build() else {
            let reason = parser.parserError?.localizedDescription ?? "incomplete <matrix> element"
            throw SciprjError.xmlParseFailed(reason)
        }
        return mat
    }
}

private final class TableXMLDelegate: NSObject, XMLParserDelegate {
    private var tableName = "Table1"
    private var declaredRows = 0
    private var tableClosed = false

    private struct RawCol {
        var name: String
        var type: String
        var mode: String
        var designation: String
        var comment = ""
        var formatChar = "g"
        var digits = 6
        var formula = ""
        var rows: [Int: (String, Bool)] = [:]
    }

    private var cols: [RawCol] = []
    private var inColumn = false
    private var currentElement = ""
    private var currentRowIndex = 0
    private var currentRowInvalid = false
    private var textBuffer = ""

    func parser(
        _ parser: XMLParser, didStartElement elementName: String,
        namespaceURI: String?, qualifiedName qName: String?,
        attributes: [String: String] = [:]
    ) {
        currentElement = elementName
        textBuffer = ""
        switch elementName {
        case "table":
            tableName = attributes["name"] ?? "Table1"
            declaredRows = Int(attributes["rows"] ?? "0") ?? 0
        case "column":
            inColumn = true
            cols.append(RawCol(
                name: attributes["name"] ?? "\(cols.count + 1)",
                type: attributes["type"] ?? "TypeDouble",
                mode: attributes["mode"] ?? "Numeric",
                designation: attributes["plot_designation"] ?? "Y"))
        case "simple_filter":
            if inColumn, !cols.isEmpty, attributes["name"] == "OutputFilter" {
                if let f = attributes["format"] { cols[cols.count - 1].formatChar = f }
                if let d = attributes["digits"].flatMap(Int.init) { cols[cols.count - 1].digits = d }
            }
        case "row":
            currentRowIndex = Int(attributes["index"] ?? "0") ?? 0
            currentRowInvalid = (attributes["invalid"]?.lowercased() == "yes")
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        textBuffer += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let s = String(data: CDATABlock, encoding: .utf8) {
            textBuffer += s
        }
    }

    func parser(
        _ parser: XMLParser, didEndElement elementName: String,
        namespaceURI: String?, qualifiedName qName: String?
    ) {
        switch elementName {
        case "table":
            tableClosed = true
        case "column":
            inColumn = false
        case "comment":
            if inColumn, !cols.isEmpty {
                cols[cols.count - 1].comment = textBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        case "formula":
            if inColumn, !cols.isEmpty {
                let cleaned = textBuffer
                    .replacingOccurrences(of: "%\r\n", with: " ")
                    .replacingOccurrences(of: "%\n", with: " ")
                    .replacingOccurrences(of: "\r\n", with: " ")
                    .replacingOccurrences(of: "\n", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                cols[cols.count - 1].formula = cleaned
            }
        case "row":
            if inColumn, !cols.isEmpty {
                cols[cols.count - 1].rows[currentRowIndex] = (
                    textBuffer.trimmingCharacters(in: .whitespacesAndNewlines),
                    currentRowInvalid
                )
            }
        default:
            break
        }
        currentElement = ""
        textBuffer = ""
    }

    func build() -> SciprjTableXML.ParsedTable? {
        guard tableClosed else { return nil }
        let lastRow = cols.flatMap { $0.rows.keys }.max() ?? -1
        guard lastRow < 10_000_000, declaredRows <= 10_000_000 else { return nil }
        let rowCount = max(0, declaredRows, lastRow + 1)
        var builtCols: [Column] = []
        var formulas: [(UUID, String)] = []
        var unparsed: [String] = []

        for raw in cols {
            let role = mapRole(raw.designation)
            let storage: ColumnValues
            if raw.type == "TypeQString" || raw.mode.lowercased() == "text" {
                var arr = [String](repeating: "", count: rowCount)
                for (idx, pair) in raw.rows where idx >= 0 && idx < rowCount && !pair.1 {
                    arr[idx] = pair.0
                }
                storage = .text(arr)
            } else {
                var arr = [Double](repeating: .nan, count: rowCount)
                for (idx, pair) in raw.rows where idx >= 0 && idx < rowCount && !pair.1 {
                    arr[idx] = Double(pair.0) ?? .nan
                }
                storage = .number(arr)
            }

            let fmt: ColumnFormat
            switch raw.formatChar {
            case "f": fmt = .decimal(places: raw.digits)
            case "e", "E": fmt = .scientific(places: raw.digits)
            default: fmt = .automatic(significant: raw.digits)
            }

            let colID = UUID()
            var col = Column(id: colID, name: raw.name, role: role, values: storage)
            col.format = fmt
            col.comment = raw.comment
            builtCols.append(col)

            if !raw.formula.isEmpty {
                if (try? Formula(raw.formula)) != nil {
                    formulas.append((colID, raw.formula))
                } else {
                    unparsed.append("\(tableName).\(raw.name) formula: \(raw.formula)")
                }
            }
        }

        let table = Table(id: UUID(), name: tableName, columns: builtCols, rowCount: rowCount)
        return SciprjTableXML.ParsedTable(table: table, formulas: formulas, unparsedFormulas: unparsed)
    }

    private func mapRole(_ raw: String) -> ColumnRole {
        switch raw.lowercased() {
        case "x": return .x
        case "y": return .y
        case "z": return .z
        case "xerr": return .xError
        case "yerr": return .yError
        case "label": return .label
        case "none": return .none
        default: return .y
        }
    }
}

private final class MatrixXMLDelegate: NSObject, XMLParserDelegate {
    private var name = "Matrix1"
    private var rows = 0
    private var columns = 0
    private var xFrom = 1.0
    private var xTo = 10.0
    private var yFrom = 1.0
    private var yTo = 10.0
    private var format = ColumnFormat.automatic(significant: 6)
    private var cells: [(Int, Int, Double)] = []
    private var curRow = 0
    private var curCol = 0
    private var textBuffer = ""
    private var closed = false

    func parser(
        _ parser: XMLParser, didStartElement elementName: String,
        namespaceURI: String?, qualifiedName qName: String?,
        attributes: [String: String] = [:]
    ) {
        textBuffer = ""
        switch elementName {
        case "matrix":
            name = attributes["name"] ?? "Matrix1"
            rows = Int(attributes["rows"] ?? "0") ?? 0
            columns = Int(attributes["columns"] ?? "0") ?? 0
        case "coordinates":
            xFrom = Double(attributes["x_start"] ?? "1") ?? 1
            xTo = Double(attributes["x_end"] ?? "10") ?? 10
            yFrom = Double(attributes["y_start"] ?? "1") ?? 1
            yTo = Double(attributes["y_end"] ?? "10") ?? 10
        case "display":
            let digits = Int(attributes["displayed_digits"] ?? "4") ?? 4
            switch attributes["numeric_format"] {
            case "f": format = .decimal(places: digits)
            case "e", "E": format = .scientific(places: digits)
            default: format = .automatic(significant: digits)
            }
        case "cell":
            curRow = Int(attributes["row"] ?? "0") ?? 0
            curCol = Int(attributes["column"] ?? "0") ?? 0
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        textBuffer += string
    }

    func parser(
        _ parser: XMLParser, didEndElement elementName: String,
        namespaceURI: String?, qualifiedName qName: String?
    ) {
        if elementName == "cell" {
            let v = Double(textBuffer.trimmingCharacters(in: .whitespacesAndNewlines)) ?? .nan
            cells.append((curRow, curCol, v))
        } else if elementName == "matrix" {
            closed = true
        }
        textBuffer = ""
    }

    func build() -> Matrix? {
        guard closed, rows > 0, columns > 0 else { return nil }
        let (count, overflow) = rows.multipliedReportingOverflow(by: columns)
        guard !overflow, count <= 10_000_000 else { return nil }
        var values = [Double](repeating: 0, count: count)
        for (r, c, v) in cells where r >= 0 && r < rows && c >= 0 && c < columns {
            values[r * columns + c] = v
        }
        var mat = Matrix(id: UUID(), name: name, rows: rows, columns: columns, values: values)
        mat.xFrom = xFrom
        mat.xTo = xTo
        mat.yFrom = yFrom
        mat.yTo = yTo
        mat.format = format
        return mat
    }
}

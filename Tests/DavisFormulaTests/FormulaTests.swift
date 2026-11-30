import Foundation
import Testing
import DavisFormula
import DavisTestSupport

private struct TestContext: EvaluationContext {
    var columns: [String: [Double]] = [:]
    var textColumns: Set<String> = []
    var tables: [String: [String: [Double]]] = [:]
    var row: Int = 1
    var rowCount: Int

    init(columns: [String: [Double]] = [:], textColumns: Set<String> = [], tables: [String: [String: [Double]]] = [:], row: Int = 1) {
        self.columns = columns
        self.textColumns = textColumns
        self.tables = tables
        self.row = row
        self.rowCount = columns.values.map { $0.count }.max() ?? 0
    }

    func variable(_ name: String) -> Double? {
        if name == "i" { return Double(row) }
        if name == "n" { return Double(rowCount) }
        return nil
    }

    func column(named name: String, row: Int) -> ColumnLookup {
        if textColumns.contains(name) { return .text }
        guard let values = columns[name] else { return .missing }
        guard row >= 1 && row <= values.count else { return .number(.nan) }
        return .number(values[row - 1])
    }

    func tableColumn(table: String, column: String, row: Int) -> ColumnLookup {
        guard let values = tables[table]?[column] else { return .missing }
        guard row >= 1 && row <= values.count else { return .number(.nan) }
        return .number(values[row - 1])
    }

    func cell(i: Int, j: Int) -> Double { .nan }
}

@Test func spreadsheetColumnNamesAndQuotedReferences() throws {
    let context = TestContext(columns: ["A": [3], "E": [4], "quoted\"name": [5]])
    let formula = try Formula("2*col(A) + col(E) + col(\"quoted\"\"name\") + 1")
    try formula.validate(context)
    #expect(formula.references == [.column("A"), .column("E"), .column("quoted\"name")])
    #expect(formula.evaluate(context) == 16)
    #expect(try Formula("1 + 2").evaluate(context) == 3)
}

@Test func formulaIntegerArgumentsFailSafely() throws {
    let context = TestContext(tables: ["T": ["A": [42]]])
    #expect(try Formula("tablecol(\"T\", \"A\", 1.9)").evaluate(context) == 42)
    for source in [
        "tablecol(\"T\", \"A\", 0/0)", "tablecol(\"T\", \"A\", 1e30)",
        "cell(1/0, 1)", "bessel_jn(1, 1e30)", "bessel_yn(1, 0/0)", "bessel_jn_zero(1, 1/0)",
    ] {
        #expect(try Formula(source).evaluate(context).isNaN)
    }
    #expect(try Formula("tablecol(\"T\", \"A\", 2)").evaluate(context).isNaN)
}

@Test func formulaGoldenCasesEvaluateCorrectly() throws {
    for item in Goldens.array("formula.cases") {
        let pair = Goldens.arrayAny(item)
        let source = pair[0] as? String ?? ""
        let expected = Goldens.number(pair[1])
        let formula = try Formula(source)
        Goldens.expectClose(formula.evaluate(TestContext()), expected, rel: 1e-12)
    }
}

@Test func formulaRowCasesEvaluateCorrectly() throws {
    let table = Goldens.object("formula.row_cases.table")
    let columns = [
        "x": Goldens.doubleArray(table["x"]),
        "y": Goldens.doubleArray(table["y"]),
    ]
    for item in Goldens.array("formula.row_cases.cases") {
        let pair = Goldens.arrayAny(item)
        let source = pair[0] as? String ?? ""
        let expectedValues = Goldens.arrayAny(pair[1])
        let formula = try Formula(source)
        for row in 1...4 {
            let value = formula.evaluate(TestContext(columns: columns, row: row))
            if expectedValues[row - 1] is NSNull {
                #expect(value.isNaN)
            } else {
                Goldens.expectClose(value, Goldens.number(expectedValues[row - 1]), rel: 1e-12)
            }
        }
    }
}

private func expectInitError(_ source: String, _ message: String, sourceLocation: SourceLocation = #_sourceLocation) {
    do {
        _ = try Formula(source)
        #expect(Bool(false), "expected an error for \(source)", sourceLocation: sourceLocation)
    } catch let error as FormulaError {
        #expect(error.message == message, sourceLocation: sourceLocation)
    } catch {
        #expect(Bool(false), "wrong error type for \(source)", sourceLocation: sourceLocation)
    }
}

private func expectValidationError(_ source: String, _ message: String, context: TestContext,
                                   sourceLocation: SourceLocation = #_sourceLocation) {
    do {
        let formula = try Formula(source)
        try formula.validate(context)
        #expect(Bool(false), "expected a validation error for \(source)", sourceLocation: sourceLocation)
    } catch let error as FormulaError {
        #expect(error.message == message, sourceLocation: sourceLocation)
    } catch {
        #expect(Bool(false), "wrong error type for \(source)", sourceLocation: sourceLocation)
    }
}

@Test func formulaErrorsHaveExactMessages() {
    expectInitError("1+", "The expression ends too soon.")
    expectInitError("(1+2", "A closing parenthesis is missing.")
    expectInitError("1 2", "Unexpected \"2\".")
    expectInitError("sine(1)", "Unknown function \"sine\". Did you mean \"sin\"?")
    expectInitError("sin()", "\"sin\" takes 1 argument; 0 were given.")
    expectValidationError("foo+1", "Unknown name \"foo\".", context: TestContext())
    expectValidationError("col(\"nope\")", "There is no column \"nope\" in this table.", context: TestContext())
    expectValidationError("col(\"label\")", "Column \"label\" holds text and cannot be used in a formula.",
                          context: TestContext(textColumns: ["label"]))
}

@Test func everyLegacyFunctionIsDocumented() {
    let names = "abs acos acosh asin asinh atan atanh avg bessel_j0 bessel_j1 bessel_jn bessel_jn_zero bessel_y0 bessel_y1 bessel_yn beta ceil cos cosh erf erfc erfz erfq exp floor gamma gammaln hazard ln log log10 log2 min max mod pow rint sign sin sinh sqrt sum tan tanh w0 wm1".split(separator: " ").map(String.init)
    #expect(names.count == 46)
    for name in names {
        let entry = FunctionLibrary.byName[name]
        #expect(entry != nil)
        if let entry {
            #expect(!entry.signature.isEmpty)
            #expect(!entry.summary.isEmpty)
            #expect(!entry.example.isEmpty)
        }
    }
}

@Test func formulaReferencesColumnsAndTables() throws {
    let formula = try Formula("col(\"x\")*y + tablecol(\"T\",\"z\")")
    #expect(formula.references == [.column("x"), .column("y"), .tableColumn(table: "T", column: "z")])
}

@Test func editDistanceSuggestionIsLimited() {
    #expect(Suggestions.nearest("sine", in: ["sin", "cos"]) == "sin")
    #expect(Suggestions.nearest("abcdef", in: ["sin"]) == nil)
}

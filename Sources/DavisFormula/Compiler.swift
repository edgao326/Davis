import Foundation

public enum ColumnLookup {
    case number(Double)
    case text
    case missing
}

public protocol EvaluationContext {
    func variable(_ name: String) -> Double?
    func column(named name: String, row: Int) -> ColumnLookup
    func tableColumn(table: String, column: String, row: Int) -> ColumnLookup
    func cell(i: Int, j: Int) -> Double
    var row: Int { get }
    var rowCount: Int { get }
}

enum Compiler {
    static func validateFunctions(_ node: FormulaNode) throws {
        switch node.kind {
        case .number, .string, .name:
            return
        case .unary(_, let operand):
            try validateFunctions(operand)
        case .binary(_, let left, let right):
            try validateFunctions(left)
            try validateFunctions(right)
        case .ternary(let condition, let yes, let no):
            try validateFunctions(condition)
            try validateFunctions(yes)
            try validateFunctions(no)
        case .call(let name, let arguments):
            guard let entry = FunctionLibrary.byName[name] else {
                var message = "Unknown function \"\(name)\"."
                if let suggestion = Suggestions.nearest(name, in: FunctionLibrary.all.map { $0.name }) {
                    message += " Did you mean \"\(suggestion)\"?"
                }
                throw FormulaError(message, range: node.range)
            }
            if !entry.arity.accepts(arguments.count) {
                throw FormulaError(arityMessage(name: name, arity: entry.arity, count: arguments.count), range: node.range)
            }
            for argument in arguments { try validateFunctions(argument) }
        }
    }

    static func compile(_ node: FormulaNode) -> (EvaluationContext) -> Double {
        switch node.kind {
        case .number(let value):
            return { _ in value }
        case .string:
            return { _ in .nan }
        case .name(let name):
            return { context in
                if let constant = constant(name) { return constant }
                if let value = context.variable(name) { return value }
                switch context.column(named: name, row: context.row) {
                case .number(let value): return value
                case .text, .missing: return .nan
                }
            }
        case .unary(let operatorText, let operand):
            let evaluateOperand = compile(operand)
            return { context in
                let value = evaluateOperand(context)
                switch operatorText {
                case "-": return -value
                case "+": return value
                default: return truth(value) ? 0 : 1
                }
            }
        case .binary(let operatorText, let left, let right):
            let evaluateLeft = compile(left)
            let evaluateRight = compile(right)
            return { context in
                if operatorText == "&&" {
                    return truth(evaluateLeft(context)) && truth(evaluateRight(context)) ? 1 : 0
                }
                if operatorText == "||" {
                    return truth(evaluateLeft(context)) || truth(evaluateRight(context)) ? 1 : 0
                }
                let a = evaluateLeft(context)
                let b = evaluateRight(context)
                switch operatorText {
                case "+": return a + b
                case "-": return a - b
                case "*": return a * b
                case "/": return a / b
                case "^": return pow(a, b)
                case "==": return a == b ? 1 : 0
                case "!=": return a != b ? 1 : 0
                case "<": return a < b ? 1 : 0
                case "<=": return a <= b ? 1 : 0
                case ">": return a > b ? 1 : 0
                case ">=": return a >= b ? 1 : 0
                default: return .nan
                }
            }
        case .ternary(let condition, let yes, let no):
            let evaluateCondition = compile(condition)
            let evaluateYes = compile(yes)
            let evaluateNo = compile(no)
            return { context in
                truth(evaluateCondition(context)) ? evaluateYes(context) : evaluateNo(context)
            }
        case .call(let name, let arguments):
            if name == "col" { return compileColumn(arguments) }
            if name == "tablecol" { return compileTableColumn(arguments) }
            guard let entry = FunctionLibrary.byName[name] else { return { _ in .nan } }
            let compiledArguments = arguments.map { compile($0) }
            return { context in
                entry.implementation(compiledArguments.map { $0(context) }, context)
            }
        }
    }

    static func constant(_ name: String) -> Double? {
        switch name {
        case "pi", "PI", "Pi", "_pi": return .pi
        case "e", "E", "_e": return exp(1)
        default: return nil
        }
    }

    private static func truth(_ value: Double) -> Bool {
        value != 0 && !value.isNaN
    }

    static func columnName(_ argument: FormulaNode) -> String? {
        switch argument.kind {
        case .string(let name), .name(let name): return name
        case .number(let value): return Int(exactly: value.rounded(.towardZero)).map(String.init)
        default: return nil
        }
    }

    private static func compileColumn(_ arguments: [FormulaNode]) -> (EvaluationContext) -> Double {
        let name = columnName(arguments[0])
        let evaluateName = compile(arguments[0])
        let rowArgument = arguments.count > 1 ? compile(arguments[1]) : nil
        return { context in
            guard let name = name ?? Int(exactly: evaluateName(context).rounded(.towardZero)).map(String.init)
            else { return .nan }
            let row = rowArgument.map { Int(exactly: $0(context).rounded(.towardZero)) } ?? context.row
            guard let row else { return .nan }
            switch context.column(named: name, row: row) {
            case .number(let value): return value
            case .text, .missing: return .nan
            }
        }
    }

    private static func compileTableColumn(_ arguments: [FormulaNode]) -> (EvaluationContext) -> Double {
        let rowArgument = arguments.count > 2 ? compile(arguments[2]) : nil
        return { context in
            guard case .string(let table) = arguments[0].kind,
                  case .string(let column) = arguments[1].kind else { return .nan }
            let row = rowArgument.map { Int(exactly: $0(context).rounded(.towardZero)) } ?? context.row
            guard let row else { return .nan }
            switch context.tableColumn(table: table, column: column, row: row) {
            case .number(let value): return value
            case .text, .missing: return .nan
            }
        }
    }

    private static func arityMessage(name: String, arity: FunctionArity, count: Int) -> String {
        switch arity {
        case .fixed(let expected):
            let noun = expected == 1 ? "argument" : "arguments"
            return "\"\(name)\" takes \(expected) \(noun); \(count) were given."
        case .variadic(let minimum):
            return "\"\(name)\" takes at least \(minimum) argument; \(count) were given."
        case .range(let minimum, let maximum):
            return "\"\(name)\" takes \(minimum) to \(maximum) arguments; \(count) were given."
        }
    }
}

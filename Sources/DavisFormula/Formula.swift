import Foundation

public enum FormulaReference: Hashable {
    case column(String)
    case tableColumn(table: String, column: String)
}

public struct Formula {
    public var source: String
    public var references: Set<FormulaReference>
    private let root: FormulaNode
    private let program: (EvaluationContext) -> Double

    public init(_ source: String) throws {
        self.source = source
        let tokens = try Lexer.tokens(source)
        let parser = FormulaParser(tokens: tokens)
        let root = try parser.parse()
        try Compiler.validateFunctions(root)
        self.root = root
        self.program = Compiler.compile(root)
        self.references = Formula.collectReferences(root)
    }

    public func evaluate(_ context: EvaluationContext) -> Double {
        program(context)
    }

    public func validate(_ context: EvaluationContext) throws {
        try validateNames(root, context: context)
    }

    private func validateNames(_ node: FormulaNode, context: EvaluationContext) throws {
        switch node.kind {
        case .number, .string:
            return
        case .name(let name):
            if Compiler.constant(name) != nil || context.variable(name) != nil { return }
            switch context.column(named: name, row: context.row) {
            case .number: return
            case .text:
                throw FormulaError("Column \"\(name)\" holds text and cannot be used in a formula.", range: node.range)
            case .missing:
                throw FormulaError("Unknown name \"\(name)\".", range: node.range)
            }
        case .unary(_, let operand):
            try validateNames(operand, context: context)
        case .binary(_, let left, let right):
            try validateNames(left, context: context)
            try validateNames(right, context: context)
        case .ternary(let condition, let yes, let no):
            try validateNames(condition, context: context)
            try validateNames(yes, context: context)
            try validateNames(no, context: context)
        case .call(let name, let arguments):
            if name == "col", let first = arguments.first, let column = Compiler.columnName(first) {
                switch context.column(named: column, row: context.row) {
                case .number: break
                case .text:
                    throw FormulaError("Column \"\(column)\" holds text and cannot be used in a formula.", range: first.range)
                case .missing:
                    throw FormulaError("There is no column \"\(column)\" in this table.", range: first.range)
                }
            }
            if name == "tablecol", arguments.count >= 2,
               case .string(let table) = arguments[0].kind,
               case .string(let column) = arguments[1].kind {
                switch context.tableColumn(table: table, column: column, row: context.row) {
                case .number: break
                case .text:
                    throw FormulaError("Column \"\(column)\" holds text and cannot be used in a formula.", range: arguments[1].range)
                case .missing:
                    throw FormulaError("There is no column \"\(column)\" in table \"\(table)\".", range: arguments[1].range)
                }
            }
            let inputs = name == "col" && arguments.first.flatMap(Compiler.columnName) != nil
                ? arguments.dropFirst() : arguments[...]
            for argument in inputs { try validateNames(argument, context: context) }
        }
    }

    private static func collectReferences(_ node: FormulaNode) -> Set<FormulaReference> {
        var result: Set<FormulaReference> = []
        collect(node, into: &result)
        return result
    }

    private static func collect(_ node: FormulaNode, into result: inout Set<FormulaReference>) {
        switch node.kind {
        case .number, .string:
            return
        case .name(let name):
            if Compiler.constant(name) == nil && name != "i" && name != "n" {
                result.insert(.column(name))
            }
        case .unary(_, let operand):
            collect(operand, into: &result)
        case .binary(_, let left, let right):
            collect(left, into: &result)
            collect(right, into: &result)
        case .ternary(let condition, let yes, let no):
            collect(condition, into: &result)
            collect(yes, into: &result)
            collect(no, into: &result)
        case .call(let name, let arguments):
            if name == "col", let first = arguments.first, let column = Compiler.columnName(first) {
                result.insert(.column(column))
                for argument in arguments.dropFirst() { collect(argument, into: &result) }
                return
            }
            if name == "tablecol", arguments.count >= 2,
               case .string(let table) = arguments[0].kind,
               case .string(let column) = arguments[1].kind {
                result.insert(.tableColumn(table: table, column: column))
            }
            for argument in arguments { collect(argument, into: &result) }
        }
    }
}

import Foundation

final class FormulaParser {
    private let tokens: [FormulaToken]
    private var index = 0

    init(tokens: [FormulaToken]) {
        self.tokens = tokens
    }

    func parse() throws -> FormulaNode {
        let node = try expression()
        if current.kind != .end {
            throw FormulaError("Unexpected \"\(current.text)\".", range: current.range)
        }
        return node
    }

    private var current: FormulaToken { tokens[index] }

    private func advance() {
        if index + 1 < tokens.count { index += 1 }
    }

    private func match(_ symbol: String) -> Bool {
        guard current.kind == .symbol(symbol) else { return false }
        advance()
        return true
    }

    private func expression() throws -> FormulaNode {
        let condition = try orExpression()
        if match("?") {
            let yes = try expression()
            guard match(":") else {
                if current.kind == .end {
                    throw FormulaError("The expression ends too soon.", range: current.range)
                }
                throw FormulaError("Unexpected \"\(current.text)\".", range: current.range)
            }
            let no = try expression()
            return FormulaNode(kind: .ternary(condition, yes, no), range: condition.range.lowerBound..<no.range.upperBound)
        }
        return condition
    }

    private func orExpression() throws -> FormulaNode {
        var node = try andExpression()
        while match("||") {
            let right = try andExpression()
            node = FormulaNode(kind: .binary("||", node, right), range: node.range.lowerBound..<right.range.upperBound)
        }
        return node
    }

    private func andExpression() throws -> FormulaNode {
        var node = try comparison()
        while match("&&") {
            let right = try comparison()
            node = FormulaNode(kind: .binary("&&", node, right), range: node.range.lowerBound..<right.range.upperBound)
        }
        return node
    }

    private func comparison() throws -> FormulaNode {
        let node = try additive()
        for operatorText in ["==", "!=", "<", "<=", ">", ">="] {
            if match(operatorText) {
                let right = try additive()
                return FormulaNode(kind: .binary(operatorText, node, right), range: node.range.lowerBound..<right.range.upperBound)
            }
        }
        return node
    }

    private func additive() throws -> FormulaNode {
        var node = try multiplicative()
        while true {
            if match("+") {
                let right = try multiplicative()
                node = FormulaNode(kind: .binary("+", node, right), range: node.range.lowerBound..<right.range.upperBound)
            } else if match("-") {
                let right = try multiplicative()
                node = FormulaNode(kind: .binary("-", node, right), range: node.range.lowerBound..<right.range.upperBound)
            } else {
                return node
            }
        }
    }

    private func multiplicative() throws -> FormulaNode {
        var node = try unary()
        while true {
            if match("*") {
                let right = try unary()
                node = FormulaNode(kind: .binary("*", node, right), range: node.range.lowerBound..<right.range.upperBound)
            } else if match("/") {
                let right = try unary()
                node = FormulaNode(kind: .binary("/", node, right), range: node.range.lowerBound..<right.range.upperBound)
            } else {
                return node
            }
        }
    }

    private func unary() throws -> FormulaNode {
        for operatorText in ["-", "+", "!"] {
            if match(operatorText) {
                let operand = try unary()
                return FormulaNode(kind: .unary(operatorText, operand), range: operand.range.lowerBound - 1..<operand.range.upperBound)
            }
        }
        return try power()
    }

    private func power() throws -> FormulaNode {
        let base = try primary()
        if match("^") {
            let exponent = try unary()
            return FormulaNode(kind: .binary("^", base, exponent), range: base.range.lowerBound..<exponent.range.upperBound)
        }
        return base
    }

    private func primary() throws -> FormulaNode {
        switch current.kind {
        case .number(let value):
            let range = current.range
            advance()
            return FormulaNode(kind: .number(value), range: range)
        case .string(let value):
            let range = current.range
            advance()
            return FormulaNode(kind: .string(value), range: range)
        case .name(let name):
            let nameRange = current.range
            advance()
            if match("(") {
                var arguments: [FormulaNode] = []
                if current.kind != .symbol(")") {
                    while true {
                        arguments.append(try expression())
                        if !match(",") { break }
                    }
                }
                guard match(")") else {
                    if current.kind == .end {
                        throw FormulaError("A closing parenthesis is missing.", range: current.range)
                    }
                    throw FormulaError("Unexpected \"\(current.text)\".", range: current.range)
                }
                return FormulaNode(kind: .call(name, arguments), range: nameRange.lowerBound..<current.range.lowerBound)
            }
            return FormulaNode(kind: .name(name), range: nameRange)
        case .symbol("("):
            let start = current.range.lowerBound
            advance()
            let node = try expression()
            guard match(")") else {
                if current.kind == .end {
                    throw FormulaError("A closing parenthesis is missing.", range: start..<current.range.upperBound)
                }
                throw FormulaError("Unexpected \"\(current.text)\".", range: current.range)
            }
            return FormulaNode(kind: node.kind, range: start..<current.range.lowerBound)
        case .end:
            throw FormulaError("The expression ends too soon.", range: current.range)
        default:
            throw FormulaError("Unexpected \"\(current.text)\".", range: current.range)
        }
    }
}

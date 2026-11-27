import Foundation

enum FormulaTokenKind: Equatable {
    case number(Double)
    case string(String)
    case name(String)
    case symbol(String)
    case end
}

struct FormulaToken {
    var kind: FormulaTokenKind
    var text: String
    var range: Range<Int>
}

enum Lexer {
    static func tokens(_ source: String) throws -> [FormulaToken] {
        let characters = Array(source)
        var tokens: [FormulaToken] = []
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character.isWhitespace {
                index += 1
                continue
            }
            let start = index
            func token(_ kind: FormulaTokenKind, end: Int) -> FormulaToken {
                FormulaToken(kind: kind, text: String(characters[start..<end]), range: start..<end)
            }

            if character.isNumber || (character == "." && index + 1 < characters.count && characters[index + 1].isNumber) {
                var end = index
                while end < characters.count && characters[end].isNumber { end += 1 }
                if end < characters.count && characters[end] == "." {
                    var afterDot = end + 1
                    while afterDot < characters.count && characters[afterDot].isNumber { afterDot += 1 }
                    if afterDot > end + 1 { end = afterDot }
                }
                if end < characters.count && (characters[end] == "e" || characters[end] == "E") {
                    var exponent = end + 1
                    if exponent < characters.count && (characters[exponent] == "+" || characters[exponent] == "-") { exponent += 1 }
                    var digits = exponent
                    while digits < characters.count && characters[digits].isNumber { digits += 1 }
                    if digits > exponent { end = digits }
                }
                let text = String(characters[index..<end])
                guard let value = Double(text) else {
                    throw FormulaError("Unexpected \"\(text)\".", range: index..<end)
                }
                tokens.append(token(.number(value), end: end))
                index = end
                continue
            }

            if character == "\"" {
                var end = index + 1
                var value = ""
                while end < characters.count {
                    if characters[end] == "\"" {
                        guard end + 1 < characters.count, characters[end + 1] == "\"" else { break }
                        end += 1
                    }
                    value.append(characters[end])
                    end += 1
                }
                if end >= characters.count {
                    throw FormulaError("The expression ends too soon.", range: start..<characters.count)
                }
                tokens.append(FormulaToken(kind: .string(value), text: String(characters[start...end]), range: start..<(end + 1)))
                index = end + 1
                continue
            }

            if character.isLetter || character == "_" {
                var end = index + 1
                while end < characters.count && (characters[end].isLetter || characters[end].isNumber || characters[end] == "_") {
                    end += 1
                }
                let text = String(characters[index..<end])
                tokens.append(FormulaToken(kind: .name(text), text: text, range: index..<end))
                index = end
                continue
            }

            if index + 1 < characters.count {
                let pair = String(characters[index...(index + 1)])
                if ["||", "&&", "==", "!=", "<=", ">="].contains(pair) {
                    tokens.append(FormulaToken(kind: .symbol(pair), text: pair, range: index..<(index + 2)))
                    index += 2
                    continue
                }
            }
            if ["?", ":", "(", ")", ",", "+", "-", "*", "/", "^", "!", "<", ">"].contains(character) {
                let text = String(character)
                tokens.append(FormulaToken(kind: .symbol(text), text: text, range: index..<(index + 1)))
                index += 1
                continue
            }
            throw FormulaError("Unexpected \"\(character)\".", range: index..<(index + 1))
        }
        tokens.append(FormulaToken(kind: .end, text: "", range: characters.count..<characters.count))
        return tokens
    }
}

import Foundation

indirect enum FormulaNodeKind {
    case number(Double)
    case string(String)
    case name(String)
    case unary(String, FormulaNode)
    case binary(String, FormulaNode, FormulaNode)
    case ternary(FormulaNode, FormulaNode, FormulaNode)
    case call(String, [FormulaNode])
}

struct FormulaNode {
    var kind: FormulaNodeKind
    var range: Range<Int>
}

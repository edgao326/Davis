import Foundation

/// Statistics over the numeric, unmasked, non-empty cells of the grid
/// selection (UI §7): shown in the status bar's right slot, click copies.
public struct SelectionStatistics: Equatable {
    public var n: Int
    public var mean: Double
    public var sd: Double
    public var min: Double
    public var max: Double
    public var sum: Double

    /// nil when no numeric values are in the selection.
    public init?(values: [Double]) {
        let clean = values.filter { !$0.isNaN }
        guard !clean.isEmpty else { return nil }
        n = clean.count
        sum = clean.reduce(0, +)
        mean = sum / Double(n)
        let m = mean
        let variance =
            n > 1
            ? clean.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(n - 1)
            : 0
        sd = variance.squareRoot()
        min = clean.min() ?? 0
        max = clean.max() ?? 0
    }

    /// The status-bar line: "n 9   mean 5.18889   sd 2.07933   …".
    public var summary: String {
        func f(_ value: Double) -> String {
            CellFormatter.display(value, format: .automatic(significant: 4))
        }
        return "n \(n)   mean \(f(mean))   sd \(f(sd))"
            + "   min \(f(min))   max \(f(max))   sum \(f(sum))"
    }

    /// What clicking the statistics copies (ASCII numbers, separated by tabs).
    public var copyText: String {
        func f(_ value: Double) -> String {
            CellFormatter.editable(value, format: .automatic(significant: 6))
        }
        return [f(mean), f(sd), f(min), f(max), f(sum)].joined(separator: "\t")
    }
}

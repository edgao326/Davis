import AppKit
import DavisCore
import Foundation

extension FigureCanvasNSView {
    public override func isAccessibilityElement() -> Bool { true }

    public override func accessibilityRole() -> NSAccessibility.Role? { .image }

    public override func accessibilityLabel() -> String? {
        guard let fig = project.state.figures[figureID] else {
            return String(localized: "Empty figure")
        }
        let layers = fig.layers.count
        let seriesCount = fig.layers.reduce(0) { $0 + $1.series.count }
        let titles = fig.layers.compactMap { $0.title.isEmpty ? nil : $0.title }.joined(separator: ", ")
        var summary = "\(fig.name): \(layers) \(layers == 1 ? "layer" : "layers"), \(seriesCount) \(seriesCount == 1 ? "series" : "series")"
        if !titles.isEmpty {
            summary += " (\(titles))"
        }
        return summary
    }
}

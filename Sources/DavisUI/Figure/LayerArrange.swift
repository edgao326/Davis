import DavisCore
import Foundation

/// Layer arrangement presets for multi-layer figures (UI §8.4, part-3 M6).
public enum LayerArrangement: String, CaseIterable, Identifiable {
    case twoStacked = "2 Stacked"
    case twoSideBySide = "2 Side by Side"
    case grid2x2 = "2 × 2"
    case onePerSeries = "One per Series"

    public var id: String { rawValue }
}

public enum LayerArrange {
    /// Returns normalized `UnitRect` frames for `rows × cols` equal panels separated by `gap`.
    public static func gridFrames(rows: Int, cols: Int, gap: Double = 0.04) -> [UnitRect] {
        guard rows > 0, cols > 0 else { return [] }
        let w = (1.0 - gap * Double(cols - 1)) / Double(cols)
        let h = (1.0 - gap * Double(rows - 1)) / Double(rows)
        var frames: [UnitRect] = []
        // Row 0 is top row (highest y in bottom-left figure coordinates).
        for r in 0..<rows {
            let y = Double(rows - 1 - r) * (h + gap)
            for c in 0..<cols {
                let x = Double(c) * (w + gap)
                frames.append(UnitRect(x: x, y: y, width: w, height: h))
            }
        }
        return frames
    }

    /// Applies an arrangement preset to `figure` (creating or splitting layers as needed).
    public static func apply(_ preset: LayerArrangement, to figure: inout Figure, gap: Double = 0.04) {
        switch preset {
        case .twoStacked:
            ensureLayerCount(2, in: &figure)
            let frames = gridFrames(rows: 2, cols: 1, gap: gap)
            for i in 0..<min(figure.layers.count, frames.count) {
                figure.layers[i].frame = frames[i]
            }
        case .twoSideBySide:
            ensureLayerCount(2, in: &figure)
            let frames = gridFrames(rows: 1, cols: 2, gap: gap)
            for i in 0..<min(figure.layers.count, frames.count) {
                figure.layers[i].frame = frames[i]
            }
        case .grid2x2:
            ensureLayerCount(4, in: &figure)
            let frames = gridFrames(rows: 2, cols: 2, gap: gap)
            for i in 0..<min(figure.layers.count, frames.count) {
                figure.layers[i].frame = frames[i]
            }
        case .onePerSeries:
            let allSeries = figure.layers.flatMap(\.series)
            guard !allSeries.isEmpty else { return }
            let baseLayer = figure.layers.first ?? Layer(id: UUID())
            let cols = allSeries.count <= 2 ? allSeries.count : 2
            let rows = allSeries.count / cols + (allSeries.count % cols == 0 ? 0 : 1)
            let frames = gridFrames(rows: rows, cols: cols, gap: gap)
            figure.layers = allSeries.enumerated().map { idx, series in
                var layer = baseLayer
                layer.id = UUID()
                layer.series = [series]
                layer.frame = frames[idx]
                return layer
            }
        }
        figure.revision &+= 1
    }

    static func stackHistograms(in figure: inout Figure, table: DavisCore.Table) {
        guard let base = figure.layers.first else { return }
        let count = Double(base.series.count)
        let frames = gridFrames(rows: base.series.count, cols: 1, gap: min(0.04, 0.08 / count))
        figure.height *= max(1, count / 2)
        figure.layers = zip(base.series, frames).enumerated().map { index, pair in
            let (series, frame) = pair
            var layer = base
            if index != 0 {
                layer.id = UUID()
                layer.title = ""
            }
            layer.series = [series]
            layer.frame = frame
            layer.legend.visible = false
            layer.bottom.title = PlotFactory.defaultAxisTitles(of: series, in: table).bottom ?? ""
            return layer
        }
    }

    private static func ensureLayerCount(_ count: Int, in figure: inout Figure) {
        while figure.layers.count < count {
            figure.layers.append(Layer(id: UUID(), theme: figure.themeName.map { FigureTheme.named($0) }))
        }
    }
}

import CoreGraphics
import DavisCore
import Foundation

/// Builds a flat `Scene` display list from a `Figure` and `DataProvider` (architecture §11).
public enum SceneBuilder {
    public static func build(
        _ figure: Figure, data: DataProvider, theme: FigureTheme = .plain
    ) -> Scene {
        let size = CGSize(width: figure.width, height: figure.height)
        var items: [SceneItem] = []

        // Page background.
        items.append(
            SceneItem(
                element: .figure,
                shape: .path(.rect(CGRect(origin: .zero, size: size))),
                fill: figure.background))

        if let plot = figure.plot3D {
            appendPlot3D(plot, figure: figure, data: data, theme: theme, size: size, into: &items)
            return Scene(size: size, items: items)
        }

        let layouts = FigureLayout.compute(figure, data: data, theme: theme)
        var geometries: [LayerGeometry] = []

        for (layer, layout) in zip(figure.layers, layouts) {
            if let fill = layer.plotFill {
                items.append(
                    SceneItem(
                        element: .layer(layer.id),
                        shape: .path(.rect(layout.plotRect)),
                        fill: fill))
            }

            let isPieOnly = !layer.series.isEmpty && layer.series.filter(\.visible).allSatisfy { $0.kind == .pie }
            if !isPieOnly {
                appendAxesAndGrids(
                    layer: layer, layout: layout, figure: figure, theme: theme, into: &items)
            } else if !layer.title.isEmpty {
                let block = LabelMarkup.parse(
                    layer.title, font: layer.titleFont, fontSize: figure.baseFontSize + 1,
                    fontFamily: figure.fontFamily, color: theme.ink)
                items.append(
                    SceneItem(
                        element: .layerTitle(layer.id),
                        shape: .text(
                            block,
                            anchor: CGPoint(x: layout.plotRect.midX, y: layout.plotRect.maxY + 8),
                            alignment: TextAlignment(horizontal: .center, vertical: .bottom),
                            angle: 0)))
            }
            appendSeries(
                layer: layer, layout: layout, figure: figure, data: data, theme: theme, into: &items)
            appendLegend(
                layer: layer, layout: layout, figure: figure, data: data, theme: theme, into: &items)
            appendAnnotations(
                layer: layer, layout: layout, figure: figure, theme: theme, into: &items)

            geometries.append(
                LayerGeometry(
                    layerID: layer.id,
                    frameRect: layout.frameRect,
                    plotRect: layout.plotRect,
                    bottom: layout.bottomMap,
                    left: layout.leftMap,
                    top: layout.topMap,
                    right: layout.rightMap))
        }

        return Scene(size: size, items: items, layers: geometries)
    }
}

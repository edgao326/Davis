import CoreGraphics
import DavisCore
import Foundation
import ImageIO

extension SceneBuilder {
    static func appendAnnotations(
        layer: Layer, layout: LayerLayout, figure: Figure, theme: FigureTheme,
        into items: inout [SceneItem]
    ) {
        let plot = layout.plotRect
        for ann in layer.annotations {
            switch ann {
            case .text(let t):
                let pt = annotationPoint(
                    x: t.x, y: t.y, pageCoordinates: t.pageCoordinates,
                    figure: figure, layout: layout)
                guard let pt else { continue }
                let block = LabelMarkup.parse(
                    t.text, fontSize: figure.baseFontSize,
                    fontFamily: figure.fontFamily, color: theme.ink)
                items.append(
                    SceneItem(
                        element: .annotation(layer: layer.id, id: t.id),
                        shape: .text(
                            block, anchor: pt,
                            alignment: TextAlignment(horizontal: .leading, vertical: .baseline),
                            angle: 0),
                        clip: t.pageCoordinates ? nil : plot))

            case .line(let l):
                guard
                    let p1 = annotationPoint(
                        x: l.x1, y: l.y1, pageCoordinates: l.pageCoordinates,
                        figure: figure, layout: layout),
                    let p2 = annotationPoint(
                        x: l.x2, y: l.y2, pageCoordinates: l.pageCoordinates,
                        figure: figure, layout: layout)
                else { continue }
                var path = ScenePath()
                path.move(to: p1)
                path.line(to: p2)
                if l.arrowHead {
                    let dx = p2.x - p1.x
                    let dy = p2.y - p1.y
                    if hypot(dx, dy) > 1e-3 {
                        let a = atan2(dy, dx)
                        let headLen: CGFloat = 7
                        let spread: CGFloat = 0.42
                        path.move(to: CGPoint(
                            x: p2.x - headLen * cos(a - spread),
                            y: p2.y - headLen * sin(a - spread)))
                        path.line(to: p2)
                        path.line(to: CGPoint(
                            x: p2.x - headLen * cos(a + spread),
                            y: p2.y - headLen * sin(a + spread)))
                    }
                }
                items.append(
                    SceneItem(
                        element: .annotation(layer: layer.id, id: l.id),
                        shape: .path(path),
                        stroke: StrokeStyle(
                            color: theme.ink, width: theme.lineWidth,
                            lineJoin: .round, lineCap: .round),
                        clip: l.pageCoordinates ? nil : plot))

            case .image(let img):
                guard !img.data.isEmpty,
                    let src = CGImageSourceCreateWithData(img.data as CFData, nil),
                    let cg = CGImageSourceCreateImageAtIndex(src, 0, nil),
                    let p1 = annotationPoint(
                        x: img.x, y: img.y, pageCoordinates: img.pageCoordinates,
                        figure: figure, layout: layout),
                    let p2 = annotationPoint(
                        x: img.x + img.width, y: img.y + img.height,
                        pageCoordinates: img.pageCoordinates,
                        figure: figure, layout: layout)
                else { continue }
                let rect = CGRect(
                    x: min(p1.x, p2.x), y: min(p1.y, p2.y),
                    width: abs(p2.x - p1.x), height: abs(p2.y - p1.y))
                items.append(
                    SceneItem(
                        element: .annotation(layer: layer.id, id: img.id),
                        shape: .image(cg, rect),
                        clip: img.pageCoordinates ? nil : plot))
            }
        }
    }

    private static func annotationPoint(
        x: Double, y: Double, pageCoordinates: Bool, figure: Figure, layout: LayerLayout
    ) -> CGPoint? {
        if pageCoordinates {
            return CGPoint(x: CGFloat(x) * CGFloat(figure.width), y: CGFloat(y) * CGFloat(figure.height))
        }
        guard let px = layout.bottomMap.toPlot(x), let py = layout.leftMap.toPlot(y) else {
            return nil
        }
        return CGPoint(x: px, y: py)
    }
}

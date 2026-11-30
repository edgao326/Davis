import CoreGraphics
import DavisCore
import DavisNumerics
import DavisPlot
import Foundation
import Testing

@Suite("MatrixPlotTests")
struct MatrixPlotTests {
    @Test func extremeMatrixColorRangesStaySafe() {
        let matrix = Matrix(id: UUID(), name: "Extreme", rows: 1, columns: 2,
            values: [-.greatestFiniteMagnitude, .greatestFiniteMagnitude])
        #expect(ColorMaps.image(for: matrix, mapName: "gray", quantizedLevels: .max) != nil)
        #expect(ColorMaps.image(for: matrix, mapName: "gray", minOverride: .nan) == nil)
        #expect(ColorMaps.colorBarImage(mapName: "gray", height: .max) == nil)
        let levels = SceneBuilder.contourLevels(min: -.greatestFiniteMagnitude, max: .greatestFiniteMagnitude, count: .max)
        #expect(!levels.isEmpty && levels.count <= 256 && levels.allSatisfy { $0.isFinite })
        #expect(SceneBuilder.contourLevels(min: 0, max: .infinity, count: 5).isEmpty)
    }
    @Test func colorMapStopsAtZeroHalfAndOneMatchReference() throws {
        for name in ColorMaps.allNames {
            let stops = ColorMaps.stops(named: name)
            #expect(stops.count == 17)
            let c0 = ColorMaps.color(named: name, t: 0.0)
            let cHalf = ColorMaps.color(named: name, t: 0.5)
            let c1 = ColorMaps.color(named: name, t: 1.0)
            #expect(c0.hex == stops[0].hex)
            #expect(cHalf.hex == stops[8].hex)
            #expect(c1.hex == stops[16].hex)
        }
    }

    @Test func twoByTwoMatrixHeatmapFillsPlotInRightOrientation() throws {
        var state = ProjectState()
        let mid = try state.addMatrix(name: "M", rows: 2, columns: 2)
        // Row 0 ("row 1", y = yFrom = 0): [0.0, 1.0] -> bottom-left = black, bottom-right = white
        // Row 1 ("row 2", y = yTo   = 1): [0.5, 0.5] -> top-left = mid-gray, top-right = mid-gray
        state.matrices[mid]?.xFrom = 0
        state.matrices[mid]?.xTo = 1
        state.matrices[mid]?.yFrom = 0
        state.matrices[mid]?.yTo = 1
        state.matrices[mid]?.values = [0.0, 1.0, 0.5, 0.5]

        var fig = Figure(id: UUID(), name: "HM")
        fig.layers[0].bottom.autoRange = false
        fig.layers[0].bottom.min = 0
        fig.layers[0].bottom.max = 1
        fig.layers[0].left.autoRange = false
        fig.layers[0].left.min = 0
        fig.layers[0].left.max = 1
        var s = Series(id: UUID(), label: "M", kind: .grayscale, source: .matrix(mid))
        s.style.colorMap.name = "gray"
        fig.layers[0].series = [s]

        let scene = SceneBuilder.build(fig, data: state)
        let plot = try #require(scene.layers.first?.plotRect)
        let imgItem = try #require(scene.items.first(where: {
            if case .series = $0.element, case .image = $0.shape { return true }
            return false
        }))
        guard case .image(let cgImage, let rect) = imgItem.shape else {
            Issue.record("Expected image item")
            return
        }
        #expect(abs(rect.minX - plot.minX) < 1e-6)
        #expect(abs(rect.maxX - plot.maxX) < 1e-6)
        #expect(abs(rect.minY - plot.minY) < 1e-6)
        #expect(abs(rect.maxY - plot.maxY) < 1e-6)
        #expect(cgImage.width == 2 && cgImage.height == 2)

        // Render onto a 4×4 context (bottom-up CGContext -> row 0 in pixel buffer is top!).
        let data = try #require(cgImage.dataProvider?.data) as Data
        // Buffer row 0 = top = matrix row 1 ([0.5, 0.5] -> ~128)
        // Buffer row 1 = bottom = matrix row 0 ([0.0, 1.0] -> 0, 255)
        let topLeft = data[0]
        let topRight = data[4]
        let bottomLeft = data[8]
        let bottomRight = data[12]
        #expect(abs(Int(topLeft) - 128) <= 2)
        #expect(abs(Int(topRight) - 128) <= 2)
        #expect(bottomLeft == 0)
        #expect(bottomRight == 255)
    }

    @Test func sampleNineContoursAtEightLevelsAreClosedOrEdgeTerminated() throws {
        // Sample 9: 60×60 on -3...3, exp(-((x-1)^2+(y-1)^2)) + 0.6*exp(-((x+1)^2+(y+0.5)^2)/0.5)
        let n = 60
        var values = [Double](repeating: 0, count: n * n)
        for r in 0..<n {
            let y = -3.0 + 6.0 * Double(r) / Double(n - 1)
            for c in 0..<n {
                let x = -3.0 + 6.0 * Double(c) / Double(n - 1)
                values[r * n + c] =
                    exp(-((x - 1) * (x - 1) + (y - 1) * (y - 1)))
                    + 0.6 * exp(-((x + 1) * (x + 1) + (y + 0.5) * (y + 0.5)) / 0.5)
            }
        }
        let zMin = values.min() ?? 0
        let zMax = values.max() ?? 1
        let levels = SceneBuilder.contourLevels(min: zMin, max: zMax, count: 8)
        #expect(levels.count == 8)

        let eps = 1e-6
        var totalPolylines = 0
        for level in levels {
            let polys = Contours.lines(values: values, rows: n, columns: n, level: level)
            totalPolylines += polys.count
            for poly in polys where poly.count >= 2 {
                let first = poly[0]
                let last = poly[poly.count - 1]
                let closed = hypot(first.x - last.x, first.y - last.y) < 1e-5
                func onEdge(_ p: (x: Double, y: Double)) -> Bool {
                    p.x <= eps || p.x >= Double(n - 1) - eps || p.y <= eps || p.y >= Double(n - 1) - eps
                }
                #expect(closed || (onEdge(first) && onEdge(last)))
            }
        }
        #expect(totalPolylines >= 8)
    }
}

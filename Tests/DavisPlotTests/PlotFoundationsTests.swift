import CoreGraphics
import DavisCore
import DavisPlot
import Foundation
import ImageIO
import Testing

@Suite("PlotFoundationsTests")
struct PlotFoundationsTests {
    private func tickLabels(
        in scene: Scene, on position: AxisPosition
    ) -> [(text: String, bounds: CGRect)] {
        scene.items.compactMap { item in
            guard case .tickLabels(_, let axis) = item.element, axis == position,
                case .text(let block, let anchor, let alignment, let angle) = item.shape
            else { return nil }
            return (block.plainText, TextMeasurer.boundingBox(block, anchor: anchor, alignment: alignment, angle: angle))
        }
    }

    @Test func tinyLinearRangeKeepsDistinctNonOverlappingLabels() {
        var figure = Figure(id: UUID(), name: "Tiny range")
        figure.layers[0].bottom.autoRange = false
        figure.layers[0].bottom.min = 1
        figure.layers[0].bottom.max = 1 + 1e-14
        for inverted in [false, true] {
            figure.layers[0].bottom.inverted = inverted
            let scene = SceneBuilder.build(figure, data: ProjectState())
            let labels = tickLabels(in: scene, on: .bottom).sorted { $0.bounds.minX < $1.bounds.minX }
            #expect(labels.count >= 2)
            #expect(Set(labels.map(\.text)).count == labels.count)
            for (first, next) in zip(labels, labels.dropFirst()) {
                #expect(first.bounds.maxX <= next.bounds.minX)
            }
            #expect(scene.items.contains {
                guard case .axisTitle(_, .bottom) = $0.element, case .text(let title, _, _, _) = $0.shape else {
                    return false
                }
                return title.plainText.contains("+ 1")
            })
        }
    }

    @Test func manyLogDecadesFitInTheVerticalAxis() throws {
        var state = ProjectState()
        let id = try state.addTable(name: "Decades", rows: 2, columns: 1)
        state.tables[id]?.columns[0].values = .number([1e-300, 1e300])
        let column = try #require(state.tables[id]?.columns.first?.id)
        var figure = Figure(id: UUID(), name: "Extreme log range")
        figure.layers[0].left.scale = .log10
        figure.layers[0].series = [
            Series(id: UUID(), label: "Decades", kind: .scatter,
                source: .columns(table: id, x: nil, y: column, xError: nil, yError: nil, extra: []))
        ]
        for rotation in [0.0, 45.0] {
            figure.layers[0].left.labelRotation = rotation
            let scene = SceneBuilder.build(figure, data: state)
            let layer = try #require(scene.layers.first)
            #expect(layer.left.domainMin <= 1e-300)
            #expect(layer.left.domainMax >= 1e300)
            let labels = tickLabels(in: scene, on: .left).sorted { $0.bounds.minY < $1.bounds.minY }
            #expect(labels.count >= 2 && labels.count < 50)
            #expect(Set(labels.map(\.text)).count == labels.count)
            let tickPath = scene.items.compactMap { item -> ScenePath? in
                guard case .axis(_, .left) = item.element, case .path(let path) = item.shape else { return nil }
                return path
            }.first
            #expect(tickPath?.commands.count == 2 + 2 * labels.count)
            for (first, next) in zip(labels, labels.dropFirst()) {
                #expect(first.bounds.maxY <= next.bounds.minY)
            }
        }
    }

    @Test func explicitTicksFallBackAndTinyRangesStayBounded() {
        var axis = Axis()
        func resolve(_ max: Double) -> ResolvedAxisTicks {
            AxisTicks.resolve(axis: axis, min: 0, max: max, fontSize: 10, fontFamily: "Helvetica Neue")
        }
        let automatic = resolve(1)
        axis.majorStep = 1e-20
        #expect(resolve(1) == automatic)
        let tiny = resolve(1e-20)
        #expect(tiny.major == [0, 1e-20])
        #expect(!tiny.minor.isEmpty && tiny.minor.allSatisfy { $0 > 0 && $0 < 1e-20 })
        axis.minorCount = .max
        #expect(resolve(1).minor.count <= 2_000)
        #expect(resolve(.infinity).major.isEmpty)
    }

    @Test func extremeLogAutoRangeBuildsFiniteScene() throws {
        var figure = Figure(id: UUID(), name: "Large values")
        figure.layers[0].left.scale = .log10
        figure.layers[0].series = [
            Series(id: UUID(), label: "Large values", kind: .line,
                source: .function(.cartesian(expression: "x", from: 1e307, to: 1.2e308, points: 2)))
        ]
        let scene = SceneBuilder.build(figure, data: ProjectState())
        let layer = try #require(scene.layers.first)
        #expect(layer.left.domainMin > 0 && layer.left.domainMin <= 1e307)
        #expect(layer.left.domainMax.isFinite && layer.left.domainMax >= 1.2e308)
    }

    @Test func extremeTickLabelsAndDatesStaySafe() {
        var axis = Axis()
        for format in [AxisLabelFormat.month, .weekday] {
            axis.labelFormat = format
            let ticks = AxisTicks.resolve(axis: axis, min: 1e307, max: 1e308, fontSize: 10, fontFamily: "Helvetica Neue")
            #expect(!ticks.major.isEmpty && ticks.labels.allSatisfy { !$0.plainText.isEmpty })
        }
        #expect(DateTicks.generate(min: 1e307, max: 1e308).major.isEmpty)
        #expect(DateTicks.format(.infinity, pattern: "yyyy").isEmpty)
    }

    @Test func labelMarkupParsesAllSyntax() {
        let sup = LabelMarkup.parse("x^{2}", fontSize: 10)
        #expect(sup.runs.count == 2)
        #expect(sup.runs[0].text == "x")
        #expect(sup.runs[1].text == "2")
        #expect(abs(sup.runs[1].fontSize - 7.0) < 1e-9)
        #expect(abs(sup.runs[1].baselineShift - 3.5) < 1e-9)

        let sub = LabelMarkup.parse("H_{2}O", fontSize: 10)
        #expect(sub.runs.count == 3)
        #expect(sub.runs[0].text == "H")
        #expect(sub.runs[1].text == "2")
        #expect(abs(sub.runs[1].fontSize - 7.0) < 1e-9)
        #expect(abs(sub.runs[1].baselineShift - (-1.5)) < 1e-9)
        #expect(sub.runs[2].text == "O")

        let greek = LabelMarkup.parse(#"\alpha\beta\pm\times\cdot\degree\infty"#, fontSize: 10)
        #expect(greek.plainText == "αβ±×·°∞")

        let styled = LabelMarkup.parse("**a** *b*", fontSize: 10)
        #expect(styled.runs.first(where: { $0.text == "a" })?.bold == true)
        #expect(styled.runs.first(where: { $0.text == "b" })?.italic == true)

        let escaped = LabelMarkup.parse(#"\*literal\*"#, fontSize: 10)
        #expect(escaped.plainText == "*literal*")
        #expect(escaped.runs.allSatisfy { !$0.italic })

        let unknown = LabelMarkup.parse(#"\foo"#, fontSize: 10)
        #expect(unknown.plainText == #"\foo"#)
    }

    @Test func scaleMapsLinearLogAndInverted() throws {
        let lin = ScaleMap(scale: .linear, domainMin: 0, domainMax: 10, rangeMin: 50, rangeMax: 250)
        #expect(try #require(lin.toPlot(0)) == 50)
        #expect(try #require(lin.toPlot(5)) == 150)
        #expect(try #require(lin.toPlot(10)) == 250)
        #expect(abs(lin.toData(150) - 5) < 1e-9)

        let inv = ScaleMap(
            scale: .linear, domainMin: 0, domainMax: 10, rangeMin: 50, rangeMax: 250, inverted: true)
        #expect(try #require(inv.toPlot(0)) == 250)
        #expect(try #require(inv.toPlot(10)) == 50)
        #expect(abs(inv.toData(250) - 0) < 1e-9)

        let log = ScaleMap(scale: .log10, domainMin: 1, domainMax: 1000, rangeMin: 0, rangeMax: 300)
        #expect(log.toPlot(0) == nil)
        #expect(log.toPlot(-5) == nil)
        #expect(abs(try #require(log.toPlot(10)) - 100) < 1e-9)
        #expect(abs(try #require(log.toPlot(100)) - 200) < 1e-9)
        #expect(abs(log.toData(200) - 100) < 1e-9)
    }

    @Test func tickLabelsMatchReferenceSets() {
        var axis = Axis()
        let t1 = AxisTicks.resolve(axis: axis, min: 0, max: 1, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(t1.labels.map(\.plainText) == ["0", "0.2", "0.4", "0.6", "0.8", "1"])
        #expect(t1.titleSuffix == nil)

        let t2 = AxisTicks.resolve(axis: axis, min: -4, max: 6, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(t2.labels.map(\.plainText) == ["\u{2212}4", "\u{2212}2", "0", "2", "4", "6"])

        let t3 = AxisTicks.resolve(
            axis: axis, min: 1e-5, max: 3e-5, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(t3.labels.map(\.plainText) == ["1", "1.5", "2", "2.5", "3"])
        #expect(t3.titleSuffix == "(×10^{\u{2212}5})")

        axis.scale = .log10
        let t4 = AxisTicks.resolve(
            axis: axis, min: 0.5, max: 2000, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(t4.labels.map(\.plainText) == ["100", "101", "102", "103"])
        #expect(t4.labels.allSatisfy { $0.runs.count == 2 && $0.runs[1].baselineShift > 0 })
    }

    @Test func explicitTickSpacingAndLabelPrecision() {
        var axis = Axis()
        axis.majorStep = 2
        axis.minorCount = 1
        axis.labelFormat = .decimal(2)
        let ticks = AxisTicks.resolve(axis: axis, min: 0, max: 6, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(ticks.major == [0, 2, 4, 6])
        #expect(ticks.minor == [1, 3, 5])
        #expect(ticks.labels.map(\.plainText) == ["0.00", "2.00", "4.00", "6.00"])

        axis.majorStep = nil
        let automatic = AxisTicks.resolve(axis: axis, min: 0, max: 6, fontSize: 10, fontFamily: "Helvetica Neue")
        axis.majorStep = 1e-300
        let dense = AxisTicks.resolve(axis: axis, min: 0, max: 6, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(dense == automatic)

        let tiny = AxisTicks.resolve(axis: axis, min: 0, max: 3e-300, fontSize: 10, fontFamily: "Helvetica Neue")
        #expect(tiny.major.count == 4)
    }

    @Test func axisRotationReservesSpaceAndHiddenTickLabelsKeepTheTitle() throws {
        let state = ProjectState()
        var figure = Figure(id: UUID(), name: "Figure")
        let layer = try #require(figure.layers.first?.id)
        figure.layers[0].bottom.title = "Distance"
        figure.layers[0].bottom.labelFormat = .decimal(8)
        let unrotated = SceneBuilder.build(figure, data: state)
        figure.layers[0].bottom.labelRotation = 90
        let rotated = SceneBuilder.build(figure, data: state)
        let title = ElementRef.axisTitle(layer: layer, position: .bottom)
        let tickLabels = ElementRef.tickLabels(layer: layer, position: .bottom)
        let originalLabel = try #require(unrotated.items.first { $0.element == tickLabels })
        let rotatedLabel = try #require(rotated.items.first { $0.element == tickLabels })
        guard case .text(_, let originalAnchor, _, _) = originalLabel.shape,
            case .text(_, let rotatedAnchor, _, _) = rotatedLabel.shape else {
            Issue.record("Expected tick label text")
            return
        }
        #expect(rotatedAnchor.y > originalAnchor.y)

        figure.layers[0].bottom.labelsVisible = false
        let hidden = SceneBuilder.build(figure, data: state)
        #expect(hidden.items.contains { $0.element == title })
        #expect(!hidden.items.contains { $0.element == tickLabels })
    }

    @Test func dateTicksOneYearAndThreeHours() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let yStart = cal.date(from: DateComponents(year: 2025, month: 1, day: 1))!.timeIntervalSince1970
        let yEnd = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!.timeIntervalSince1970
        let yearRes = DateTicks.generate(min: yStart, max: yEnd)
        #expect(yearRes.major.count <= 7)
        #expect(yearRes.major.count >= 4)
        #expect(yearRes.pattern.contains("MMM"))

        let hStart = yStart
        let hEnd = yStart + 3 * 3600
        let hourRes = DateTicks.generate(min: hStart, max: hEnd)
        #expect(hourRes.major.count == 7) // 00:00, 00:30, ..., 03:00
        #expect(hourRes.pattern == "HH:mm")
    }

    @Test func layoutAndTickLabelGeometryForEmptyDefaultFigure() throws {
        let state = ProjectState()
        let fig = Figure(id: UUID(), name: "Figure1")
        let scene = SceneBuilder.build(fig, data: state)
        let layerGeo = try #require(scene.layers.first)
        let plot = layerGeo.plotRect

        #expect(plot.minX >= 8)
        #expect(plot.minY >= 8)
        #expect(fig.width - plot.maxX >= 8)
        #expect(fig.height - plot.maxY >= 8)

        let xMinPlot = try #require(layerGeo.bottom.toPlot(layerGeo.bottom.domainMin))
        #expect(abs(xMinPlot - plot.minX) < 1e-6)

        let leftTickItems = scene.items.filter {
            if case .tickLabels(_, .left) = $0.element { return true }
            return false
        }
        #expect(!leftTickItems.isEmpty)
        let leftTickTip = plot.minX - CGFloat(FigureTheme.plain.majorTickLength)
        for item in leftTickItems {
            if case .text(_, let anchor, let align, _) = item.shape {
                #expect(align.horizontal == .trailing)
                #expect(abs(anchor.x - (leftTickTip - 4)) < 1e-6)
            }
        }
    }

    @Test func newFiguresDrawOnlyValueGridAndPlainRemovesIt() throws {
        var state = ProjectState()
        let id = try state.addFigure(name: "Figure")

        func gridPositions(_ figure: Figure) -> [AxisPosition] {
            SceneBuilder.build(figure, data: state).items.compactMap {
                if case .grid(_, let position) = $0.element { return position }
                return nil
            }
        }

        let modern = try #require(state.figures[id])
        #expect(gridPositions(modern) == [.left])
        try state.applyTheme(figure: id, theme: .plain)
        let plain = try #require(state.figures[id])
        let restored = try JSONDecoder().decode(Figure.self, from: JSONEncoder().encode(plain))
        #expect(restored.themeName == FigureTheme.plain.name)
        #expect(gridPositions(restored).isEmpty)

        let tid = try state.addTable(name: "Data", rows: 2, columns: 2)
        let table = try #require(state.tables[tid])
        let bars = PlotFactory.figure(kind: .bars, table: table, columns: [table.columns[1].id], theme: .modern)
        #expect(gridPositions(bars) == [.bottom])
    }

    @Test func exportsPdfPngAndValidSvg() throws {
        let state = ProjectState()
        let fig = Figure(id: UUID(), name: "Figure1")
        let scene = SceneBuilder.build(fig, data: state)

        let pdf = FigureExport.pdf(scene)
        #expect(pdf.prefix(4) == Data("%PDF".utf8))

        let dpi = 144.0
        let png = FigureExport.png(scene, dpi: dpi, transparent: false)
        let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
        let cgImage = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(cgImage.width == Int((fig.width * dpi / 72.0).rounded()))
        #expect(cgImage.height == Int((fig.height * dpi / 72.0).rounded()))

        let svg = FigureExport.svg(scene)
        let parser = XMLParser(data: Data(svg.utf8))
        #expect(parser.parse())
        #expect(svg.contains("<text "))
        #expect(svg.contains("0.2"))
        #expect(svg.contains("0.8"))
    }
}

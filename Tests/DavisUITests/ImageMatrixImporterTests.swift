import AppKit
import CoreGraphics
import DavisCore
import DavisUI
import Foundation
import Testing

@Suite("ImageMatrixImporter")
struct ImageMatrixImporterTests {

    private func makeTestPNG() throws -> Data {
        // 2×2 RGBA bitmap:
        // (row 0, col 0) = pure red   (255, 0, 0, 255)
        // (row 0, col 1) = pure green (0, 255, 0, 255)
        // (row 1, col 0) = pure blue  (0, 0, 255, 255)
        // (row 1, col 1) = white 50%  (255, 255, 255, 128) -> premultiplied (128, 128, 128, 128)
        let width = 2
        let height = 2
        var pixels: [UInt8] = [
            255, 0, 0, 255,
            0, 255, 0, 255,
            0, 0, 255, 255,
            128, 128, 128, 128,
        ]
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let bitmapInfo =
            CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue
        let ctx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )!
        let cg = ctx.makeImage()!
        let rep = NSBitmapImageRep(cgImage: cg)
        return try #require(rep.representation(using: .png, properties: [:]))
    }

    @Test("Decodes RGB, alpha, and luminance channels accurately")
    func decodeChannels() throws {
        let png = try makeTestPNG()

        let red = try ImageMatrixImporter.decode(data: png, name: "img", channel: .red, scale: .byte255)
        #expect(red.rows == 2)
        #expect(red.columns == 2)
        #expect(abs(red.values[0] - 255) < 1)
        #expect(abs(red.values[1] - 0) < 1)
        #expect(abs(red.values[2] - 0) < 1)
        #expect(abs(red.values[3] - 255) < 2)

        let green = try ImageMatrixImporter.decode(data: png, name: "img", channel: .green, scale: .unit)
        #expect(abs(green.values[0] - 0.0) < 0.01)
        #expect(abs(green.values[1] - 1.0) < 0.01)
        #expect(abs(green.values[2] - 0.0) < 0.01)

        let blue = try ImageMatrixImporter.decode(data: png, name: "img", channel: .blue, scale: .byte255)
        #expect(abs(blue.values[2] - 255) < 1)

        let alpha = try ImageMatrixImporter.decode(data: png, name: "img", channel: .alpha, scale: .byte255)
        #expect(abs(alpha.values[0] - 255) < 1)
        #expect(abs(alpha.values[3] - 128) < 2)

        let lum = try ImageMatrixImporter.decode(data: png, name: "img", channel: .luminance, scale: .byte255)
        #expect(abs(lum.values[0] - 255 * 0.2126) < 1.5)
        #expect(abs(lum.values[1] - 255 * 0.7152) < 1.5)
        #expect(abs(lum.values[2] - 255 * 0.0722) < 1.5)
    }

    @Test("Invalid image data throws unreadableImage")
    func invalidDataThrows() {
        #expect(throws: ImageMatrixError.unreadableImage) {
            _ = try ImageMatrixImporter.decode(data: Data([1, 2, 3, 4]), name: "bad")
        }
    }

    @MainActor
    @Test("ImageImportModel applies to project with undo support")
    func applyToProjectAndUndo() throws {
        let png = try makeTestPNG()
        let model = try ImageImportModel(data: png, name: "Microscope")
        model.channel = .red
        model.scale = .unit
        model.matrixName = "RedChannel"

        let project = ProjectModel()
        var createdID: UUID?
        let result = project.perform("Import Image as Matrix") { state in
            createdID = try model.apply(to: &state)
        }
        try result.get()
        let id = try #require(createdID)
        let matrix = try #require(project.state.matrices[id])
        #expect(matrix.name == "RedChannel")
        #expect(matrix.rows == 2)
        #expect(matrix.columns == 2)
        #expect(matrix.xFrom == 1 && matrix.xTo == 2)
        #expect(matrix.yFrom == 1 && matrix.yTo == 2)
        #expect(abs(matrix.values[0] - 1.0) < 0.01)

        project.session.undo()
        #expect(project.state.matrices[id] == nil)
    }

    @MainActor
    @Test("file.importImage command is enabled")
    func commandEnabled() {
        let project = ProjectModel()
        let workspace = WorkspaceModel()
        let ctx = CommandContext(project: project, workspace: workspace, window: nil)
        let cmd = CommandRegistry.standard.command("file.importImage")
        #expect(cmd != nil)
        #expect(cmd?.isEnabled(ctx) == .enabled)
    }
}

import AppKit
import DavisCore
import SwiftUI

/// State backing `ImageImportSheet`.
@Observable
public final class ImageImportModel: Identifiable {
    public let id = UUID()
    public let data: Data
    public let previewImage: NSImage
    public let width: Int
    public let height: Int
    public var matrixName: String
    public var channel: ImageChannel = .luminance
    public var scale: ImageScale = .byte255

    public convenience init(url: URL) throws {
        guard let data = try? Data(contentsOf: url) else {
            throw ImageMatrixError.unreadableImage
        }
        let base = url.deletingPathExtension().lastPathComponent
        try self.init(data: data, name: base.isEmpty ? "Image" : base)
    }

    public init(data: Data, name: String) throws {
        let decoded = try ImageMatrixImporter.decode(data: data, name: name)
        guard let image = NSImage(data: data) else {
            throw ImageMatrixError.unreadableImage
        }
        self.data = data
        self.previewImage = image
        self.width = decoded.columns
        self.height = decoded.rows
        self.matrixName = name
    }

    public func apply(to state: inout ProjectState) throws -> UUID {
        let trimmed = matrixName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "Image" : trimmed
        let decoded = try ImageMatrixImporter.decode(
            data: data, name: finalName, channel: channel, scale: scale)
        return try decoded.apply(to: &state)
    }
}

/// Sheet for File ▸ Import Image as Matrix…
public struct ImageImportSheet: View {
    @Bindable var model: ImageImportModel
    let onCancel: () -> Void
    let onImport: () -> Void

    public init(
        model: ImageImportModel,
        onCancel: @escaping () -> Void,
        onImport: @escaping () -> Void
    ) {
        self.model = model
        self.onCancel = onCancel
        self.onImport = onImport
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: DS.Space.m) {
                Text(String(localized: "Import Image as Matrix"))
                    .font(DS.Fonts.bodySemibold)
                    .foregroundStyle(DS.label)

                HStack(alignment: .top, spacing: DS.Space.l) {
                    Image(nsImage: model.previewImage)
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 120, height: 120)
                        .background(DS.controlBackground)
                        .overlay {
                            RoundedRectangle(cornerRadius: DS.Radius.card)
                                .stroke(DS.separator, lineWidth: 1)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card))

                    VStack(alignment: .leading, spacing: DS.Space.s) {
                        LabeledRow(String(localized: "Matrix name")) {
                            TextField("", text: $model.matrixName)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                        }
                        LabeledRow(String(localized: "Channel")) {
                            Picker("", selection: $model.channel) {
                                ForEach(ImageChannel.allCases) { ch in
                                    Text(ch.label).tag(ch)
                                }
                            }
                            .labelsHidden()
                            .controlSize(.small)
                        }
                        LabeledRow(String(localized: "Values")) {
                            Picker("", selection: $model.scale) {
                                ForEach(ImageScale.allCases) { sc in
                                    Text(sc.label).tag(sc)
                                }
                            }
                            .labelsHidden()
                            .controlSize(.small)
                        }
                        Text(String(localized: "\(model.height) × \(model.width) cells"))
                            .font(DS.Fonts.status)
                            .foregroundStyle(DS.secondaryLabel)
                            .padding(.top, DS.Space.xs)
                    }
                }
            }
            .padding(DS.Space.l)

            Divider()

            HStack {
                Spacer()
                Button(String(localized: "Cancel"), action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(String(localized: "Import"), action: onImport)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, DS.Space.l)
            .padding(.vertical, DS.Space.m)
        }
        .frame(width: 440)
        .background(DS.windowBackground)
    }
}

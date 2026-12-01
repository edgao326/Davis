import DavisCore
import DavisIO
import SwiftUI

/// Import Data sheet (UI §13, 720 × 520): options on the left, live 100-row
/// preview on the right with per-column type and role menus, summary footer.
public struct ImportSheet: View {
    @Bindable var model: ImportPreviewModel
    @State private var unitColumn = 0
    let onCancel: () -> Void
    let onImport: () -> Void

    public init(
        model: ImportPreviewModel,
        onCancel: @escaping () -> Void,
        onImport: @escaping () -> Void
    ) {
        self.model = model
        self.onCancel = onCancel
        self.onImport = onImport
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                optionsPane
                    .frame(width: DS.Size.importOptionsWidth)
                Rectangle()
                    .fill(DS.separator)
                    .frame(width: DS.Size.hairline)
                previewPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Rectangle()
                .fill(DS.separator)
                .frame(height: DS.Size.hairline)
            footer
        }
        .frame(width: DS.Size.importSheetWidth, height: DS.Size.importSheetHeight)
        .background(DS.windowBackground)
    }

    // MARK: - Left: options

    private var optionsPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.m) {
                Text(model.isClipboard ? String(localized: "Paste with Preview") : String(localized: "Import Data"))
                    .font(DS.Fonts.section)
                InspectorRow(label: String(localized: "Import as")) {
                    Picker(String(localized: "Import as"), selection: $model.mode) {
                        ForEach(ImportMode.allCases, id: \.self) { mode in
                            Text(mode.label).tag(mode)
                                .disabled(!model.hasTargetTable && mode != .newTable)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                columnUnitOptions
                InspectorRow(label: String(localized: "Separator")) {
                    Picker(String(localized: "Separator"), selection: $model.separatorChoice) {
                        ForEach(SeparatorChoice.allCases, id: \.self) { choice in
                            Text(choice.label).tag(choice)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                if model.separatorChoice == .custom {
                    InspectorRow(label: String(localized: "Character")) {
                        TextField(String(localized: "Character"), text: $model.customSeparator)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                    }
                }
                InspectorRow(label: String(localized: "Skip first lines")) {
                    HStack(spacing: DS.Space.xs) {
                        TextField(
                            String(localized: "Skip first lines"),
                            value: $model.skipLines, format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                        .font(DS.Fonts.data)
                        .multilineTextAlignment(.trailing)
                        Stepper("", value: $model.skipLines, in: 0...1000)
                            .labelsHidden()
                            .accessibilityLabel(String(localized: "Skip first lines"))
                            .controlSize(.small)
                    }
                }
                Toggle(
                    String(localized: "First row has column names"),
                    isOn: $model.firstRowIsHeader
                )
                .toggleStyle(.checkbox)
                .font(DS.Fonts.control)
                InspectorRow(label: String(localized: "Decimal")) {
                    Picker(String(localized: "Decimal"), selection: $model.decimalChoice) {
                        ForEach(DecimalChoice.allCases, id: \.self) { choice in
                            Text(choice.label).tag(choice)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                Toggle(
                    String(localized: "Treat repeated separators as one"),
                    isOn: $model.mergeRepeatedSeparators
                )
                .toggleStyle(.checkbox)
                .font(DS.Fonts.control)
                Toggle(
                    String(localized: "Trim whitespace"),
                    isOn: $model.trimWhitespace
                )
                .toggleStyle(.checkbox)
                .font(DS.Fonts.control)
                InspectorRow(label: String(localized: "Missing values")) {
                    TextField(
                        String(localized: "NA, NaN, -"), text: $model.missingWordsText
                    )
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                }
                InspectorRow(label: String(localized: "Encoding")) {
                    Picker(String(localized: "Encoding"), selection: $model.encoding) {
                        Text(String(localized: "Automatic")).tag(TextEncoding.automatic)
                        Text(String(localized: "UTF-8")).tag(TextEncoding.utf8)
                        Text(String(localized: "UTF-16")).tag(TextEncoding.utf16)
                        Text(String(localized: "Latin-1")).tag(TextEncoding.latin1)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                if !model.isClipboard {
                    Rectangle()
                        .fill(DS.separator)
                        .frame(height: DS.Size.hairline)
                        .padding(.vertical, DS.Space.xs)
                    Toggle(
                        String(localized: "Remember these options"),
                        isOn: $model.rememberOptions
                    )
                    .toggleStyle(.checkbox)
                    .font(DS.Fonts.control)
                }
            }
            .padding(DS.Space.l)
            .controlSize(.small)
        }
    }

    // MARK: - Right: live preview

    private var previewPane: some View {
        VStack(spacing: 0) {
            if model.files.count > 1 {
                HStack(spacing: DS.Space.m) {
                    Text(
                        String(
                            localized: "\(model.files.count) files — previewing")
                    )
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
                    Picker(
                        String(localized: "File"),
                        selection: $model.activeFileIndex
                    ) {
                        ForEach(model.files.indices, id: \.self) { index in
                            Text(model.files[index].name).tag(index)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    Spacer()
                }
                .padding(.horizontal, DS.Space.m)
                .padding(.vertical, DS.Space.s)
                .background(DS.controlBackground)
                Rectangle().fill(DS.separator).frame(height: DS.Size.hairline)
            }
            if let preview = model.preview {
                ImportPreviewGrid(model: model, preview: preview)
            } else {
                Text(model.errorMessage ?? String(localized: "The file contains no data."))
                    .font(DS.Fonts.body)
                    .foregroundStyle(DS.secondaryLabel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.textBackground)
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: DS.Space.m) {
            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                Text(model.footerSummary)
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
                if let error = model.applyError {
                    Text(error).font(DS.Fonts.control).foregroundStyle(DS.systemRed)
                }
                if let note = model.detectionNote {
                    Text(note)
                        .font(DS.Fonts.dataMeta)
                        .foregroundStyle(DS.secondaryLabel)
                        .lineLimit(1)
                }
            }
            Spacer()
            Button(String(localized: "Cancel"), action: onCancel)
                .keyboardShortcut(.cancelAction)
            Button(model.isClipboard ? String(localized: "Paste") : String(localized: "Import"), action: onImport)
                .keyboardShortcut(.defaultAction)
                .disabled(model.preview == nil)
        }
        .padding(.horizontal, DS.Space.l)
        .padding(.vertical, DS.Space.m)
    }

    @ViewBuilder private var columnUnitOptions: some View {
        if let columns = model.preview?.columns, !columns.isEmpty {
            InspectorRow(label: String(localized: "Column")) {
                Picker(String(localized: "Column"), selection: $unitColumn) {
                    ForEach(columns, id: \.index) { column in
                        Text(column.column.name).tag(column.index)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            InspectorRow(label: String(localized: "Unit")) {
                TextField(
                    String(localized: "e.g. °C"), text: Binding(
                        get: { model.unitOverrides[unitColumn, default: ""] },
                        set: { model.unitOverrides[unitColumn] = $0 }))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel(String(localized: "Column unit"))
            }
            .onChange(of: columns.count) { _, count in
                if unitColumn >= count { unitColumn = 0 }
            }
        }
    }
}

import AppKit
import DavisCore
import SwiftUI

/// Tabs in the Settings window (UI §17). Part 2 provides General and Tables;
/// Figures, Fitting, and Scripting are added by their parts.
public enum SettingsPane: String, Hashable {
    case general
    case tables
    case figures
    case fitting
}

/// Standard macOS Settings window content (UI §17, part-2 M7).
public struct SettingsView: View {
    @Bindable var settings: AppSettings
    @State private var selectedPane: SettingsPane

    public init(settings: AppSettings = .shared, initialPane: SettingsPane = .general) {
        self.settings = settings
        _selectedPane = State(initialValue: initialPane)
    }

    public var body: some View {
        TabView(selection: $selectedPane) {
            GeneralSettingsPane(settings: settings)
                .tabItem {
                    Label(String(localized: "General"), systemImage: "gearshape")
                }
                .tag(SettingsPane.general)

            TablesSettingsPane(settings: settings)
                .tabItem {
                    Label(String(localized: "Tables"), systemImage: "tablecells")
                }
                .tag(SettingsPane.tables)

            FiguresSettingsPane(settings: settings)
                .tabItem {
                    Label(String(localized: "Figures"), systemImage: "chart.xyaxis.line")
                }
                .tag(SettingsPane.figures)

            FittingSettingsPane(settings: settings)
                .tabItem {
                    Label(String(localized: "Fitting"), systemImage: "function")
                }
                .tag(SettingsPane.fitting)
        }
        .frame(width: DS.Size.settingsWidth, height: DS.Size.settingsHeight)
    }
}

private struct GeneralSettingsPane: View {
    @Bindable var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Toggle(
                String(localized: "Show Welcome window at launch"),
                isOn: $settings.showWelcomeAtLaunch
            )
            .toggleStyle(.checkbox)
            .font(DS.Fonts.control)

            settingsRow(String(localized: "Appearance")) {
                Picker(String(localized: "Appearance"), selection: $settings.appearance) {
                    ForEach(AppAppearance.allCases, id: \.self) { value in
                        Text(value.title).tag(value)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
                .fixedSize()
            }

            settingsRow(String(localized: "Undo levels")) {
                Stepper(value: $settings.undoLevels, in: 10...1000, step: 10) {
                    Text("\(settings.undoLevels)")
                        .font(DS.Fonts.data)
                }
                .controlSize(.small)
            }

            settingsRow(String(localized: "New projects")) {
                HStack(spacing: DS.Space.s) {
                    Text(locationLabel)
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(String(localized: "Choose…")) { chooseLocation() }
                        .controlSize(.small)
                    if !settings.defaultProjectLocation.isEmpty {
                        Button(String(localized: "Reset")) {
                            settings.defaultProjectLocation = ""
                        }
                        .controlSize(.small)
                    }
                }
            }
            Spacer()
        }
        .padding(DS.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var locationLabel: String {
        settings.defaultProjectLocation.isEmpty
            ? String(localized: "Documents (default)")
            : settings.defaultProjectLocation
    }

    private func chooseLocation() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = String(localized: "Default Location for New Projects")
        if panel.runModal() == .OK, let url = panel.url {
            settings.defaultProjectLocation = url.path
        }
    }
}

private struct TablesSettingsPane: View {
    @Bindable var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            settingsRow(String(localized: "New table size")) {
                HStack(spacing: DS.Space.m) {
                    Stepper(value: $settings.newTableRows, in: 1...100_000) {
                        Text(String(localized: "\(settings.newTableRows) rows"))
                            .font(DS.Fonts.data)
                    }
                    Text("×")
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                    Stepper(value: $settings.newTableColumns, in: 1...500) {
                        Text(String(localized: "\(settings.newTableColumns) columns"))
                            .font(DS.Fonts.data)
                    }
                }
                .controlSize(.small)
            }

            settingsRow(String(localized: "Number format")) {
                HStack(spacing: DS.Space.m) {
                    Picker(
                        String(localized: "Number format"),
                        selection: $settings.defaultNumberFormatKind
                    ) {
                        ForEach(TableNumberStyle.allCases, id: \.rawValue) { style in
                            Text(style.title).tag(style.rawValue)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)

                    let style = TableNumberStyle(rawValue: settings.defaultNumberFormatKind) ?? .automatic
                    Stepper(value: $settings.defaultNumberDigits, in: style.range) {
                        Text("\(settings.defaultNumberDigits) \(style.digitsTitle)")
                            .font(DS.Fonts.data)
                    }
                    .controlSize(.small)
                }
            }

            settingsRow(String(localized: "Decimal")) {
                Picker(
                    String(localized: "Decimal separator"),
                    selection: $settings.decimalSeparator
                ) {
                    Text(String(localized: "System")).tag(DecimalSeparatorPreference.system)
                    Text(String(localized: "Period (.)")).tag(DecimalSeparatorPreference.period)
                    Text(String(localized: "Comma (,)")).tag(DecimalSeparatorPreference.comma)
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
            }

            settingsRow(String(localized: "Missing values")) {
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    TextField(
                        String(localized: "NA, N/A, nan, null, --, -"),
                        text: $settings.missingValueWords
                    )
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    Text(String(localized: "Comma-separated words treated as empty when importing or pasting."))
                        .font(DS.Fonts.dataMeta)
                        .foregroundStyle(DS.secondaryLabel)
                }
            }

            Spacer()
        }
        .padding(DS.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct FiguresSettingsPane: View {
    @Bindable var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            settingsRow(String(localized: "Default theme")) {
                Picker(String(localized: "Default theme"), selection: $settings.defaultFigureTheme) {
                    ForEach(FigureTheme.builtins, id: \.name) { theme in
                        Text(theme.name).tag(theme.name)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: DS.Size.mediumPicker)
            }

            settingsRow(String(localized: "Default size")) {
                Picker(String(localized: "Default size"), selection: $settings.defaultFigureSizePreset) {
                    ForEach(FigureSizePreset.builtins, id: \.name) { preset in
                        Text(preset.name.localizedCapitalized).tag(preset.name)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: DS.Size.widePicker)
            }

            settingsRow(String(localized: "PNG export DPI")) {
                Picker(String(localized: "PNG export DPI"), selection: $settings.defaultExportDPI) {
                    Text("150 dpi").tag(150)
                    Text("300 dpi").tag(300)
                    Text("600 dpi").tag(600)
                }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: DS.Size.shortPicker)
            }

            Spacer()
        }
        .padding(DS.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct FittingSettingsPane: View {
    @Bindable var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            settingsRow(String(localized: "Algorithm")) {
                Picker(String(localized: "Algorithm"), selection: $settings.defaultFitAlgorithm) {
                    Text(String(localized: "Scaled L-M")).tag("scaledLM")
                    Text(String(localized: "Unscaled L-M")).tag("unscaledLM")
                    Text(String(localized: "Nelder-Mead")).tag("nelderMead")
                }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: DS.Size.mediumPicker)
            }
            settingsRow(String(localized: "Tolerance")) {
                TextField(String(localized: "Tolerance"), value: $settings.defaultFitTolerance, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .font(DS.Fonts.data)
                    .multilineTextAlignment(.trailing)
                    .frame(width: DS.Size.numericField)
            }
            settingsRow(String(localized: "Max iterations")) {
                TextField(String(localized: "Maximum iterations"), value: $settings.defaultFitMaxIterations, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .font(DS.Fonts.data)
                    .multilineTextAlignment(.trailing)
                    .frame(width: DS.Size.numericField)
            }
            settingsRow(String(localized: "Curve points")) {
                TextField(String(localized: "Curve points"), value: $settings.defaultFitCurvePoints, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .font(DS.Fonts.data)
                    .multilineTextAlignment(.trailing)
                    .frame(width: DS.Size.numericField)
            }
            Spacer()
        }
        .padding(DS.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private func settingsRow<Content: View>(
    _ label: String, @ViewBuilder content: () -> Content
) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: DS.Space.m) {
        Text(label)
            .font(DS.Fonts.control)
            .foregroundStyle(DS.secondaryLabel)
            .frame(width: DS.Size.inspectorLabel, alignment: .trailing)
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

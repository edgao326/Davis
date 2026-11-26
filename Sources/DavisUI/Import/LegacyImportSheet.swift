import DavisIO
import SwiftUI

/// Sheet shown after importing a legacy SciDAVis `.sciprj` / `.sciprj.gz` project
/// (docs/plan/part-4-learn-python-release.md M6).
public struct LegacyImportSheet: View {
    let report: LegacyImportReport
    let onDismiss: () -> Void

    public init(report: LegacyImportReport, onDismiss: @escaping () -> Void) {
        self.report = report
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.m) {
            Text(String(localized: "SciDAVis Project Imported"))
                .font(DS.Fonts.bodySemibold)
                .foregroundStyle(DS.label)

            if !report.scidavisVersion.isEmpty {
                Text("SciDAVis \(report.scidavisVersion)")
                    .font(DS.Fonts.control)
                    .foregroundStyle(DS.secondaryLabel)
            }

            Text(report.summarySentence)
                .font(DS.Fonts.body)
                .foregroundStyle(DS.label)

            if !report.warnings.isEmpty {
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    Text(String(localized: "Notes"))
                        .font(DS.Fonts.bodySemibold)
                        .foregroundStyle(DS.label)
                    ForEach(report.warnings, id: \.self) { warning in
                        Text("• \(warning)")
                            .font(DS.Fonts.control)
                            .foregroundStyle(DS.secondaryLabel)
                    }
                }
            }

            HStack {
                Spacer()
                Button(String(localized: "OK")) {
                    onDismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 440)
    }
}

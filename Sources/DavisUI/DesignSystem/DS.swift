import AppKit
import DavisCore
import SwiftUI

/// Design tokens — the only place sizes, colours and fonts are defined
/// (UI design §2). Nothing else hard-codes a literal.
public enum DS {
    public enum Space {
        public static let xxs: CGFloat = 2
        public static let xs: CGFloat = 4
        public static let s: CGFloat = 6
        public static let m: CGFloat = 8
        public static let l: CGFloat = 12
        public static let xl: CGFloat = 16
        public static let xxl: CGFloat = 24
    }

    public enum Size {
        public static let sidebar: CGFloat = 220
        public static let sidebarMin: CGFloat = 180
        public static let sidebarMax: CGFloat = 320
        public static let inspector: CGFloat = 280
        public static let inspectorMin: CGFloat = 260
        public static let inspectorMax: CGFloat = 360
        public static let panel: CGFloat = 180
        public static let panelMin: CGFloat = 120
        public static let panelHeader: CGFloat = 24
        public static let tabBar: CGFloat = 30
        public static let statusBar: CGFloat = 22
        public static let guideBar: CGFloat = 44
        public static let gridRow: CGFloat = 22
        public static let gridHeader: CGFloat = 40
        public static let gridHeaderWithComment: CGFloat = 54
        public static let gridHeaderCompact: CGFloat = 22
        public static let gridRowHeader: CGFloat = 44
        public static let gridColumn: CGFloat = 96
        public static let gridColumnMin: CGFloat = 48
        public static let gridAddColumn: CGFloat = 32
        public static let gridCellPadding: CGFloat = 6
        public static let inspectorLabel: CGFloat = 88
        public static let inspectorInteger: CGFloat = 68
        public static let formulaLine: CGFloat = 17
        public static let windowMinWidth: CGFloat = 960
        public static let windowMinHeight: CGFloat = 600
        public static let paletteWidth: CGFloat = 560
        public static let roleBar: CGFloat = 2
        public static let hairline: CGFloat = 1
        public static let importSheetWidth: CGFloat = 720
        public static let importSheetHeight: CGFloat = 520
        public static let importOptionsWidth: CGFloat = 260
        public static let resultParamColumn: CGFloat = 140
        public static let settingsWidth: CGFloat = 480
        public static let settingsHeight: CGFloat = 320
        public static let welcomeWidth: CGFloat = 760
        public static let welcomeHeight: CGFloat = 520
        public static let welcomeSidebar: CGFloat = 240
        public static let handbookWidth: CGFloat = 780
        public static let handbookHeight: CGFloat = 560
        public static let handbookDefaultWidth: CGFloat = 900
        public static let handbookDefaultHeight: CGFloat = 640
        public static let readingColumn: CGFloat = 680
        public static let compactPicker: CGFloat = 130
        public static let mediumPicker: CGFloat = 160
        public static let widePicker: CGFloat = 180
        public static let shortPicker: CGFloat = 120
        public static let numericField: CGFloat = 100
        public static let sampleTitleHeight: CGFloat = 28
        public static let parameterName: CGFloat = 56
        public static let parameterFixed: CGFloat = 34
        public static let paletteTop: CGFloat = 60
    }

    public enum Radius {
        public static let control: CGFloat = 5
        public static let card: CGFloat = 8
    }

    public enum Fonts {
        public static let body = Font.system(size: 13)
        public static let bodySemibold = Font.system(size: 13, weight: .semibold)
        public static let welcomeTitle = Font.system(size: 24, weight: .bold)
        public static let control = Font.system(size: 11)
        public static let section = Font.system(size: 11, weight: .semibold)
        public static let data = Font.system(size: 12).monospacedDigit()
        public static let dataHeader = Font.system(size: 12, weight: .medium)
        public static let dataMeta = Font.system(size: 10)
        public static let code = Font.system(size: 12, design: .monospaced)
        public static let reading = Font.system(size: 14)
        public static let status = Font.system(size: 11).monospacedDigit()
        public static let icon: CGFloat = 13
        public static let toolbarIcon: CGFloat = 15
    }

    // MARK: - Semantic chrome colours

    public static var separator: Color { Color(nsColor: .separatorColor) }
    public static var label: Color { Color(nsColor: .labelColor) }
    public static var secondaryLabel: Color { Color(nsColor: .secondaryLabelColor) }
    public static var tertiaryLabel: Color { Color(nsColor: .tertiaryLabelColor) }
    public static var windowBackground: Color { Color(nsColor: .windowBackgroundColor) }
    public static var controlBackground: Color { Color(nsColor: .controlBackgroundColor) }
    public static var textBackground: Color { Color(nsColor: .textBackgroundColor) }
    public static var accent: Color { Color(nsColor: .controlAccentColor) }
    public static var systemRed: Color { Color(nsColor: .systemRed) }
    public static let paper = Color.white

    // MARK: - Custom light/dark pairs (UI §2.3)

    private static func nsPair(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1)
        }
    }

    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: nsPair(light, dark))
    }

    /// AppKit variants of the custom colours for views that draw directly.
    public enum NSColors {
        public static var separator: NSColor { .separatorColor }
        public static var label: NSColor { .labelColor }
        public static var secondaryLabel: NSColor { .secondaryLabelColor }
        public static var tertiaryLabel: NSColor { .tertiaryLabelColor }
        public static var controlBackground: NSColor { .controlBackgroundColor }
        public static var textBackground: NSColor { .textBackgroundColor }
        public static var canvasBackdrop: NSColor { nsPair(0xECECEC, 0x1C1C1E) }
        public static var paper: NSColor { .white }
        public static var accent: NSColor { .controlAccentColor }
        public static var systemRed: NSColor { .systemRed }
        public static var gridLine: NSColor { nsPair(0xE3E3E3, 0x38383A) }
        public static var gridHeaderFill: NSColor { nsPair(0xF5F5F5, 0x2A2A2C) }
        public static var gridReadOnlyFill: NSColor { nsPair(0xFAFAFA, 0x232325) }
        public static var roleX: NSColor { nsPair(0x4F7396, 0x8FB0CC) }
        public static var roleY: NSColor { nsPair(0x6B6B6B, 0xA0A0A0) }
        public static var roleZ: NSColor { nsPair(0x75659A, 0xA99BD0) }
        public static var roleError: NSColor { nsPair(0x94753F, 0xC9A86C) }
        public static var roleLabel: NSColor { nsPair(0x4F8560, 0x8FBF9A) }
        public static var gridSelectionFill: NSColor {
            .controlAccentColor.withAlphaComponent(0.14)
        }

        public static func roleColor(_ role: ColumnRoleKind) -> NSColor {
            switch role {
            case .x: return roleX
            case .y, .none: return roleY
            case .z: return roleZ
            case .xError, .yError: return roleError
            case .label: return roleLabel
            }
        }
    }

    /// AppKit text attributes matching the `Fonts` tokens.
    public enum NSFonts {
        public static var data: NSFont {
            .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        }
        public static var dataHeader: NSFont { .systemFont(ofSize: 12, weight: .medium) }
        public static var dataMeta: NSFont { .systemFont(ofSize: 10) }
        public static var control: NSFont { .systemFont(ofSize: 11) }
        public static var body: NSFont { .systemFont(ofSize: 13) }
        public static var formula: NSFont {
            .monospacedSystemFont(ofSize: 12, weight: .regular)
        }
        public static var icon: NSFont { .systemFont(ofSize: 13) }
    }

    public static let gridLine = pair(0xE3E3E3, 0x38383A)
    public static let gridHeaderFill = pair(0xF5F5F5, 0x2A2A2C)
    public static let gridReadOnlyFill = pair(0xFAFAFA, 0x232325)
    public static let canvasBackdrop = pair(0xECECEC, 0x1C1C1E)
    public static let roleX = pair(0x4F7396, 0x8FB0CC)
    public static let roleY = pair(0x6B6B6B, 0xA0A0A0)
    public static let roleZ = pair(0x75659A, 0xA99BD0)
    public static let roleError = pair(0x94753F, 0xC9A86C)
    public static let roleLabel = pair(0x4F8560, 0x8FBF9A)

    /// Selected range: the accent at 14 % (light) / 24 % (dark).
    public static var gridSelectionFill: Color {
        accent.opacity(0.14)
    }

    /// Unreadable cell tint in the import preview.
    public static var unreadableCellFill: Color {
        systemRed.opacity(0.14)
    }

    /// Sidebar selection (list already uses the system colour; for drawn bits).
    public static var sidebarSelection: Color {
        accent.opacity(0.14)
    }

    public static func roleColor(_ role: ColumnRole) -> Color {
        switch role {
        case .x: return roleX
        case .y, .none: return roleY
        case .z: return roleZ
        case .xError, .yError: return roleError
        case .label: return roleLabel
        }
    }
}

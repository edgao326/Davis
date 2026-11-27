public enum ColumnRolePalette {
    public static func hex(for role: ColumnRole, dark: Bool = false) -> UInt32 {
        switch role {
        case .x: return dark ? 0x8FB0E0 : 0x3669AA
        case .y: return dark ? 0x8BCB9A : 0x347647
        case .xError, .yError: return dark ? 0xE49793 : 0xB84540
        default: return dark ? 0xA0A0A0 : 0x6B6B6B
        }
    }

    public static func plotColor(for role: ColumnRole) -> RGBA {
        RGBA(hex: String(hex(for: role), radix: 16)) ?? .black
    }
}

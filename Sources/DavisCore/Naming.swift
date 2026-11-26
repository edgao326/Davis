import Foundation

public enum Naming {
    public static func cleaned(_ name: String) -> String {
        name.replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    public static func unique(_ base: String, existing: Set<String>) -> String {
        let clean = cleaned(base).isEmpty ? "Untitled" : cleaned(base)
        if !existing.contains(clean) { return clean }
        var index = 2
        while existing.contains("\(clean) \(index)") { index += 1 }
        return "\(clean) \(index)"
    }
}

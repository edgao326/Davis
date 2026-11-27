import Foundation

public enum Naming {
    public static func columnName(at index: Int) -> String {
        var index = index
        var name = ""
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        repeat {
            name.append(alphabet[index % alphabet.count])
            index = index / alphabet.count - 1
        } while index >= 0
        return String(name.reversed())
    }

    public static func availableColumnName(startingAt index: Int, existing: Set<String>) -> String {
        var index = index
        while existing.contains(columnName(at: index)) { index += 1 }
        return columnName(at: index)
    }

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

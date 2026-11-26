import Foundation

public enum Suggestions {
    public static func nearest(_ name: String, in candidates: [String], maximumDistance: Int = 2) -> String? {
        var best: (name: String, distance: Int)?
        for candidate in candidates.sorted() {
            let distance = editDistance(name, candidate)
            if distance <= maximumDistance && (best == nil || distance < (best?.distance ?? Int.max)) {
                best = (candidate, distance)
            }
        }
        return best?.name
    }

    public static func editDistance(_ a: String, _ b: String) -> Int {
        let left = Array(a)
        let right = Array(b)
        var row = Array(0...right.count)
        for i in 1...max(left.count, 1) {
            guard i <= left.count else { break }
            var previous = row[0]
            row[0] = i
            for j in 1...max(right.count, 1) {
                guard j <= right.count else { break }
                let old = row[j]
                let cost = left[i - 1] == right[j - 1] ? 0 : 1
                row[j] = min(row[j] + 1, row[j - 1] + 1, previous + cost)
                previous = old
            }
        }
        return row[right.count]
    }
}

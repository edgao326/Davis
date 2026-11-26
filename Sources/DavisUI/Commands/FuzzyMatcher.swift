import Foundation

/// Case-insensitive subsequence matching for the command palette: the score
/// favours word starts and consecutive characters; ties break on the shorter
/// title (part-2 brief M2).
public enum FuzzyMatcher {
    /// One scored hit, or nil when `query` is not a subsequence of `title`.
    public static func match(query: String, title: String) -> Int? {
        guard !query.isEmpty else { return 0 }
        let q = Array(query.lowercased())
        let t = Array(title.lowercased())
        var qi = 0
        var score = 0
        var consecutive = 0
        var ti = 0
        while ti < t.count, qi < q.count {
            if t[ti] == q[qi] {
                var bonus = 1
                if ti == 0 || t[ti - 1] == " " || t[ti - 1] == "(" {
                    bonus += 8  // word start
                } else if title[title.index(title.startIndex, offsetBy: ti)].isUppercase {
                    bonus += 4  // camel-hump start
                }
                consecutive += 1
                if consecutive > 1 { bonus += 3 }
                score += bonus
                qi += 1
            } else {
                consecutive = 0
            }
            ti += 1
        }
        return qi == q.count ? score : nil
    }

    public struct Hit: Equatable {
        public var index: Int
        public var score: Int
    }

    /// Indices into `titles` sorted by score, then shorter title, then order.
    public static func rank(query: String, titles: [String]) -> [Int] {
        titles.indices.compactMap { index -> Hit? in
            match(query: query, title: titles[index])
                .map { Hit(index: index, score: $0) }
        }
        .sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if titles[a.index].count != titles[b.index].count {
                return titles[a.index].count < titles[b.index].count
            }
            return a.index < b.index
        }
        .map { $0.index }
    }
}

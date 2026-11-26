import Testing

@testable import DavisUI

@Test func nonSubsequenceDoesNotMatch() {
    #expect(FuzzyMatcher.match(query: "zzz", title: "Add Column") == nil)
}

@Test func emptyQueryMatchesEverything() {
    #expect(FuzzyMatcher.match(query: "", title: "Anything") == 0)
}

@Test func spacedQueryMatchesAcrossWords() {
    // "add col" finds "Add Column" (the letters are a subsequence).
    #expect(FuzzyMatcher.match(query: "add col", title: "Add Column") != nil)
}

@Test func addColumnBeatsLooseMatchesForAddCol() {
    let titles = ["Add Column", "Insert Column Left", "Mirror Vertically"]
    let ranked = FuzzyMatcher.rank(query: "add col", titles: titles)
    #expect(ranked.first == 0)
}

@Test func insertColumnLeftBeatsMirrorVerticallyForIc() {
    // "ic" hits the I and C word-starts of "Insert Column Left"; in
    // "Mirror Vertically" both letters fall mid-word.
    let titles = ["Mirror Vertically", "Insert Column Left"]
    let ranked = FuzzyMatcher.rank(query: "ic", titles: titles)
    #expect(ranked.first == 1)
}

@Test func wordStartBeatsMidWord() {
    let start = FuzzyMatcher.match(query: "c", title: "Copy")!
    let mid = FuzzyMatcher.match(query: "c", title: "Documents")!
    #expect(start > mid)
}

@Test func shorterTitleWinsTies() {
    let titles = ["Open File In Editor", "Open"]
    let ranked = FuzzyMatcher.rank(query: "open", titles: titles)
    #expect(ranked.first == 1)
}

@Test func nonMatchesAreExcluded() {
    let ranked = FuzzyMatcher.rank(query: "col", titles: ["Paste", "Add Column"])
    #expect(ranked == [1])
}

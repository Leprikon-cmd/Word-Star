//
//  LetterSetGenerator.swift
//  Word Star
//
//  Created by Евгений Зотчик on 28.05.2025.
//
import Foundation

// 🧱 Структура одного игрового набора: буквы + допустимые слова
struct LetterSet: Sendable {
    let letters: [Character]    // 🟡 5 букв, включая повторы
    let words: Set<String>      // ✅ допустимые слова
    let seedWord: String?
}

/// Words kept in the signed dictionary may contain punctuation, but game boards
/// are built only from uninterrupted letter sequences.
enum GameWordEligibility {
    private static let excludedDashScalars: Set<Unicode.Scalar> = Set([
        "-", "\u{00AD}", "\u{2010}", "\u{2011}", "\u{2012}", "\u{2013}",
        "\u{2014}", "\u{2015}", "\u{2212}", "\u{FE63}", "\u{FF0D}"
    ].compactMap(Unicode.Scalar.init))

    static func isPlayable(_ word: String) -> Bool {
        !word.unicodeScalars.contains(where: excludedDashScalars.contains)
    }
}

enum OrdinaryVictoryRules {
    static let target = 30
    static let sevenLetterTarget = 200
    static let nineLetterTarget = 350
    static let maximumRequiredWordLength = 5

    static func target(for letterCount: Int) -> Int {
        switch letterCount {
        case 7: sevenLetterTarget
        case 9: nineLetterTarget
        default: target
        }
    }

    static func minimumDistinctWords(for letterCount: Int) -> Int {
        letterCount == 7 || letterCount == 9 ? letterCount : 0
    }

    static func baseScore(foundWords: some Sequence<String>, validWords: some Sequence<String>) -> Int {
        Set(foundWords).intersection(Set(validWords)).reduce(0) { $0 + GameViewModel.stars(forLength: $1.count) }
    }

    static func shortMediumPoints(words: some Sequence<String>, letterCount: Int,
                                  seedWord: String?) -> Int {
        guard letterCount >= 2 else { return 0 }
        let maximumLength = min(maximumRequiredWordLength, letterCount)
        return Set(words).reduce(into: 0) { total, word in
            guard word != seedWord, (2...maximumLength).contains(word.count) else { return }
            // Older saves did not always retain the seed. Conservatively avoid
            // making any board-length word mandatory when its identity is unknown.
            if seedWord == nil && word.count == letterCount { return }
            total += GameViewModel.stars(forLength: word.count)
        }
    }

    static func threshold(words: some Sequence<String>, letterCount: Int,
                          seedWord: String?) -> Int {
        let distinct = Set(words).filter { $0.count >= 2 }.count
        let requiredCount = minimumDistinctWords(for: letterCount)
        guard distinct >= requiredCount else { return 0 }
        let available = shortMediumPoints(words: words, letterCount: letterCount, seedWord: seedWord)
        if letterCount == 7 || letterCount == 9 {
            let required = target(for: letterCount)
            return available >= required ? required : 0
        }
        return min(target, available)
    }
}

// 🔁 Генератор набора букв: выбирает 5 букв и ищет все возможные слова
final class LetterSetGenerator {

    private struct Candidate {
        let word: String
        let symbols: Set<Character>
        let length: Int
    }

    private let LETTER_COUNT = 5          // 🔢 размер набора
    private let dictionary: DictionaryManager

    init(dictionary: DictionaryManager) {
        self.dictionary = dictionary
    }

    // 🎯 Основная функция генерации
    func generateSet() -> LetterSet? {
        Self.generateSet(from: dictionary.getWords(), letterCount: LETTER_COUNT)
    }

    func generateSet(letterCount: Int) -> LetterSet? {
        Self.generateSet(from: dictionary.getWords(), letterCount: letterCount)
    }

    /// Pure value-only search for use away from the main thread.
    static func generateSet(from allWords: Set<String>, letterCount: Int, maxCandidates: Int = 256) -> LetterSet? {
        var random = SystemRandomNumberGenerator()
        return generateSet(from: allWords, letterCount: letterCount,
                           maxCandidates: maxCandidates, using: &random)
    }

    static func generateSet<R: RandomNumberGenerator>(from allWords: Set<String>, letterCount: Int,
                                                        maxCandidates: Int = 256,
                                                        using random: inout R) -> LetterSet? {
        guard letterCount >= 2, maxCandidates > 0, !Task.isCancelled else { return nil }

        let prepared = allWords.compactMap { word -> Candidate? in
            guard !Task.isCancelled, word.count >= 2, GameWordEligibility.isPlayable(word) else { return nil }
            return Candidate(word: word, symbols: Set(word), length: word.count)
        }
        guard !Task.isCancelled else { return nil }

        let byLength = Dictionary(grouping: prepared, by: \.length)
        let maximumShortMediumLength = min(OrdinaryVictoryRules.maximumRequiredWordLength, letterCount)
        let shortMediumBySymbols = Dictionary(grouping: prepared.filter {
            (2...maximumShortMediumLength).contains($0.length)
        }, by: \.symbols)
        let viableBases = (byLength[letterCount] ?? []).filter { base in
            Self.hasShortMediumAlternative(to: base.word, symbols: base.symbols,
                                           groupedWords: shortMediumBySymbols)
        }
        let candidates = viableBases.sorted { $0.word < $1.word }
            .shuffled(using: &random).prefix(maxCandidates)

        for base in candidates {
            guard !Task.isCancelled else { return nil }
            let matching = prepared.filter { candidate in
                !Task.isCancelled && candidate.symbols.isSubset(of: base.symbols)
            }
            guard !Task.isCancelled else { return nil }
            guard matching.count >= max(letterCount, OrdinaryVictoryRules.minimumDistinctWords(for: letterCount)),
                  matching.contains(where: { $0.length >= letterCount }) else { continue }
            guard OrdinaryVictoryRules.threshold(words: matching.map(\.word), letterCount: letterCount,
                                                 seedWord: base.word) > 0 else { continue }
            let baseLetters = Array(base.word)
            let letters: [Character]
            if letterCount == 7 || letterCount == 9 {
                guard let layout = AtlasBoardGeometry.safeRandomLayout(letters: baseLetters, answer: base.word,
                                                                        using: &random) else { continue }
                letters = layout
            } else {
                letters = baseLetters
            }
            return LetterSet(letters: letters, words: Set(matching.map(\.word)), seedWord: base.word)
        }
        return nil
    }

    private static func hasShortMediumAlternative(to seedWord: String, symbols: Set<Character>,
                                                   groupedWords: [Set<Character>: [Candidate]]) -> Bool {
        let alphabet = Array(symbols)
        guard alphabet.count < Int.bitWidth else { return false }
        for subsetMask in 0..<(1 << alphabet.count) {
            var subset = Set<Character>()
            for index in alphabet.indices where subsetMask & (1 << index) != 0 {
                subset.insert(alphabet[index])
            }
            if groupedWords[subset]?.contains(where: { $0.word != seedWord }) == true { return true }
        }
        return false
    }

}

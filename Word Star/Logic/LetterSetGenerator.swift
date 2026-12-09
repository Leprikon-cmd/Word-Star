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
        guard letterCount > 0, maxCandidates > 0, !Task.isCancelled else { return nil }

        let prepared = allWords.compactMap { word -> Candidate? in
            guard !Task.isCancelled, word.count >= 2 else { return nil }
            return Candidate(word: word, symbols: Set(word), length: word.count)
        }
        guard !Task.isCancelled else { return nil }

        let byLength = Dictionary(grouping: prepared, by: \.length)
        let candidates = (byLength[letterCount] ?? []).sorted { $0.word < $1.word }
            .shuffled(using: &random).prefix(maxCandidates)

        for base in candidates {
            guard !Task.isCancelled else { return nil }
            let matching = prepared.filter { candidate in
                !Task.isCancelled && candidate.symbols.isSubset(of: base.symbols)
            }
            guard !Task.isCancelled else { return nil }
            guard matching.count >= letterCount,
                  matching.contains(where: { $0.length >= letterCount }) else { continue }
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

}

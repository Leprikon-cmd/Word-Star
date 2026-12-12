//
//  GameLogic.swift
//  Word Star
//
//  Created by Евгений Зотчик on 28.05.2025.
//

import Foundation

/// Хранит данные текущей партии и проверяет допустимость введённого слова.
final class GameLogic {
    
    // 🔠 Буквы уровня (только для чтения извне)
    private(set) var currentLetters: [Character] = []
    
    // ✅ Допустимые слова (в нижнем регистре)
    private(set) var validWords: Set<String> = []
    
    func load(_ set: LetterSet) {
        currentLetters = set.letters
        validWords = set.words
    }
    
    // MARK: - ✅ Проверка слова
    
    /// Проверяет, является ли слово допустимым
    func isValidWord(_ input: String) -> Bool {
        let word = input.lowercased()
        return word.count >= 2 && validWords.contains(word)
    }
    
    // MARK: - 📤 Получение данных
    
    /// Возвращает список допустимых слов
    func getValidWords() -> [String] {
        return Array(validWords)
    }
    
    // MARK: - 💾 Восстановление состояния
    
    /// Загружает ранее сохранённое состояние уровня
    func loadState(letters: [Character], validWords: [String]) {
        self.currentLetters = letters
        self.validWords = Set(validWords)
    }
}

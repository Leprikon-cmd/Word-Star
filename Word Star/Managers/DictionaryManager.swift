//
//  DictionaryManager.swift
//  Word Star
//
//  Created by Евгений Зотчик on 28.05.2025.
//

import Foundation
import Combine

// 📘 Структура одного словарного элемента
struct DictionaryItem: Codable {
    let word: String
    let definition: String
    let author: String
}

// 📘 Менеджер словаря — Singleton + ObservableObject
class DictionaryManager: ObservableObject {
    static let shared = DictionaryManager() // 🔂 глобальный доступ

    // WS-016 F4 verified these metadata/source mismatches in the local corpus.
    // Keep only these reviewed pairs out of new game pools; a global signature
    // intersection would change many unrelated entries that have not been audited.
    private static let missingSignedArticles: [String: Set<String>] = [
        "вы": ["С. И. Ожегов"],
        "на": ["С. И. Ожегов", "В. И. Даль"],
        "па": ["С. И. Ожегов"],
        "расшить": ["С. И. Ожегов"],
        "сера": ["С. И. Ожегов"],
        "тис": ["С. И. Ожегов"],
        "трактат": ["С. И. Ожегов"],
        "дневный": ["А. П. Евгеньева"]
    ]
    
    private let settings: SettingsManager
    private let dictionaryURL: URL?
    private var didLoad = false
    private var cachedAuthors: Set<String>?

    init(settings: SettingsManager = .shared,
         dictionaryURL: URL? = Bundle.main.url(forResource: "dictionary", withExtension: "json")) {
        self.settings = settings
        self.dictionaryURL = dictionaryURL
        loadWords()
    }
    
    // 🔤 Все слова — множество слов в нижнем регистре
    private var allWords: Set<String> = []
    
    // 🧠 Полный словарь: слово → DictionaryItem (определение + автор)
    private var fullDictionary: [String: DictionaryItem] = [:]
    
    // 📥 Загрузка из dictionary.json в бандле
    func loadWords() {
        guard !didLoad else { return }
        didLoad = true
        guard let url = dictionaryURL else {
            print("❌ Файл словаря не найден")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let items = try decoder.decode([DictionaryItem].self, from: data)

            for item in items {
                fullDictionary[item.word.lowercased()] = item
            }

        } catch {
            print("💥 Ошибка загрузки словаря: \(error.localizedDescription)")
        }
    }

    private func isIncluded(_ item: DictionaryItem, authors: Set<String>) -> Bool {
        let itemAuthors = item.author.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let missingArticles = Self.missingSignedArticles[item.word.lowercased()] ?? []
        return !itemAuthors.contains("нет")
            && itemAuthors.contains { authors.contains($0) && !missingArticles.contains($0) }
    }
    
    // 🔒 Проверка, разрешено ли показывать определение слова (по автору)
    func isDefinitionVisible(for item: DictionaryItem) -> Bool {
        isIncluded(item, authors: settings.enabledAuthors)
    }
    
    // 🔍 Получить все слова
    func getWords() -> Set<String> {
        let authors = settings.enabledAuthors
        if cachedAuthors != authors {
            allWords = Set(fullDictionary.compactMap { word, item in
                isIncluded(item, authors: authors) ? word : nil
            })
            cachedAuthors = authors
        }
        return allWords
    }
    
    func getDefinition(for word: String) -> String {
        getDefinition(for: word, enabledAuthors: settings.enabledAuthors)
    }

    func getDefinition(for word: String, enabledAuthors enabled: Set<String>) -> String {
        guard let item = fullDictionary[word.lowercased()], isIncluded(item, authors: enabled) else {
            return "Нет определения"
        }
        
        // если определение не содержит подписи авторов — просто проверим по мета-автору
        if !item.definition.contains("\n/") {
            let authors = item.author.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            for a in authors {
                if enabled.contains(a) {
                    return "\(item.definition)\n/\(a)/"
                }
            }
            return "Нет определения"
        }
        
        // ищем блоки: определение + подпись
        let pattern = #"(?s)(.*?)(?:\n/([^/]+?)/)"#
        var result: [String] = []
        
        let regex = try? NSRegularExpression(pattern: pattern, options: [])
        let matches = regex?.matches(in: item.definition, options: [], range: NSRange(item.definition.startIndex..., in: item.definition)) ?? []
        
        for match in matches {
            if match.numberOfRanges == 3,
               let defRange = Range(match.range(at: 1), in: item.definition),
               let authorRange = Range(match.range(at: 2), in: item.definition) {
                
                let def = item.definition[defRange].trimmingCharacters(in: .whitespacesAndNewlines)
                let author = item.definition[authorRange].trimmingCharacters(in: .whitespacesAndNewlines)
                
                if enabled.contains(author) {
                    result.append("\(def)\n/\(author)/")
                }
            }
        }
        
        return result.isEmpty ? "Нет определения" : result.joined(separator: "\n\n")
    }
}

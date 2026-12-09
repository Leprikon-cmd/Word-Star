//
//  SettingsManager.swift
//  Word Star
//
//  Created by ChatGPT & Евгений Зотчик on 30.05.2025.
//
import SwiftUI

/// 🧠 Менеджер настроек приложения с поддержкой реактивности
final class SettingsManager: ObservableObject {
    static let shared = SettingsManager() // 🧷 Синглтон

    static let supportedAuthors = ["С. И. Ожегов", "А. П. Евгеньева", "В. И. Даль", "нет"]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // 🔤 Загружаем настройки из UserDefaults
        self.selectedFont = defaults.string(forKey: "selectedFontName") ?? "DefaultFont"
        self.selectedBackground = defaults.string(forKey: "selectedBackground") ?? "default"
        self.isGameModeEnabled = defaults.bool(forKey: "isGameModeEnabled")
        self.isSoundEnabled = defaults.object(forKey: "isSoundEnabled") as? Bool ?? true
        self.selectedDictionary = defaults.string(forKey: "selectedDictionary") ?? "all"

        // 📚 Загружаем включённые авторы
        let saved = Set(defaults.stringArray(forKey: "enabledAuthors") ?? Self.supportedAuthors)
        let known = saved.intersection(Self.supportedAuthors)
        self.enabledAuthors = known.isEmpty ? Set(Self.supportedAuthors) : known
        defaults.set(Array(enabledAuthors).sorted(), forKey: "enabledAuthors")
    }

    // 🔤 Выбранный шрифт
    @Published var selectedFont: String {
        didSet {
            defaults.set(selectedFont, forKey: "selectedFontName")
        }
    }

    // 🌄 Выбранный фон
    @Published var selectedBackground: String {
        didSet {
            defaults.set(selectedBackground, forKey: "selectedBackground")
        }
    }

    // 💀 Игровой режим с жизнями
    @Published var isGameModeEnabled: Bool {
        didSet {
            defaults.set(isGameModeEnabled, forKey: "isGameModeEnabled")
        }
    }

    // 🔈 Звуки включены
    @Published var isSoundEnabled: Bool {
        didSet {
            defaults.set(isSoundEnabled, forKey: "isSoundEnabled")
        }
    }

    // ✅ Автор(ы) включённые для показа словарей
    @Published var enabledAuthors: Set<String> {
        didSet {
            let known = enabledAuthors.intersection(Self.supportedAuthors)
            if known.isEmpty {
                let previous = oldValue.intersection(Self.supportedAuthors)
                enabledAuthors = previous.isEmpty ? Set(Self.supportedAuthors) : previous
            } else if enabledAuthors != known {
                enabledAuthors = known
            }
            let arrayToSave = Array(enabledAuthors).sorted()
            defaults.set(arrayToSave, forKey: "enabledAuthors")
        }
    }

    func setAuthor(_ author: String, enabled: Bool) {
        guard Self.supportedAuthors.contains(author) else { return }
        if enabled {
            enabledAuthors.insert(author)
        } else if enabledAuthors.count > 1 {
            enabledAuthors.remove(author)
        }
    }

    // 📚 Выбранный словарь (сейчас не используется, но пусть останется)
    @Published var selectedDictionary: String {
        didSet {
            defaults.set(selectedDictionary, forKey: "selectedDictionary")
        }
    }

    // 🧼 Сброс всех настроек
    func resetAll() {
        selectedFont = "DefaultFont"
        selectedBackground = "default"
        isGameModeEnabled = false
        isSoundEnabled = true
        selectedDictionary = "all"
        enabledAuthors = Set(Self.supportedAuthors)
    }
}

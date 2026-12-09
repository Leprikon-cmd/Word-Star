import SwiftUI

private struct FoundWordEntry: Identifiable {
    let word: String
    let count: Int
    var id: String { word }
}

struct FoundWordsView: View {
    @EnvironmentObject private var stats: StatsManager
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var isPresentedModally = false

    private var entries: [FoundWordEntry] {
        stats.foundWords.keys
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .compactMap { word in
                guard let count = stats.foundWords[word] else { return nil }
                return FoundWordEntry(word: word, count: count)
            }
    }

    private var filteredEntries: [FoundWordEntry] {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedQuery.isEmpty else { return entries }
        return entries.filter { $0.word.localizedCaseInsensitiveContains(normalizedQuery) }
    }

    var body: some View {
        wordList
        .background(AtlasTheme.paper.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("Слова")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isPresentedModally {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Готово") { dismiss() }
                        .frame(minHeight: 44)
                        .accessibilityLabel("Закрыть коллекцию слов")
                }
            }
        }
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(AtlasTheme.ink)
    }

    private var wordList: some View {
        List {
            if stats.foundWords.isEmpty {
                emptyState(
                    title: "Коллекция пока пуста",
                    message: "Соберите первое слово в обычной игре."
                )
            } else if filteredEntries.isEmpty {
                emptyState(
                    title: "Ничего не найдено",
                    message: "Измените запрос или очистите поиск."
                )
            } else {
                Section {
                    ForEach(filteredEntries) { entry in
                        NavigationLink {
                            DefinitionOverlay(word: entry.word)
                                .navigationTitle(entry.word.uppercased())
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
                                .toolbarBackground(.visible, for: .navigationBar)
                                .toolbarColorScheme(.light, for: .navigationBar)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "book.closed")
                                    .foregroundStyle(AtlasTheme.paperSecondary)
                                Text(entry.word)
                                    .font(.body)
                                    .foregroundStyle(AtlasTheme.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Text("×\(entry.count)")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(AtlasTheme.paperSecondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(AtlasTheme.ink.opacity(0.42))
                            }
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(AtlasTheme.paperCard)
                        .accessibilityLabel("\(entry.word), зарегистрированных находок: \(entry.count)")
                        .accessibilityHint("Открывает статью в выбранных словарях")
                    }
                }
            }

            Section {
                Text("×N — число зарегистрированных находок, не попыток.")
                    .font(.footnote)
                    .foregroundStyle(AtlasTheme.paperSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(AtlasTheme.paper)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AtlasTheme.paper)
        .searchable(text: $query,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Найти слово")
    }

    private func emptyState(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AtlasTheme.ink)
            Text(message)
                .font(.body)
                .foregroundStyle(AtlasTheme.paperSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 12)
        .listRowBackground(AtlasTheme.paperCard)
    }
}

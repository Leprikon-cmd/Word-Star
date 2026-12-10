import SwiftUI

struct FoundWordsView: View {
    @EnvironmentObject private var stats: StatsManager
    @State private var query = ""

    private var groups: [(key: String, value: [String])] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = stats.foundWords.keys
            .filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        return Dictionary(grouping: words, by: { String($0.prefix(1)).uppercased() })
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
    }

    var body: some View {
        AtlasNightPage(title: "Мои слова", backID: "atlas-words-back") {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").accessibilityHidden(true)
                TextField("Найти слово", text: $query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("atlas-words-search")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Очистить поиск")
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .background(AtlasTheme.surface.opacity(0.66), in: Capsule())
            .overlay(Capsule().strokeBorder(AtlasTheme.secondary.opacity(0.65)))

            if groups.isEmpty {
                Text(stats.foundWords.isEmpty ? "Коллекция пока пуста" : "Ничего не найдено")
                    .foregroundStyle(AtlasTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(groups, id: \.key) { group in
                        HStack(spacing: 12) {
                            Text(group.key)
                                .font(.custom("CormorantGaramond-Regular", size: 24, relativeTo: .title3))
                                .foregroundStyle(AtlasTheme.gold)
                                .accessibilityAddTraits(.isHeader)
                            AtlasNightDivider()
                        }
                        ForEach(group.value, id: \.self) { word in
                            NavigationLink {
                                DefinitionOverlay(word: word)
                                    .navigationTitle(word.uppercased())
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar(.visible, for: .navigationBar)
                                    .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
                                    .toolbarBackground(.visible, for: .navigationBar)
                                    .toolbarColorScheme(.light, for: .navigationBar)
                                    .tint(AtlasTheme.ink)
                            } label: {
                                AtlasNightRow(title: word)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

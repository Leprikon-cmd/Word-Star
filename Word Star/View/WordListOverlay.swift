import SwiftUI

private struct WordSection: Identifiable {
    let length: Int
    let words: [String]
    var id: Int { length }
}

struct WordListOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    var onClose: () -> Void
    @State private var selectedWord: String?

    private var sortedWords: [String] {
        viewModel.validWords.sorted { $0.count == $1.count ? $0 < $1 : $0.count > $1.count }
    }

    private var sections: [WordSection] {
        let grouped = Dictionary(grouping: sortedWords, by: \.count)
        return grouped.keys.sorted(by: >).map { WordSection(length: $0, words: grouped[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let selectedWord {
                    DefinitionOverlay(word: selectedWord)
                } else {
                    wordList
                }
            }
            .background(AtlasTheme.paper.ignoresSafeArea())
            .navigationTitle(selectedWord.map { $0.uppercased() } ?? "Слова партии")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if selectedWord != nil { selectedWord = nil } else { onClose() }
                    } label: {
                        Image(systemName: selectedWord == nil ? "xmark" : "chevron.left")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(selectedWord == nil ? "Закрыть список слов" : "Вернуться к списку слов")
                    .accessibilityIdentifier(selectedWord == nil ? "atlas-word-list-close" : "atlas-definition-close")
                }
            }
        }
        .tint(AtlasTheme.ink)
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
    }

    private var wordList: some View {
        List {
            if viewModel.isSurrendered {
                Section {
                    Text("Партия завершена. Все ответы раскрыты.")
                        .font(.subheadline).foregroundStyle(AtlasTheme.paperSecondary)
                }
            }
            ForEach(sections) { section in
                Section {
                    ForEach(section.words, id: \.self) { word in
                        let revealed = viewModel.isSurrendered || viewModel.foundWords.contains(word)
                        if revealed {
                            Button { selectedWord = word } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "sparkle").foregroundStyle(AtlasTheme.paperSecondary)
                                    Text(word).foregroundStyle(AtlasTheme.ink).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 4)
                                    if let mission = viewModel.tutorialMission {
                                        Text(viewModel.tutorialCoreWords.contains(word) ? "Основное" : "Бонус")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(viewModel.tutorialCoreWords.contains(word) ? AtlasTheme.gold : AtlasTheme.paperSecondary)
                                    }
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(AtlasTheme.ink.opacity(0.45))
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(AtlasTheme.paper)
                        } else {
                            Label("\(word.count) букв", systemImage: "circle")
                                .font(.body).foregroundStyle(AtlasTheme.paperSecondary)
                                .padding(.vertical, 3)
                                .accessibilityLabel("Скрытое слово, \(word.count) букв")
                                .listRowBackground(AtlasTheme.paper)
                        }
                    }
                } header: {
                    Text("\(section.length) букв")
                        .font(.custom("CormorantGaramond-Regular", size: 20, relativeTo: .headline))
                        .foregroundStyle(AtlasTheme.paperSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AtlasTheme.paper)
    }
}

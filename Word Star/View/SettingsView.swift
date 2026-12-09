import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsManager
    @State private var showResetConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                fontSection
                dictionarySection
                resetSection
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(AtlasTheme.ink)
        .alert("Сбросить настройки?", isPresented: $showResetConfirmation) {
            Button("Сбросить", role: .destructive) { settings.resetAll() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Будут включены все источники словарей. Текущая партия и статистика сохранятся.")
        }
    }

    private var fontSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Оформление")
            Text("Основной текст набран системным шрифтом и поддерживает Dynamic Type. Для крупных книжных заголовков используется Cormorant Garamond.")
                .font(.body)
                .foregroundStyle(AtlasTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .atlasPaperCard()
    }

    private var dictionarySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Толковый словарь")
            Text("Выберите хотя бы одного автора. Набор слов применяется при создании нового уровня, а авторы также фильтруют определения. Уже начатый уровень не меняется.")
                .font(.body)
                .foregroundStyle(AtlasTheme.ink)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(SettingsManager.supportedAuthors, id: \.self) { author in
                Toggle(isOn: Binding(
                    get: { settings.enabledAuthors.contains(author) },
                    set: { settings.setAuthor(author, enabled: $0) }
                )) {
                    Text(authorLabel(author))
                        .font(.body)
                        .foregroundStyle(AtlasTheme.ink)
                }
                .disabled(settings.enabledAuthors.count == 1 && settings.enabledAuthors.contains(author))
                .tint(AtlasTheme.paperSecondary)
                .padding(.vertical, 4)
                Rectangle().fill(AtlasTheme.ink.opacity(0.1)).frame(height: 1)
            }
        }
        .atlasPaperCard()
    }

    private var resetSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Сброс настроек")
            Text("Включить все источники словарей. Партия и статистика останутся без изменений.")
                .font(.body)
                .foregroundStyle(AtlasTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button { showResetConfirmation = true } label: {
                Label("Вернуть настройки по умолчанию", systemImage: "arrow.counterclockwise")
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .tint(AtlasTheme.ink)
            .accessibilityIdentifier("atlas-settings-reset")
        }
        .atlasPaperCard()
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.custom("CormorantGaramond-Regular", size: 28, relativeTo: .title2))
            .foregroundStyle(AtlasTheme.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func authorLabel(_ author: String) -> String {
        author == "нет" ? "GitHub-словарь без определений" : author
    }
}

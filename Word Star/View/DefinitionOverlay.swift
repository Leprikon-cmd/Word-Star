import SwiftUI

struct DefinitionOverlay: View {
    @EnvironmentObject private var settings: SettingsManager
    let word: String

    private var availableDefinition: String? {
        let definition = DictionaryManager.shared
            .getDefinition(for: word, enabledAuthors: settings.enabledAuthors)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !definition.isEmpty, definition != "Нет определения" else { return nil }

        let lines = definition.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if lines.count == 1, isAuthorSignature(lines[0]) { return nil }
        if lines.count == 2, lines[0].lowercased() == "словарь гитхаба", lines[1] == "/нет/" { return nil }
        return definition
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("СТАТЬЯ СЛОВАРЯ")
                    .font(.caption.weight(.medium)).tracking(2)
                    .foregroundStyle(AtlasTheme.paperSecondary)
                Text(word.uppercased())
                    .font(.custom("CormorantGaramond-Regular", size: 38, relativeTo: .largeTitle))
                    .foregroundStyle(AtlasTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Rectangle().fill(AtlasTheme.ink.opacity(0.16)).frame(height: 1)
                Text(availableDefinition ?? "Определение недоступно для выбранных словарей.")
                    .font(.body)
                    .lineSpacing(5)
                    .foregroundStyle(AtlasTheme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(24)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
    }

    private func isAuthorSignature(_ line: String) -> Bool {
        line.first == "/" && line.last == "/" && line.count > 2 && !line.dropFirst().dropLast().contains("/")
    }
}

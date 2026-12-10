import SwiftUI

struct AtlasNightPage<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var backID = "atlas-page-back"
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            AtlasSky()
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            ScrollView {
                VStack(spacing: 22) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left")
                                .font(.body.weight(.medium))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Назад")
                        .accessibilityIdentifier(backID)
                        Text(title)
                            .font(.custom("CormorantGaramond-Regular", size: 38, relativeTo: .largeTitle))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .accessibilityAddTraits(.isHeader)
                        Color.clear.frame(width: 44, height: 1).accessibilityHidden(true)
                    }
                    content
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(AtlasTheme.ivory)
        .tint(AtlasTheme.ivory)
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
    }
}

struct AtlasNightRow: View {
    let title: String
    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.custom("CormorantGaramond-Regular", size: 26, relativeTo: .title2))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.subheadline)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

struct AtlasNightDivider: View {
    var body: some View {
        Rectangle().fill(AtlasTheme.secondary.opacity(0.42)).frame(height: 1)
            .accessibilityHidden(true)
    }
}

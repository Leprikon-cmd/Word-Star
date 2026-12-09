import SwiftUI

enum AtlasTheme {
    static let night = Color(red: 0.025, green: 0.055, blue: 0.105)
    static let surface = Color(red: 0.065, green: 0.11, blue: 0.18)
    static let ivory = Color(red: 0.96, green: 0.94, blue: 0.88)
    static let paper = ivory
    static let paperCard = Color(red: 0.99, green: 0.98, blue: 0.94)
    static let ink = Color(red: 0.12, green: 0.16, blue: 0.21)
    static let paperSecondary = Color(red: 0.29, green: 0.37, blue: 0.46)
    static let secondary = Color(red: 0.66, green: 0.75, blue: 0.85)
    static let gold = Color(red: 0.79, green: 0.65, blue: 0.42)
}

struct AtlasPaperCard: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                reduceTransparency ? AtlasTheme.paper : AtlasTheme.paperCard,
                in: RoundedRectangle(cornerRadius: 18)
            )
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(AtlasTheme.ink.opacity(0.1), lineWidth: 0.7))
    }
}

extension View {
    func atlasPaperCard() -> some View {
        modifier(AtlasPaperCard())
    }
}

struct AtlasGlowingGlyph: View {
    let text: String
    let font: Font
    var isActive = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.scenePhase) private var scenePhase
    @State private var pulseLevel: CGFloat = 0

    private var shouldAnimate: Bool {
        scenePhase == .active && !reduceMotion && !accessibilitySafe
    }

    private var accessibilitySafe: Bool {
        reduceTransparency || contrast == .increased
    }

    var body: some View {
        Text(text)
            .font(font)
            .modifier(AtlasGlyphAppearance(level: pulseLevel, isActive: isActive, accessibilitySafe: accessibilitySafe))
            .task(id: shouldAnimate) {
                await runPulseCycle()
            }
    }

    @MainActor
    private func runPulseCycle() async {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { pulseLevel = 0 }

        guard shouldAnimate else { return }

        guard await pause(for: Double.random(in: 0.4...2.0)) else { return }
        while !Task.isCancelled {
            let isStrongPeak = Double.random(in: 0..<1) < 0.20
            let amplitudeRange: ClosedRange<CGFloat> = isStrongPeak ? 1.1...1.5 : 0.45...1.0
            let amplitude = CGFloat.random(in: amplitudeRange)
            let riseDuration = Double.random(in: 0.6...1.1)
            let fallDuration = Double.random(in: 1.0...1.8)

            withAnimation(.easeInOut(duration: riseDuration)) {
                pulseLevel = amplitude
            }
            guard await pause(for: riseDuration), !Task.isCancelled else { return }

            withAnimation(.easeInOut(duration: fallDuration)) {
                pulseLevel = 0
            }
            guard await pause(for: fallDuration), !Task.isCancelled else { return }
            guard await pause(for: Double.random(in: 0.4...2.0)) else { return }
        }
    }

    private func pause(for seconds: Double) async -> Bool {
        do {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            return !Task.isCancelled
        } catch {
            return false
        }
    }
}

private struct AtlasGlyphAppearance: AnimatableModifier {
    var level: CGFloat
    let isActive: Bool
    let accessibilitySafe: Bool

    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    func body(content: Content) -> some View {
        let pulse = min(max(level, 0), 1.5)
        let normalPeak = min(pulse, 1)
        let strongPeak = max(pulse - 1, 0)
        let glyphColor: Color = {
            if accessibilitySafe { return isActive ? .white : AtlasTheme.ivory }
            if isActive { return .white }
            return Color(
                red: 0.78 + 0.18 * Double(normalPeak) + 0.04 * Double(strongPeak),
                green: 0.87 + 0.11 * Double(normalPeak) + 0.02 * Double(strongPeak),
                blue: 0.98 + 0.02 * Double(normalPeak)
            )
        }()
        let innerRadius = 5 + 6 * normalPeak + 6 * strongPeak
        let outerRadius = 12 + 14 * normalPeak + 16 * strongPeak
        let innerOpacity = accessibilitySafe ? 0 : 0.52 + Double(pulse) * 0.25 + (isActive ? 0.08 : 0)
        let outerOpacity = accessibilitySafe ? 0 : 0.32 + Double(pulse) * 0.22 + (isActive ? 0.12 : 0)

        return content
            .foregroundColor(glyphColor)
            .shadow(color: Color(red: 0.68, green: 0.84, blue: 1).opacity(innerOpacity),
                    radius: accessibilitySafe ? 0 : innerRadius)
            .shadow(color: Color(red: 0.72, green: 0.87, blue: 1).opacity(outerOpacity),
                    radius: accessibilitySafe ? 0 : outerRadius)
    }
}

struct AtlasSky: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [AtlasTheme.night, AtlasTheme.surface, AtlasTheme.night], startPoint: .topLeading, endPoint: .bottomTrailing)
                if UIImage(named: "AtlasNightSky") != nil {
                    Image("AtlasNightSky").resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                } else {
                    Canvas { context, size in
                        // Fixed arithmetic positions: no random changes during body updates.
                        for index in 0..<180 {
                            let x = CGFloat((index * 137 + 23) % 997) / 997 * size.width
                            let y = CGFloat((index * 293 + 79) % 991) / 991 * size.height
                            let radius: CGFloat = index % 11 == 0 ? 1.2 : 0.6
                            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2)), with: .color(.white.opacity(index % 5 == 0 ? 0.55 : 0.22)))
                        }
                    }
                }
                LinearGradient(colors: [.black.opacity(0.3), .clear, .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea().accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct AtlasButtonStyle: ButtonStyle {
    var primary = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 13)
            .frame(minHeight: 48)
            .foregroundStyle(primary ? AtlasTheme.night : AtlasTheme.ivory)
            .background(primary ? AtlasTheme.ivory : AtlasTheme.surface.opacity(reduceTransparency ? 1 : 0.76), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(primary ? .clear : AtlasTheme.secondary.opacity(0.5), lineWidth: 0.7))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct AtlasModal<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            AtlasTheme.night.opacity(0.8).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    Text(title).font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                    content
                }
                .padding(24).frame(maxWidth: 390)
                .background(AtlasTheme.surface, in: RoundedRectangle(cornerRadius: 28))
                .padding(20)
            }
            .frame(maxHeight: 560)
        }
        .foregroundStyle(AtlasTheme.ivory)
        .accessibilityAddTraits(.isModal)
    }
}

import SwiftUI
import UIKit

struct GameBoardView: View {
    @ObservedObject var viewModel: GameViewModel
    var fieldSide: CGFloat? = nil
    @Binding var requestedDefinitionWord: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onVictoryRevealChange: (Bool) -> Void = { _ in }
    var onNewWordFound: (String) -> Void = { _ in }
    var onAlreadyFoundWord: (String) -> Void = { _ in }
    var onRejectedWord: () -> Void = {}
    var clearTransientEffectsToken: Int = 0
    var pendingVictory: Bool = false
    var guidedHintRoute: [Int] = []
    @State private var revealTask: Task<Void, Never>?
    @State private var showDefinition = false
    @State private var selectedArticleWord: String?

    var body: some View {
        VStack(spacing: 8) {
            currentInputPanel

            AtlasLetterField(letters: viewModel.letters, disabled: viewModel.isSurrendered || pendingVictory,
                             guidedHintRoute: guidedHintRoute,
                             onStart: { viewModel.clearSelection() },
                             onLetter: { viewModel.addLetter($0) },
                             onGeometryChange: { viewModel.clearSelection() },
                             onEnd: { capture in
                                 let word = viewModel.getWord()
#if DEBUG
                                 if ProcessInfo.processInfo.arguments.contains("--atlas-trace-diagnostic") {
                                     NSLog("WS074_TOUCH word=\(word) vertices=\(capture.visitedIndices)")
                                 }
#endif
                                 guard !word.isEmpty else { return }
                                 let before = viewModel.foundWords
                                 viewModel.tryAddWord(word)
                                 let after = viewModel.foundWords
                                 if after.count > before.count && after.contains(word) {
                                     viewModel.recordGestureTrace(AtlasGestureTrace(word: word,
                                         visitedIndices: capture.visitedIndices,
                                         letterPositions: capture.letterPositions,
                                         pathPoints: capture.pathPoints))
                                     onNewWordFound(word)
                                     beginVictoryReveal()
                                     UIAccessibility.post(notification: .announcement, argument: "Новое созвездие: \(word)")
                                 } else if before.contains(word) {
                                     onAlreadyFoundWord(word)
                                     UIAccessibility.post(notification: .announcement, argument: "Вы уже нашли это слово: \(word)")
                                 } else {
                                     onRejectedWord()
                                     UIAccessibility.post(notification: .announcement, argument: "Попробуйте ещё")
                                 }
                                 viewModel.clearSelection()
                             })
                .aspectRatio(1, contentMode: .fit)
                .frame(width: fieldSide, height: fieldSide)
        }
        .sheet(isPresented: $showDefinition) {
            if let selectedArticleWord {
                NavigationStack {
                    DefinitionOverlay(word: selectedArticleWord)
                        .navigationTitle("Статья")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
                        .toolbarBackground(.visible, for: .navigationBar)
                        .toolbarColorScheme(.light, for: .navigationBar)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Готово") { showDefinition = false }
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("atlas-constellation-definition-close")
                            }
                        }
                }
                .tint(AtlasTheme.ink)
                .presentationDragIndicator(.visible)
            }
        }
        .onChange(of: viewModel.letters) { _ in clearTransientEffects() }
        .onChange(of: clearTransientEffectsToken) { _ in clearTransientEffects() }
        .onChange(of: requestedDefinitionWord) { word in
            guard let word else { return }
            selectedArticleWord = word
            showDefinition = true
            requestedDefinitionWord = nil
        }
        .onDisappear { clearTransientEffects() }
    }

    private var currentInputPanel: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                Text(viewModel.getWord().isEmpty ? "Ваше слово" : viewModel.getWord().uppercased())
                    .font(viewModel.getWord().isEmpty
                          ? .system(size: 14, weight: .regular)
                          : .custom("CormorantGaramond-Regular", size: 32, relativeTo: .largeTitle))
                    .tracking(viewModel.getWord().isEmpty ? 1.2 : 0.5)
                    .foregroundStyle(viewModel.getWord().isEmpty ? AtlasTheme.secondary : AtlasTheme.ivory)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(minWidth: proxy.size.width, minHeight: 62, alignment: .center)
                    .overlay(alignment: .bottom) {
                        Capsule().fill(AtlasTheme.secondary.opacity(0.4)).frame(width: 70, height: 0.5)
                    }
                }
        }
        .frame(height: 62)
        .accessibilityIdentifier("atlas-input")
    }

    private func beginVictoryReveal() {
        revealTask?.cancel()
        onVictoryRevealChange(true)
        revealTask = Task { @MainActor in
            let delay: UInt64 = reduceMotion ? 180_000_000 : 820_000_000
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled else { return }
            onVictoryRevealChange(false)
            revealTask = nil
        }
    }

    private func clearTransientEffects() {
        revealTask?.cancel()
        revealTask = nil
        showDefinition = false
        selectedArticleWord = nil
        onVictoryRevealChange(false)
    }
}

struct AtlasLetterField: View {
    let letters: [Character]
    var disabled = false
    var guidedHintRoute: [Int] = []
    var onStart: () -> Void
    var onLetter: (Character) -> Void
    var onGeometryChange: () -> Void = {}
    var onEnd: (AtlasGestureCapture) -> Void
    @ScaledMetric(relativeTo: .title) private var glyphSize: CGFloat = 30
    @State private var selection = AtlasGestureSelection()
    @State private var trailing: CGPoint?
    @State private var dragging = false
    @State private var tracePoints: [AtlasTracePoint] = []
    @State private var traceAnchors: [Bool] = []
    @State private var wasOutside = false

    var body: some View {
        GeometryReader { proxy in
            let geometry = AtlasBoardGeometry(size: proxy.size, count: letters.count)
            let points = geometry.points
            let hintedPoints = guidedHintRoute.compactMap { points.indices.contains($0) ? points[$0] : nil }
            ZStack {
                if let first = hintedPoints.first, hintedPoints.count > 1 {
                    Path { path in
                        path.move(to: first)
                        hintedPoints.dropFirst().forEach { path.addLine(to: $0) }
                    }
                    .stroke(AtlasTheme.gold.opacity(0.8),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 6]))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                if dragging && !selection.indices.isEmpty {
                    Path { path in
                        let selected = selection.indices.compactMap { points.indices.contains($0) ? points[$0] : nil }
                        if let first = selected.first {
                            path.move(to: first)
                            selected.dropFirst().forEach { path.addLine(to: $0) }
                            if let trailing { path.addLine(to: trailing) }
                        }
                    }
                    .stroke(AtlasTheme.ivory.opacity(0.72), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .accessibilityHidden(true)
                }
                ForEach(letters.indices, id: \.self) { index in
                    let active = selection.indices.last == index
                    let hintStep = guidedHintRoute.firstIndex(of: index)
                    AtlasGlowingGlyph(
                        text: String(letters[index]).uppercased(),
                        font: .system(size: min(glyphSize, 36), weight: active ? .semibold : .medium),
                        isActive: active
                    )
                    .background {
                        if geometry.starArtworkDiameter > 0 {
                            AtlasNineLetterStar()
                                .fill(AtlasTheme.secondary.opacity(active ? 0.28 : 0.16))
                                .overlay {
                                    AtlasNineLetterStar()
                                        .stroke(AtlasTheme.secondary.opacity(active ? 0.85 : 0.58), lineWidth: 1)
                                }
                                .frame(width: geometry.starArtworkDiameter, height: geometry.starArtworkDiameter)
                                .shadow(color: AtlasTheme.secondary.opacity(active ? 0.46 : 0.24), radius: 5)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(width: geometry.targetDiameter, height: geometry.targetDiameter).contentShape(Circle())
                    .overlay {
                        if let hintStep {
                            ZStack(alignment: .topTrailing) {
                                Circle()
                                    .stroke(AtlasTheme.gold, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                                    .frame(width: 62, height: 62)
                                    .shadow(color: AtlasTheme.gold.opacity(0.7), radius: 8)
                                Text("\(hintStep + 1)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(AtlasTheme.night)
                                    .frame(width: 18, height: 18)
                                    .background(AtlasTheme.gold, in: Circle())
                                    .offset(x: 4, y: -4)
                            }
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .position(points[index])
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(String(letters[index]))
                    .accessibilityValue(hintStep != nil ? "Подсказка" : "")
                    .accessibilityIdentifier("atlas-letter-\(index)")
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Rectangle())
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("atlas-letter-field")
            .highPriorityGesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !disabled else { return }
                    if !dragging {
                        onStart()
                        dragging = true
                        selection.clear()
                        tracePoints = []
                        traceAnchors = []
                        wasOutside = false
                    }
                    trailing = value.location
                    let nearest = geometry.nearest(to: value.location)
                    let visited = selection.visit(nearest)
                    appendTracePoint(value.location, size: proxy.size,
                                     force: visited != nil || (nearest == nil && !wasOutside))
                    wasOutside = nearest == nil
                    if let visited { onLetter(letters[visited]) }
                }
                .onEnded { value in
                    if dragging && !disabled {
                        if let visited = selection.visit(geometry.nearest(to: value.location)) {
                            onLetter(letters[visited])
                        }
                        appendTracePoint(value.location, size: proxy.size, force: true)
                        let capture = AtlasGestureCapture(
                            visitedIndices: selection.indices,
                            letterPositions: points.map { AtlasTracePoint(normalized: $0, in: proxy.size) },
                            pathPoints: tracePoints
                        )
                        onEnd(capture)
                    }
                    clear()
                })
            .onChange(of: proxy.size) { _ in clear(); onGeometryChange() }
            .onChange(of: letters) { _ in clear() }
            .onChange(of: disabled) { _ in clear() }
            .allowsHitTesting(!disabled)
            .accessibilityHidden(disabled)
            .accessibilityElement(children: .contain)
        }
    }
    private func appendTracePoint(_ point: CGPoint, size: CGSize, force: Bool) {
        let normalized = AtlasTracePoint(normalized: point, in: size)
        let corner = makesCorner(at: normalized)
        let shouldAppend: Bool
        if force || tracePoints.isEmpty {
            shouldAppend = true
        } else if let last = tracePoints.last {
            let dx = normalized.x - last.x
            let dy = normalized.y - last.y
            let distance = hypot(dx, dy)
            shouldAppend = distance >= 0.018 || corner
        } else {
            shouldAppend = true
        }

        if shouldAppend {
            tracePoints.append(normalized)
            traceAnchors.append(force || tracePoints.count == 1 || corner)
            if tracePoints.count > 128 {
                let lastIndex = tracePoints.count - 1
                let retained = tracePoints.indices.filter { index in
                    index == 0 || index == lastIndex || traceAnchors[index]
                }
                var keep = Set(retained)
                if keep.count < 128 {
                    for index in stride(from: 2, to: lastIndex, by: 2) where keep.count < 128 { keep.insert(index) }
                }
                var indices = keep.sorted()
                if indices.count > 128 {
                    let lastRetained = indices.count - 1
                    indices = indices.enumerated().compactMap { item in
                        item.offset == 0 || item.offset == lastRetained || item.offset.isMultiple(of: 2) ? item.element : nil
                    }
                }
                tracePoints = indices.map { tracePoints[$0] }
                traceAnchors = indices.map { traceAnchors[$0] }
            }
        }
    }

    private func makesCorner(at point: AtlasTracePoint) -> Bool {
        guard tracePoints.count >= 3 else { return false }
        let a = tracePoints[tracePoints.count - 2]
        let b = tracePoints[tracePoints.count - 1]
        let ax = b.x - a.x, ay = b.y - a.y
        let bx = point.x - b.x, by = point.y - b.y
        let denominator = hypot(ax, ay) * hypot(bx, by)
        guard denominator > 0 else { return false }
        return (ax * bx + ay * by) / denominator < 0.86
    }

    private func clear() {
        selection.clear(); trailing = nil; dragging = false
        tracePoints = []; traceAnchors = []; wasOutside = false
    }
}

private struct AtlasNineLetterStar: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerRadius = min(rect.width, rect.height) / 2
        let innerRadius = outerRadius * 0.64
        let points = (0..<16).map { index -> CGPoint in
            let angle = -Double.pi / 2 + Double(index) * Double.pi / 8
            let radius = index.isMultiple(of: 2) ? outerRadius : innerRadius
            return CGPoint(x: center.x + CGFloat(cos(angle)) * radius,
                           y: center.y + CGFloat(sin(angle)) * radius)
        }
        return Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            points.dropFirst().forEach { path.addLine(to: $0) }
            path.closeSubpath()
        }
    }
}

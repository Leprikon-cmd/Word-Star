import Foundation

struct AtlasBoardGeometry {
    let size: CGSize
    let count: Int
    var hitRadius: CGFloat { count == 7 || count == 9 ? 29.5 : 26 }
    var targetDiameter: CGFloat { hitRadius * 2 }
    var gestureOutset: CGFloat { count == 9 ? 6 : 0 }

    private var ringRadius: CGFloat {
        let halfSide = min(size.width, size.height) / 2
        if count == 7 || count == 9 {
            // Nine-letter nodes sit farther apart while their 59 pt targets stay unchanged.
            let ringExpansion: CGFloat = count == 9 ? 6 : 0
            return max(0, halfSide - hitRadius - 2 + ringExpansion)
        }
        return max(0, halfSide - 42)
    }

    static func clockwiseIndices(count: Int) -> [Int] {
        count == 5 ? [0, 3, 1, 4, 2] : Array(0..<count)
    }

    static func readsAnswerAroundBoard(_ answer: String, letters: [Character],
                                       checksReverse: Bool = true) -> Bool {
        guard !answer.isEmpty, !letters.isEmpty else { return false }
        let clockwise = clockwiseIndices(count: letters.count).map { letters[$0] }
        return readsAroundCircle(answer, from: clockwise)
            || (checksReverse && readsAroundCircle(answer, from: Array(clockwise.reversed())))
    }

    static func readsAroundCircle(_ answer: String, from circle: [Character]) -> Bool {
        guard !answer.isEmpty, !circle.isEmpty else { return false }
        return circle.indices.contains { start in
            answer.enumerated().allSatisfy { offset, letter in
                circle[(start + offset) % circle.count] == letter
            }
        }
    }

    static func safeRandomLayout<R: RandomNumberGenerator>(letters: [Character], answer: String,
                                                            using random: inout R) -> [Character]? {
        guard letters.count == 7 || letters.count == 9,
              answer.count == letters.count else { return nil }
        for _ in 0..<32 {
            let candidate = letters.shuffled(using: &random)
            if !readsAnswerAroundBoard(answer, letters: candidate) { return candidate }
        }

        func firstSafe(_ prefix: [Character], remaining: [Character]) -> [Character]? {
            guard !remaining.isEmpty else {
                return readsAnswerAroundBoard(answer, letters: prefix) ? nil : prefix
            }
            var used = Set<Character>()
            for index in remaining.indices where used.insert(remaining[index]).inserted {
                var tail = remaining
                let letter = tail.remove(at: index)
                if let result = firstSafe(prefix + [letter], remaining: tail) { return result }
            }
            return nil
        }
        return firstSafe([], remaining: letters.shuffled(using: &random))
    }

    var points: [CGPoint] {
        guard count > 0 else { return [] }
        let radius = ringRadius
        var points = Array(repeating: CGPoint.zero, count: count)
        for (slot, index) in Self.clockwiseIndices(count: count).enumerated() {
            let angle = -Double.pi / 2 + Double(slot) * 2 * Double.pi / Double(count)
            points[index] = CGPoint(x: size.width / 2 + cos(angle) * radius,
                                    y: size.height / 2 + sin(angle) * radius)
        }
        return points
    }
    func nearest(to point: CGPoint) -> Int? {
        points.indices.min(by: { distance(points[$0], point) < distance(points[$1], point) })
            .flatMap { distance(points[$0], point) <= hitRadius ? $0 : nil }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
}

struct AtlasGestureSelection {
    private(set) var indices: [Int] = []
    private var last: Int?
    private var exited = false
    mutating func visit(_ index: Int?) -> Int? {
        guard let index else { exited = true; return nil }
        guard last != index || exited else { return nil }
        indices.append(index)
        last = index
        exited = false
        return index
    }
    mutating func clear() { self = Self() }
}

struct AtlasTracePoint: Codable, Equatable {
    let x: Double
    let y: Double

    init(normalized point: CGPoint, in size: CGSize) {
        x = size.width == 0 ? 0 : Double(point.x / size.width)
        y = size.height == 0 ? 0 : Double(point.y / size.height)
    }

    var point: CGPoint { CGPoint(x: x, y: y) }
}

struct AtlasGestureTrace: Codable, Equatable, Identifiable {
    let word: String
    let visitedIndices: [Int]
    let letterPositions: [AtlasTracePoint]
    let pathPoints: [AtlasTracePoint]
    var id: String { word }

    var constellationSegments: [AtlasTraceSegment] {
        var segments: [AtlasTraceSegment] = []
        var previousIndex: Int?
        for index in visitedIndices {
            guard hasUsablePosition(at: index) else {
                previousIndex = nil
                continue
            }
            if let previousIndex, previousIndex != index,
               hasUsablePosition(at: previousIndex) {
                segments.append(AtlasTraceSegment(start: letterPositions[previousIndex],
                                                  end: letterPositions[index]))
            }
            previousIndex = index
        }
        return segments
    }

    var uniqueVisitedIndices: [Int] {
        var seen = Set<Int>()
        return visitedIndices.filter { hasUsablePosition(at: $0) && seen.insert($0).inserted }
    }

    private func hasUsablePosition(at index: Int) -> Bool {
        guard letterPositions.indices.contains(index) else { return false }
        let point = letterPositions[index]
        return point.x.isFinite && point.y.isFinite
            && (0...1).contains(point.x) && (0...1).contains(point.y)
    }
}

struct AtlasTraceSegment: Equatable {
    let start: AtlasTracePoint
    let end: AtlasTracePoint
}

struct AtlasGestureCapture {
    let visitedIndices: [Int]
    let letterPositions: [AtlasTracePoint]
    let pathPoints: [AtlasTracePoint]
}

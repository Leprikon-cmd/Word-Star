import SwiftUI

enum AtlasHomeIcon: View {
    case constellation
    case book
    case archive
    case settings

    var body: some View {
        Canvas { context, size in
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: size.width * x, y: size.height * y)
            }

            var lines = Path()
            let stars: [CGPoint]
            switch self {
            case .constellation:
                stars = [point(0.14, 0.62), point(0.62, 0.13), point(0.85, 0.72), point(0.34, 0.87)]
                lines.addLines(stars)
                lines.closeSubpath()
            case .book:
                let spine = point(0.50, 0.85)
                stars = [point(0.13, 0.20), point(0.12, 0.70), spine, point(0.88, 0.70), point(0.87, 0.20)]
                lines.move(to: spine)
                lines.addQuadCurve(to: stars[1], control: point(0.33, 0.65))
                lines.addLine(to: stars[0])
                lines.addQuadCurve(to: point(0.50, 0.38), control: point(0.36, 0.20))
                lines.addQuadCurve(to: stars[4], control: point(0.64, 0.20))
                lines.addLine(to: stars[3])
                lines.addQuadCurve(to: spine, control: point(0.65, 0.65))
                lines.addLine(to: point(0.50, 0.38))
            case .archive:
                stars = [point(0.14, 0.48), point(0.41, 0.80), point(0.86, 0.16)]
                lines.addLines(stars)
            case .settings:
                stars = [point(0.74, 0.20), point(0.34, 0.50), point(0.80, 0.80)]
                for y: CGFloat in [0.20, 0.50, 0.80] {
                    lines.move(to: point(0.08, y))
                    lines.addLine(to: point(0.92, y))
                }
            }

            context.stroke(lines, with: .color(AtlasTheme.ivory.opacity(0.80)), lineWidth: 0.8)
            for star in stars {
                let glow = CGRect(x: star.x - 7, y: star.y - 7, width: 14, height: 14)
                context.fill(Path(ellipseIn: glow), with: .radialGradient(
                    Gradient(colors: [AtlasTheme.gold.opacity(0.45), .clear]),
                    center: star, startRadius: 0, endRadius: 7))
                var flare = Path()
                flare.addLines([CGPoint(x: star.x, y: star.y - 5), CGPoint(x: star.x + 1, y: star.y - 1),
                                CGPoint(x: star.x + 5, y: star.y), CGPoint(x: star.x + 1, y: star.y + 1),
                                CGPoint(x: star.x, y: star.y + 5), CGPoint(x: star.x - 1, y: star.y + 1),
                                CGPoint(x: star.x - 5, y: star.y), CGPoint(x: star.x - 1, y: star.y - 1)])
                flare.closeSubpath()
                context.fill(flare, with: .color(AtlasTheme.ivory))
            }
        }
    }
}

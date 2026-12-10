import SwiftUI

struct AtlasMapObject: View {
    let chapter: Int

    var body: some View {
        Canvas { context, size in
            var drawing = context
            drawing.translateBy(x: size.width / 2, y: size.height / 2)
            let scale = min(size.width, size.height) / 2
            drawing.scaleBy(x: scale, y: scale)
            switch chapter {
            case 1: drawStars(in: drawing)
            case 2: drawIrregularGalaxy(in: drawing)
            case 3: drawSpiral(in: drawing)
            default: drawGiant(in: drawing)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawStars(in context: GraphicsContext) {
        let stars: [(CGFloat, CGFloat, CGFloat)] = [
            (-0.67, -0.15, 0.095), (-0.17, -0.61, 0.14), (0.50, -0.21, 0.14),
            (-0.44, 0.43, 0.18), (0.05, 0.16, 0.10), (0.46, 0.56, 0.105)
        ]
        for (x, y, radius) in stars {
            let center = CGPoint(x: x, y: y)
            glow(in: context, at: center, radius: radius * 2.8, color: AtlasTheme.gold, opacity: 0.66)
            var rays = Path()
            rays.move(to: CGPoint(x: x - radius, y: y))
            rays.addLine(to: CGPoint(x: x + radius, y: y))
            rays.move(to: CGPoint(x: x, y: y - radius * 1.15))
            rays.addLine(to: CGPoint(x: x, y: y + radius * 1.15))
            context.stroke(rays, with: .color(AtlasTheme.ivory), lineWidth: 0.016)
            dot(in: context, x: x, y: y, radius: 0.024, color: .white, opacity: 0.98)
        }
    }

    private func drawIrregularGalaxy(in context: GraphicsContext) {
        // Uneven knots overlap off-axis. The faint outlying material has no
        // common disc, symmetry or arms.
        let knots: [(CGFloat, CGFloat, CGFloat, CGFloat, Int)] = [
            (-0.52, 0.28, 0.43, 0.24, 58), (-0.20, 0.02, 0.42, 0.44, 100),
            (0.16, -0.18, 0.27, 0.37, 83), (0.51, -0.48, 0.27, 0.19, 53),
            (0.63, -0.04, 0.22, 0.29, 34), (-0.28, 0.54, 0.25, 0.13, 30)
        ]
        for (index, knot) in knots.enumerated() {
            let (x, y, width, height, count) = knot
            glow(in: context, at: CGPoint(x: x, y: y), radius: width, color: AtlasTheme.gold, opacity: 0.19)
            for star in 0..<count {
                let key = star + 257 * index
                let t = random(key, 1) * 2 * .pi
                let r = sqrt(random(key, 2))
                dot(in: context, x: x + cos(t) * width * r, y: y + sin(t) * height * r,
                    radius: 0.005 + 0.020 * pow(random(key, 3), 4),
                    color: index == 1 || index == 2 ? AtlasTheme.ivory : AtlasTheme.gold,
                    opacity: 0.14 + 0.55 * random(key, 4))
            }
        }
        glow(in: context, at: CGPoint(x: 0.09, y: -0.16), radius: 0.24, color: AtlasTheme.ivory, opacity: 0.62)
    }

    private func drawSpiral(in context: GraphicsContext) {
        let blue = Color(red: 0.68, green: 0.82, blue: 1)
        for star in 0..<640 {
            let radius = 0.07 + 0.88 * random(star, 1)
            let angle = CGFloat(star % 3) * 2 * .pi / 3 + radius * 5.7
                + (random(star, 2) - 0.5) * 0.91
            dot(in: context, x: cos(angle) * radius, y: sin(angle) * radius * 0.89,
                radius: 0.004 + 0.015 * pow(random(star, 3), 4),
                color: blue, opacity: (0.75 - radius * 0.54) * (0.34 + 0.66 * random(star, 4)))
        }
        glow(in: context, at: .zero, radius: 0.39, color: blue, opacity: 0.31)
        glow(in: context, at: .zero, radius: 0.19, color: AtlasTheme.gold, opacity: 0.91)
        glow(in: context, at: .zero, radius: 0.075, color: .white, opacity: 0.98)
    }

    private func drawGiant(in context: GraphicsContext) {
        var disc = context
        disc.rotate(by: .degrees(-23))
        disc.scaleBy(x: 1.05, y: 0.40)
        glow(in: disc, at: .zero, radius: 0.98, color: AtlasTheme.gold, opacity: 0.50)
        for star in 0..<580 {
            let angle = random(star, 1) * 2 * .pi
            let radius = pow(random(star, 2), 0.68)
            dot(in: disc, x: cos(angle) * radius, y: sin(angle) * radius,
                radius: 0.006 + 0.014 * pow(random(star, 3), 5),
                color: star.isMultiple(of: 3) ? AtlasTheme.ivory : AtlasTheme.gold,
                opacity: (0.79 - 0.58 * radius) * (0.26 + 0.74 * random(star, 4)))
        }
        glow(in: disc, at: .zero, radius: 0.47, color: AtlasTheme.gold, opacity: 0.68)
        glow(in: disc, at: .zero, radius: 0.26, color: AtlasTheme.ivory, opacity: 0.98)
    }

    private func glow(in context: GraphicsContext, at center: CGPoint, radius: CGFloat, color: Color, opacity: Double) {
        let bounds = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: bounds), with: .radialGradient(
            Gradient(colors: [color.opacity(opacity), color.opacity(opacity * 0.32), .clear]),
            center: center, startRadius: 0, endRadius: radius))
    }

    private func dot(in context: GraphicsContext, x: CGFloat, y: CGFloat, radius: CGFloat, color: Color, opacity: Double) {
        context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)),
                     with: .color(color.opacity(opacity)))
    }

    private func random(_ index: Int, _ stream: Int) -> CGFloat {
        var value = UInt32(index + 1) &* 0x9E3779B9 &+ UInt32(stream) &* 0x85EBCA6B
        value = (value ^ (value >> 16)) &* 0x7FEB352D
        value = (value ^ (value >> 15)) &* 0x846CA68B
        return CGFloat(value ^ (value >> 16)) / CGFloat(UInt32.max)
    }
}

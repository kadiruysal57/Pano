import SwiftUI

/// Kehribar temasının gün batımı. Çizim ekran boyutuna göre ölçeklenir.
struct AmberLandscape: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let sky = Path(CGRect(origin: .zero, size: size))
            let sun = CGPoint(x: w * 0.225, y: h * 0.255)
            let radius = min(h * 0.065, w * 0.05)
            let gold = Color(red: 1, green: 0.66, blue: 0.31)

            context.fill(sky, with: .linearGradient(Gradient(colors: [
                Color(red: 0.105, green: 0.065, blue: 0.095),
                Color(red: 0.40, green: 0.17, blue: 0.11),
                Color(red: 0.85, green: 0.38, blue: 0.13)
            ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.49)))
            context.fill(sky, with: .radialGradient(Gradient(colors: [
                gold.opacity(0.8), gold.opacity(0.29), .clear
            ]), center: sun, startRadius: radius * 0.5, endRadius: radius * 5.5))

            let disk = CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: disk), with: .linearGradient(Gradient(colors: [
                Color(red: 1, green: 0.92, blue: 0.69), gold
            ]), startPoint: CGPoint(x: sun.x, y: disk.minY), endPoint: CGPoint(x: sun.x, y: disk.maxY)))
            context.stroke(Path(ellipseIn: disk.insetBy(dx: -6, dy: -6)),
                           with: .color(gold.opacity(0.46)), lineWidth: 0.7)

            // Her sıra için sabit bir silüet kullan, pencere yenilenirken dağlar değişmesin.
            func ridge(_ heights: [CGFloat], _ color: Color, _ detail: CGFloat) {
                var path = Path()
                let segments = Int(w / 2) + 1
                for i in 0...segments {
                    let x = CGFloat(i) / CGFloat(segments)
                    let p = x * CGFloat(heights.count - 1)
                    let j = min(Int(p), heights.count - 2)
                    let y = heights[j] + (heights[j + 1] - heights[j]) * (p - CGFloat(j))
                    let t = 200 * x + heights[0] * 80
                    let edge = sin(t) + 0.45 * sin(t * 2.8) + 0.22 * cos(t * 9.3)
                    let point = CGPoint(x: w * x, y: h * (y + edge * detail))
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                context.stroke(path, with: .color(gold.opacity(0.42)), lineWidth: 1)
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.closeSubpath()
                context.fill(path, with: .linearGradient(Gradient(colors: [color, .black]),
                    startPoint: CGPoint(x: 0, y: path.boundingRect.minY), endPoint: CGPoint(x: 0, y: h * 1.2)))
            }

            ridge([0.23, 0.29, 0.26, 0.33, 0.30, 0.37, 0.28, 0.21, 0.26, 0.23, 0.29, 0.25, 0.18, 0.24, 0.20, 0.25],
                  Color(red: 0.56, green: 0.26, blue: 0.13), 0.007)
            ridge([0.32, 0.27, 0.36, 0.42, 0.35, 0.44, 0.36, 0.31, 0.35, 0.30, 0.36, 0.29, 0.23],
                  Color(red: 0.39, green: 0.18, blue: 0.12), 0.005)
            ridge([0.37, 0.43, 0.52, 0.46, 0.53, 0.54, 0.46, 0.49, 0.42, 0.35],
                  Color(red: 0.285, green: 0.14, blue: 0.105), 0.004)
            ridge([0.46, 0.57, 0.63, 0.68, 0.64, 0.58, 0.53, 0.55, 0.48],
                  Color(red: 0.21, green: 0.104, blue: 0.094), 0.0035)
            ridge([0.59, 0.69, 0.71, 0.79, 0.74, 0.69, 0.64, 0.59],
                  Color(red: 0.139, green: 0.075, blue: 0.077), 0.002)
            ridge([0.72, 0.79, 0.81, 0.86, 0.80, 0.74, 0.68],
                  Color(red: 0.075, green: 0.051, blue: 0.06), 0.0015)
        }
    }
}

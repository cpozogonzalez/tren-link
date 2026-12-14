import SwiftUI
import UIKit
import TrenLinkCore

private let cercaniasStationPoints: [String: CGPoint] = [
    "Chamartín": CGPoint(x: 1780, y: 758),
    "Nuevos Ministerios": CGPoint(x: 1593, y: 1400),
    "Recoletos": CGPoint(x: 1621, y: 2009),
    "Sol": CGPoint(x: 1383, y: 2179),
    "Atocha": CGPoint(x: 1651, y: 2447)
]

struct CercaniasMapView: View {
    let route: CercaniasRoute
    let tick: Int
    let playing: Bool
    let signal: Bool
    let ride: Bool
    let height: CGFloat

    private var targetProgress: Double {
        (ride && signal) ? Double(tick) / 20.0 : 0.0
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            CercaniasAnimatedMapCanvas(
                route: route,
                progress: targetProgress,
                follow: ride && signal
            )
            .animation(.linear(duration: playing ? 0.96 : 0.45), value: targetProgress)
            .animation(.linear(duration: 0.3), value: signal)

            if ride && signal {
                ZStack {
                    Circle()
                        .fill(CercaniasStyle.ink)
                        .frame(width: 34, height: 34)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                    Image(systemName: "tram.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }

            Text("© OpenStreetMap · OpenFreeMap")
                .font(CercaniasStyle.font(10))
                .foregroundStyle(CercaniasStyle.gray)
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.9))
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
    }
}

private struct CercaniasAnimatedMapCanvas: View, Animatable {
    let route: CercaniasRoute
    var progress: Double
    let follow: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let mapUIImage = BundleAssetCache.webpImage(named: "madrid")

        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CercaniasStyle.mapBackground))

            let stops = route.stops
            let maxIndex = max(0, stops.count - 2)
            let clampedProgress = max(0.0, progress)
            let index = min(Int(clampedProgress), maxIndex)
            let localFrac = max(0.0, min(1.0, clampedProgress - Double(index)))

            let a = cercaniasStationPoints[stops[index]] ?? CGPoint(x: 1600, y: 1600)
            let b = index + 1 < stops.count
                ? (cercaniasStationPoints[stops[index + 1]] ?? a)
                : a
            let train = CGPoint(x: a.x + (b.x - a.x) * localFrac, y: a.y + (b.y - a.y) * localFrac)
            let focus = follow ? train : CGPoint(x: 1600, y: 1600)

            let scale = max(
                follow ? size.width / 3100.0 : 0.0,
                size.height / (follow ? 1020.0 : 2230.0)
            )
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let origin = CGPoint(x: center.x - focus.x * scale, y: center.y - focus.y * scale)
            let side = 3200.0 * scale

            if let mapUIImage {
                let resolved = context.resolve(Image(uiImage: mapUIImage))
                if !follow && size.width > side {
                    context.draw(resolved, in: CGRect(x: origin.x - side, y: origin.y, width: side, height: side))
                    context.draw(resolved, in: CGRect(x: origin.x + side, y: origin.y, width: side, height: side))
                }
                context.draw(resolved, in: CGRect(x: origin.x, y: origin.y, width: side, height: side))
            }

            func xy(_ name: String) -> CGPoint {
                let pt = cercaniasStationPoints[name] ?? CGPoint(x: 1600, y: 1600)
                return CGPoint(x: origin.x + pt.x * scale, y: origin.y + pt.y * scale)
            }

            var path = Path()
            for (idx, name) in stops.enumerated() {
                let p = xy(name)
                if idx == 0 {
                    path.move(to: p)
                } else {
                    path.addLine(to: p)
                }
            }
            context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
            context.stroke(path, with: .color(Color(hex: route.color)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

            for name in stops {
                let p = xy(name)
                let outer = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                let inner = Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
                context.fill(outer, with: .color(CercaniasStyle.ink))
                context.fill(inner, with: .color(.white))

                let dir: CGFloat = (name == "Nuevos Ministerios" || name == "Sol") ? -1 : 1
                let labelAttr = NSAttributedString(
                    string: name,
                    attributes: [
                        .font: CercaniasStyle.uiFont(12, bold: true),
                        .foregroundColor: UIColor(CercaniasStyle.ink)
                    ]
                )
                let labelSize = labelAttr.size()
                let labelX = p.x + dir * (labelSize.width / 2 + 18)

                // Subtle white halo behind station label for legibility over street lines
                let strokeAttr = NSAttributedString(
                    string: name,
                    attributes: [
                        .font: CercaniasStyle.uiFont(12, bold: true),
                        .strokeColor: UIColor.white,
                        .strokeWidth: -5.0,
                        .foregroundColor: UIColor.white
                    ]
                )
                context.draw(Text(AttributedString(strokeAttr)), at: CGPoint(x: labelX, y: p.y), anchor: .center)
                context.draw(Text(AttributedString(labelAttr)), at: CGPoint(x: labelX, y: p.y), anchor: .center)
            }
        }
    }
}

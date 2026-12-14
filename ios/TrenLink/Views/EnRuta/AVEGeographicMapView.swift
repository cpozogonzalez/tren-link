import SwiftUI
import TrenLinkCore

private struct AVEPlacePoint {
    let name: String
    let lon: Double
    let lat: Double
    let labelRight: Bool
}

private let avePlaces: [AVEPlacePoint] = [
    AVEPlacePoint(name: "Madrid", lon: -3.690886, lat: 40.406442, labelRight: true),
    AVEPlacePoint(name: "Córdoba", lon: -4.789453, lat: 37.888291, labelRight: true),
    AVEPlacePoint(name: "Puente Genil", lon: -4.821638, lat: 37.357900, labelRight: false),
    AVEPlacePoint(name: "Antequera", lon: -4.561290, lat: 37.033440, labelRight: true),
    AVEPlacePoint(name: "Granada", lon: -3.609154, lat: 37.184038, labelRight: true)
]

private struct AVEVectorMapData {
    let admin: [[CGPoint]]
    let regions: [[CGPoint]]
    let roads: [[CGPoint]]
    let waters: [[CGPoint]]
    let rail: [[CGPoint]]
    let legLengths: [[Double]]

    @MainActor
    static let shared: AVEVectorMapData? = {
        guard let data = BundleAssetCache.jsonData(named: "madrid-granada"),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        func parseLines(_ key: String) -> [[CGPoint]] {
            guard let arr = obj[key] as? [[[NSNumber]]] else { return [] }
            return arr.map { poly in
                poly.compactMap { pair in
                    guard pair.count >= 2 else { return nil }
                    return CGPoint(x: pair[0].doubleValue, y: pair[1].doubleValue)
                }
            }
        }
        let rail = parseLines("rail")
        let legLengths: [[Double]] = rail.map { leg in
            var cumulative: [Double] = [0]
            var acc = 0.0
            for idx in 1..<leg.count {
                let dx = (leg[idx].x - leg[idx - 1].x) * 0.78
                let dy = leg[idx].y - leg[idx - 1].y
                acc += hypot(dx, dy)
                cumulative.append(acc)
            }
            return cumulative
        }
        return AVEVectorMapData(
            admin: parseLines("admin"),
            regions: parseLines("regions"),
            roads: parseLines("roads"),
            waters: parseLines("waters"),
            rail: rail,
            legLengths: legLengths
        )
    }()

    func markerCoordinate(progress: AVEProgress) -> CGPoint {
        let legIndex = min(max(0, progress.currentLeg), max(0, rail.count - 1))
        guard legIndex < rail.count, !rail[legIndex].isEmpty else {
            return CGPoint(x: -3.690886, y: 40.406442)
        }
        let leg = rail[legIndex]
        let cumulative = legLengths[legIndex]
        guard let total = cumulative.last, total > 0 else {
            return leg[0]
        }
        let travelled = total * progress.legFraction
        if let nextIdx = cumulative.firstIndex(where: { $0 > travelled }), nextIdx > 0 {
            let start = cumulative[nextIdx - 1]
            let span = max(1e-9, cumulative[nextIdx] - start)
            let frac = (travelled - start) / span
            let a = leg[nextIdx - 1]
            let b = leg[nextIdx]
            return CGPoint(x: a.x + (b.x - a.x) * frac, y: a.y + (b.y - a.y) * frac)
        }
        return leg.last ?? leg[0]
    }
}

struct AVEGeographicMapView: View {
    let progress: AVEProgress
    let strings: AppStrings
    @State private var zoomed: Bool = false

    private func projectPoint(_ p: CGPoint, center: CGPoint, factor: Double, size: CGSize) -> CGPoint {
        CGPoint(
            x: size.width / 2 + (p.x - center.x) * (factor * 0.78),
            y: size.height / 2 - (p.y - center.y) * factor
        )
    }

    var body: some View {
        let mapData = AVEVectorMapData.shared
        let markerCoord = mapData?.markerCoordinate(progress: progress) ?? CGPoint(x: -3.690886, y: 40.406442)

        ZStack(alignment: .topLeading) {
            GeometryReader { geo in
                let center = zoomed ? markerCoord : CGPoint(x: -4.3, y: 38.72)
                let factor = min(geo.size.width / 2.85, geo.size.height / 4.15) * (zoomed ? 2.4 : 1.0)
                let markerPt = projectPoint(markerCoord, center: center, factor: factor, size: geo.size)

                ZStack {
                    Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(EnRutaStyle.mapPaper))

                        func drawLayer(_ lines: [[CGPoint]], color: Color, width: CGFloat) {
                            var path = Path()
                            for line in lines where !line.isEmpty {
                                path.move(to: projectPoint(line[0], center: center, factor: factor, size: size))
                                for pt in line.dropFirst() {
                                    path.addLine(to: projectPoint(pt, center: center, factor: factor, size: size))
                                }
                            }
                            context.stroke(path, with: .color(color), lineWidth: width)
                        }

                        if let mapData {
                            drawLayer(mapData.admin, color: Color(hex: "#9EAAB6"), width: 1.0)
                            drawLayer(mapData.regions, color: Color(hex: "#D8CCBB"), width: 0.65)
                            drawLayer(mapData.roads, color: Color(hex: "#E0D4C0"), width: 0.8)
                            drawLayer(mapData.waters, color: Color(hex: "#A8D4E1"), width: 1.0)
                            drawLayer(mapData.rail, color: .white, width: 5.0)
                            drawLayer(mapData.rail, color: EnRutaStyle.purple, width: 2.5)
                        }

                        for place in avePlaces {
                            let pt = projectPoint(CGPoint(x: place.lon, y: place.lat), center: center, factor: factor, size: size)
                            context.fill(Path(ellipseIn: CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)), with: .color(.white))
                            context.fill(Path(ellipseIn: CGRect(x: pt.x - 2.4, y: pt.y - 2.4, width: 4.8, height: 4.8)), with: .color(EnRutaStyle.purple))

                            let strokeText = Text(place.name)
                                .font(EnRutaStyle.font(11, medium: true))
                                .foregroundStyle(.white)
                            let fillText = Text(place.name)
                                .font(EnRutaStyle.font(11, medium: true))
                                .foregroundStyle(Color(hex: "#222222"))

                            let anchor: UnitPoint = place.labelRight ? .leading : .trailing
                            let labelPt = CGPoint(x: pt.x + (place.labelRight ? 7 : -7), y: pt.y)
                            for dx in [-1.0, 1.0] {
                                for dy in [-1.0, 1.0] {
                                    context.draw(strokeText, at: CGPoint(x: labelPt.x + dx, y: labelPt.y + dy), anchor: anchor)
                                }
                            }
                            context.draw(fillText, at: labelPt, anchor: anchor)
                        }
                    }

                    ZStack {
                        Circle()
                            .fill(EnRutaStyle.purple)
                            .frame(width: 28, height: 28)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                        Image(systemName: "train.side.front.car")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .position(markerPt)
                    .animation(.linear(duration: 0.35), value: progress.minute)
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    zoomed.toggle()
                }
            } label: {
                Text(zoomed ? strings.viewFullRoute : strings.zoomToTrain)
                    .font(EnRutaStyle.font(13, medium: true))
                    .foregroundStyle(EnRutaStyle.purple)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(EnRutaStyle.lilac.opacity(0.95), in: Capsule())
                    .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
            }
            .buttonStyle(.plain)
            .padding(8)

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Text("© OpenStreetMap · Natural Earth")
                        .font(EnRutaStyle.font(10))
                        .foregroundStyle(EnRutaStyle.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.94), in: Capsule())
                        .padding(6)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 270)
        .clipped()
    }
}

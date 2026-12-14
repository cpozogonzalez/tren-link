import SwiftUI
import TrenLinkCore

struct AVETrainSectionView: View {
    let progress: AVEProgress?
    let accelerated: Bool
    let onPause: () -> Void

    @State private var selectedCoach: Int = AVEEnRutaData.ticketCoach
    @State private var enlarged: Bool = false
    @State private var showArchive: Bool = false

    private var closestToilet: AVEToilet? {
        AVEEnRutaData.nearestAvailableToilet(for: progress)
    }

    var body: some View {
        let speed = progress?.speedKmh

        AVEPanel {
            HStack(spacing: 10) {
                Text("Tu tren")
                    .font(EnRutaStyle.font(20, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)
                Spacer()
                AVEBrandPill()
                Text("S-103")
                    .font(EnRutaStyle.font(14, medium: true))
                    .foregroundStyle(EnRutaStyle.purple)
            }

            Text(
                progress.map { "Datos simulados · Actualizado a las \(AVEEnRutaData.clock(minute: $0.minute))" }
                    ?? "Esperando datos de la baliza"
            )
            .font(EnRutaStyle.font(14))
            .foregroundStyle(EnRutaStyle.ink)

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Velocidad")
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                    Text(speed.map { "\($0) km/h" } ?? "—")
                        .font(EnRutaStyle.font(20, bold: true))
                        .foregroundStyle(EnRutaStyle.purple)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Wi-Fi a bordo")
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                    Text(progress == nil ? "Sin datos" : "Disponible")
                        .font(EnRutaStyle.font(16, medium: true))
                        .foregroundStyle(EnRutaStyle.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(EnRutaStyle.lilac, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if accelerated {
                Button(action: onPause) {
                    Text("Pausar simulación")
                        .font(EnRutaStyle.font(14, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                }
            }

            Text("Plano del AVE Serie 103")
                .font(EnRutaStyle.font(16, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            AVECoachSelector(selected: $selectedCoach, progress: progress)

            Text("↑   Sentido de la marcha   ↑")
                .font(EnRutaStyle.font(13, medium: true))
                .foregroundStyle(EnRutaStyle.directionBannerText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(EnRutaStyle.directionBannerBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Divider().background(EnRutaStyle.line)

            Text(selectedCoach == 4 ? "Coche 4 · Cafetería" : "Coche \(selectedCoach)")
                .font(EnRutaStyle.font(16, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            if selectedCoach == AVEEnRutaData.ticketCoach {
                Text("Tu plaza · \(AVEEnRutaData.ticketSeat)")
                    .font(EnRutaStyle.font(15, bold: true))
                    .foregroundStyle(EnRutaStyle.seatTeal)
            }

            AVEToiletDirectionsCard(
                progress: progress,
                closest: closestToilet,
                selected: selectedCoach,
                onSelect: { selectedCoach = $0 }
            )

            HStack {
                Button("Ampliar plano") {
                    enlarged = true
                }
                .font(EnRutaStyle.font(14, medium: true))
                .foregroundStyle(EnRutaStyle.purple)
                Spacer()
                Button("Ver anterior") {
                    showArchive = true
                }
                .font(EnRutaStyle.font(14, medium: true))
                .foregroundStyle(EnRutaStyle.purple)
            }

            AVEToiletLegend()

            ZStack {
                AVEVerticalCoachPlanView(
                    coach: selectedCoach,
                    progress: progress,
                    closest: closestToilet
                )
                .frame(maxWidth: 280)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(EnRutaStyle.paper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if selectedCoach == 4 {
                AVECafeOccupancyRow(level: progress?.cafeOccupancy, title: "Ocupación de la cafetería")
            }

            let coachToilets = AVEEnRutaData.toiletsByCoach[selectedCoach] ?? []
            if coachToilets.isEmpty {
                Text("Este coche no tiene baño.")
                    .font(EnRutaStyle.font(14))
                    .foregroundStyle(EnRutaStyle.muted)
            } else {
                ForEach(coachToilets) { toilet in
                    let status = toilet.status(for: progress)
                    let title = toilet.accessible
                        ? "Baño PMR"
                        : (coachToilets.count > 1 ? "Baño estándar \(toilet.index + 1)" : "Baño estándar")
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(EnRutaStyle.font(15, medium: true))
                                .foregroundStyle(EnRutaStyle.ink)
                            Text(toilet.end)
                                .font(EnRutaStyle.font(13))
                                .foregroundStyle(EnRutaStyle.muted)
                        }
                        Spacer()
                        Text(status.label)
                            .font(EnRutaStyle.font(13, medium: true))
                            .foregroundStyle(status.tintColor)
                    }
                    .padding(.vertical, 4)
                }
            }

            if selectedCoach != 4 {
                Button("Ir a cafetería · Coche 4") {
                    selectedCoach = 4
                }
                .font(EnRutaStyle.font(14, medium: true))
                .foregroundStyle(EnRutaStyle.purple)
            }
            if selectedCoach != AVEEnRutaData.ticketCoach {
                Button("Ir a baño PMR · Coche 5") {
                    selectedCoach = AVEEnRutaData.ticketCoach
                }
                .font(EnRutaStyle.font(14, medium: true))
                .foregroundStyle(EnRutaStyle.purple)
            }
        }
        .sheet(isPresented: $enlarged) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 12) {
                        AVEToiletLegend()
                        AVEVerticalCoachPlanView(
                            coach: selectedCoach,
                            progress: progress,
                            closest: closestToilet
                        )
                    }
                    .padding(16)
                }
                .navigationTitle("Plano · Coche \(selectedCoach)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Cerrar") { enlarged = false }
                    }
                }
            }
        }
        .sheet(isPresented: $showArchive) {
            let assetName = selectedCoach == AVEEnRutaData.ticketCoach
                ? "s103_coche_5_plaza"
                : "s103_coche_\(selectedCoach)"
            NavigationStack {
                ScrollView(.horizontal, showsIndicators: true) {
                    if let uiImage = BundleAssetCache.webpImage(named: assetName) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 850)
                            .padding(16)
                    }
                }
                .navigationTitle("Plano anterior · Coche \(selectedCoach)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Cerrar") { showArchive = false }
                    }
                }
            }
        }
    }
}

private struct AVECoachSelector: View {
    @Binding var selected: Int
    let progress: AVEProgress?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach((1...8).reversed(), id: \.self) { coach in
                        let isSelected = selected == coach
                        let bathrooms = AVEEnRutaData.toiletsByCoach[coach] ?? []
                        Button {
                            selected = coach
                        } label: {
                            VStack(spacing: 3) {
                                Text("Coche \(coach)")
                                    .font(EnRutaStyle.font(13, medium: true))
                                    .foregroundStyle(isSelected ? EnRutaStyle.purple : Color(hex: "#24252B"))
                                HStack(spacing: 6) {
                                    ForEach(bathrooms) { toilet in
                                        let state = toilet.status(for: progress)
                                        Text(state.symbol)
                                            .font(EnRutaStyle.font(11, bold: true))
                                            .foregroundStyle(state.tintColor)
                                    }
                                    if coach == 4 {
                                        Image(systemName: "cup.and.saucer.fill")
                                            .font(.system(size: 12))
                                            .foregroundStyle(EnRutaStyle.purple)
                                    }
                                }
                                .frame(minHeight: 16)
                            }
                            .frame(minWidth: 72)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(isSelected ? EnRutaStyle.lilac : EnRutaStyle.paper, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSelected ? EnRutaStyle.purple : EnRutaStyle.selectorBorder, lineWidth: isSelected ? 2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .id(coach)
                    }
                }
            }
            .onChange(of: selected) { _, newValue in
                withAnimation {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }
}

private struct AVEToiletLegend: View {
    private let firstRow: [AVEToiletStatus] = [.available, .occupied]
    private let secondRow: [AVEToiletStatus] = [.outOfService, .unknown]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Baños del coche · PMR = adaptado")
                .font(EnRutaStyle.font(12, medium: true))
                .foregroundStyle(EnRutaStyle.ink)
            ForEach([firstRow, secondRow], id: \.self) { pair in
                HStack(spacing: 5) {
                    ForEach(pair, id: \.self) { status in
                        Text("\(status.symbol) \(status.label)")
                            .font(EnRutaStyle.font(12, medium: true))
                            .foregroundStyle(status.tintColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }
}

private struct AVEVerticalCoachPlanView: View {
    let coach: Int
    let progress: AVEProgress?
    let closest: AVEToilet?

    var body: some View {
        if let planImage = BundleAssetCache.webpImage(named: "s103_vertical_coche_\(coach)") {
            let ratio = planImage.size.width / max(1, planImage.size.height)
            let toilets = AVEEnRutaData.toiletsByCoach[coach] ?? []
            let markers = AVEEnRutaData.toiletMarkers[coach] ?? []

            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Image(uiImage: planImage)
                        .resizable()
                        .frame(width: geo.size.width, height: geo.size.height)

                    if coach == AVEEnRutaData.ticketCoach, let closest {
                        Canvas { context, size in
                            let towardBottom = !closest.towardsHigherCoaches
                            let x = size.width / 2
                            let endRatio: CGFloat = closest.coach == coach ? 0.877 : (towardBottom ? 0.97 : 0.03)
                            let endY = size.height * endRatio
                            let tip: CGFloat = 6
                            let tail = endY + (towardBottom ? -tip : tip)
                            let start = CGPoint(x: x, y: size.height * 0.266)
                            let end = CGPoint(x: x, y: endY)

                            var arrow = Path()
                            arrow.move(to: start)
                            arrow.addLine(to: end)
                            arrow.move(to: CGPoint(x: x - tip, y: tail))
                            arrow.addLine(to: end)
                            arrow.addLine(to: CGPoint(x: x + tip, y: tail))

                            context.stroke(
                                arrow,
                                with: .color(EnRutaStyle.routeGreen),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                            )
                        }
                    }

                    ForEach(Array(zip(toilets, markers)), id: \.0.id) { toilet, point in
                        let status = toilet.status(for: progress)
                        let label = toilet.accessible ? "PMR" : "WC"
                        let w: CGFloat = toilet.accessible ? 55 : 43
                        let h: CGFloat = 24
                        let isClosest = toilet == closest

                        Text("\(label) \(status.symbol)")
                            .font(EnRutaStyle.font(11, bold: true))
                            .foregroundStyle(.white)
                            .frame(width: w, height: h)
                            .background(status.tintColor, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white, lineWidth: isClosest ? 2 : 1)
                            )
                            .position(x: geo.size.width * point.x, y: geo.size.height * point.y)
                    }
                }
            }
            .aspectRatio(ratio, contentMode: .fit)
        }
    }
}

private struct AVEToiletDirectionsCard: View {
    let progress: AVEProgress?
    let closest: AVEToilet?
    let selected: Int
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Desde tu plaza \(AVEEnRutaData.ticketSeat)")
                .font(EnRutaStyle.font(13, medium: true))
                .foregroundStyle(EnRutaStyle.routeGreen)

            if let closest {
                let higher = closest.towardsHigherCoaches
                let arrow = higher ? "↑" : "↓"
                let type = closest.accessible ? "Baño PMR" : "Baño estándar"
                let heading = "\(type) disponible · Coche \(closest.coach)"

                Text(selected == AVEEnRutaData.ticketCoach ? "\(arrow)  \(heading)" : heading)
                    .font(EnRutaStyle.font(16, bold: true))
                    .foregroundStyle(EnRutaStyle.routeGreen)

                Text(
                    closest.coach == AVEEnRutaData.ticketCoach
                        ? "Ve por el pasillo hacia la cafetería. El baño está antes de entrar al coche 4."
                        : "Ve por el pasillo hacia el coche \(higher ? 6 : 4) y continúa hasta el coche \(closest.coach). \(closest.end)."
                )
                .font(EnRutaStyle.font(14))
                .foregroundStyle(EnRutaStyle.ink)

                if selected != closest.coach {
                    Button("Ver coche \(closest.coach)") {
                        onSelect(closest.coach)
                    }
                    .font(EnRutaStyle.font(14, medium: true))
                    .foregroundStyle(EnRutaStyle.purple)
                    .padding(.top, 2)
                }
            } else {
                Text(
                    progress?.nextStop == nil
                        ? "Sin datos de disponibilidad de los baños"
                        : "No hay baños disponibles ahora"
                )
                .font(EnRutaStyle.font(14))
                .foregroundStyle(EnRutaStyle.ink)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EnRutaStyle.routeGreenBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct AVECafeOccupancyRow: View {
    let level: Int?
    let title: String

    private var label: String {
        switch level {
        case 1: return "Baja"
        case 2: return "Media"
        case 3: return "Alta"
        default: return "Sin datos"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(EnRutaStyle.font(13, medium: true))
                .foregroundStyle(EnRutaStyle.ink)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    let filled = index < (level ?? 0)
                    Image(systemName: filled ? "person.fill" : "person")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(filled ? EnRutaStyle.purple : Color(hex: "#828791"))
                }
                Text(label)
                    .font(EnRutaStyle.font(14, medium: true))
                    .foregroundStyle(EnRutaStyle.purple)
            }
        }
    }
}

extension AVEToiletStatus {
    var tintColor: Color {
        switch self {
        case .available: return EnRutaStyle.routeGreen
        case .occupied: return EnRutaStyle.occupiedAmber
        case .outOfService: return EnRutaStyle.outOfServiceRed
        case .unknown: return EnRutaStyle.muted
        }
    }
}

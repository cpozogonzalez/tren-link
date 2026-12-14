import SwiftUI
import TrenLinkCore

struct CercaniasPlannerView: View {
    @Environment(TrenLinkStore.self) private var store
    let onOpenLivePA: () -> Void
    @State private var viaFilter: String = "Todas"

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                CercaniasLogoMark()
                Text("MZA Cercanías")
                    .font(CercaniasStyle.font(17, bold: true))
                    .foregroundStyle(CercaniasStyle.ink)
                Spacer()
                CercaniasChip(label: "Megafonía en vivo", active: true, action: onOpenLivePA)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.white)

            VStack(alignment: .leading, spacing: 12) {
                Text("¿A dónde quieres ir?")
                    .font(CercaniasStyle.font(21, bold: true))
                    .foregroundStyle(CercaniasStyle.ink)

                HStack(spacing: 10) {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Text("De")
                                .font(CercaniasStyle.font(13))
                                .foregroundStyle(CercaniasStyle.gray)
                                .frame(width: 26, alignment: .leading)
                            Text(journey.reverse ? "Atocha" : "Chamartín")
                                .font(CercaniasStyle.font(16, bold: true))
                                .foregroundStyle(CercaniasStyle.ink)
                            Spacer()
                        }
                        Divider().background(CercaniasStyle.fog)
                        HStack(spacing: 8) {
                            Text("A")
                                .font(CercaniasStyle.font(13))
                                .foregroundStyle(CercaniasStyle.gray)
                                .frame(width: 26, alignment: .leading)
                            Text(journey.reverse ? "Chamartín" : "Atocha")
                                .font(CercaniasStyle.font(16, bold: true))
                                .foregroundStyle(CercaniasStyle.ink)
                            Spacer()
                        }
                    }
                    .animation(.easeInOut(duration: 0.2), value: journey.reverse)

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            journey.reverse.toggle()
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(CercaniasStyle.ink)
                            .frame(width: 44, height: 44)
                            .background(CercaniasStyle.fog, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Invertir sentido")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(CercaniasStyle.gray, lineWidth: 1)
                )

                HStack(spacing: 8) {
                    ForEach(["Todas", "Sol", "Recoletos"], id: \.self) { option in
                        CercaniasChip(
                            label: option == "Todas" ? "Todas" : "Por \(option)",
                            active: viaFilter == option
                        ) {
                            viaFilter = option
                        }
                    }
                }
            }
            .padding(16)
            .background(CercaniasStyle.fog)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        Color.clear.frame(height: 0).id("plannerTop")

                        Text("Trayectos recomendados")
                            .font(CercaniasStyle.font(19, bold: true))
                            .foregroundStyle(CercaniasStyle.ink)

                        ForEach(Array(journey.options.enumerated()), id: \.element.id) { index, route in
                            if viaFilter == "Todas" || viaFilter == route.via {
                                Button {
                                    journey.choose(route)
                                } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack(spacing: 8) {
                                            CercaniasBadge(route: route)
                                            Text("Por \(route.via)")
                                                .font(CercaniasStyle.font(14, bold: true))
                                                .foregroundStyle(CercaniasStyle.ink)
                                            Spacer()
                                            Image(systemName: "clock")
                                                .font(.system(size: 14, weight: .medium))
                                                .foregroundStyle(CercaniasStyle.ink)
                                            Text("\(route.minutes.last ?? 0) min")
                                                .font(CercaniasStyle.font(15, bold: true))
                                                .foregroundStyle(CercaniasStyle.ink)
                                        }

                                        HStack {
                                            Text("\(journey.time(minutesOffset: index * 3))  →  \(journey.time(minutesOffset: index * 3 + (route.minutes.last ?? 0)))")
                                                .font(CercaniasStyle.font(17, bold: true))
                                                .foregroundStyle(CercaniasStyle.ink)
                                            Spacer()
                                            CercaniasTrackPill(track: route.track)
                                        }

                                        HStack(spacing: 8) {
                                            Text("Destino \(route.destination)")
                                                .font(CercaniasStyle.font(14))
                                                .foregroundStyle(CercaniasStyle.gray)
                                            Spacer()
                                            Image(systemName: "dot.radiowaves.left.and.right")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(CercaniasStyle.green)
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(CercaniasStyle.ink)
                                        }

                                        if route.line.hasPrefix("C-8") {
                                            Text("Tramo C-2 · Enlace en Chamartín")
                                                .font(CercaniasStyle.font(13, bold: true))
                                                .foregroundStyle(CercaniasStyle.blue)
                                        }
                                        if route.stops.count == 3 {
                                            Text("Sin parada en Nuevos Ministerios")
                                                .font(CercaniasStyle.font(13, bold: true))
                                                .foregroundStyle(CercaniasStyle.blue)
                                        }
                                        if route.line == "C-1" {
                                            Text("Servicio especial de madrugada")
                                                .font(CercaniasStyle.font(13, bold: true))
                                                .foregroundStyle(CercaniasStyle.blue)
                                        }
                                    }
                                    .padding(15)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .strokeBorder(CercaniasStyle.borderGray, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text("Horarios simulados · Datos abiertos de Cercanías, CC BY 4.0")
                            .font(CercaniasStyle.font(12))
                            .foregroundStyle(CercaniasStyle.gray)
                            .padding(.top, 2)
                    }
                    .padding(16)
                }
                .onChange(of: journey.reverse) { _, _ in
                    proxy.scrollTo("plannerTop", anchor: .top)
                }
                .onChange(of: viaFilter) { _, _ in
                    proxy.scrollTo("plannerTop", anchor: .top)
                }
            }
        }
        .background(Color.white)
    }
}

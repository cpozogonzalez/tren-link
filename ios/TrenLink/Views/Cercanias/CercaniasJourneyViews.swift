import SwiftUI
import TrenLinkCore

enum CercaniasSheetKind: String, Identifiable {
    case trenLink = "TrenLink"
    case megafonia = "Megafonía"
    case onboard = "A bordo"
    case stops = "Paradas"

    var id: String { rawValue }
}

struct CercaniasRootView: View {
    @Environment(TrenLinkStore.self) private var store
    @State private var activeSheet: CercaniasSheetKind?
    @State private var showLivePA: Bool = false

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        VStack(spacing: 0) {
            switch journey.screen {
            case .plan:
                CercaniasPlannerView(onOpenLivePA: {
                    showLivePA = true
                })
            case .detail:
                CercaniasHeader(title: "Detalle de trayecto", onBack: {
                    journey.goBack()
                })
                CercaniasDetailView()
                CercaniasActionButton(label: "Seguir trayecto") {
                    journey.step = 0
                    journey.screen = .platform
                    journey.record()
                    journey.onSyncLiveActivity?()
                    Task {
                        await store.feedback.requestNotificationPermission()
                    }
                }
            case .platform:
                CercaniasHeader(title: "En el andén", onBack: {
                    journey.goBack()
                })
                CercaniasPlatformView(onOpenSheet: { activeSheet = $0 })
                let label = !journey.signal
                    ? "Recuperar señal"
                    : ["Simular cambio de vía", "Detectar mi tren", "Ya estoy a bordo"][min(journey.step, 2)]
                CercaniasActionButton(label: label) {
                    if !journey.signal {
                        journey.signal = true
                    } else if journey.step < 2 {
                        journey.step += 1
                    } else {
                        journey.screen = .ride
                        journey.setPlaying(!journey.arrived)
                    }
                    journey.record()
                    journey.onSyncLiveActivity?()
                }
            case .ride:
                CercaniasHeader(
                    title: journey.arrived ? "Fin del viaje" : "En camino",
                    ride: true,
                    onBack: { journey.goBack() },
                    onEnd: { journey.finishToPlanner() }
                )
                CercaniasRideView(onOpenSheet: { activeSheet = $0 })
            }
        }
        .background((journey.screen == .ride ? CercaniasStyle.red : Color.white).ignoresSafeArea(edges: .top))
        .animation(.easeInOut(duration: 0.25), value: journey.screen)
        .sheet(item: $activeSheet) { sheet in
            CercaniasModalSheet(sheet: sheet)
                .environment(store)
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $showLivePA) {
            CercaniasLivePAView()
                .environment(store)
        }
    }
}

struct CercaniasTimelineView: View {
    @Environment(TrenLinkStore.self) private var store

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        let r = journey.route
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CercaniasBadge(route: r)
                Text("Destino \(r.destination)")
                    .font(CercaniasStyle.font(15, bold: true))
                    .foregroundStyle(CercaniasStyle.ink)
                Spacer()
                CercaniasTrackPill(track: r.track + (journey.step > 0 ? 1 : 0))
            }
            Text("Tren \(r.train)\(r.line.hasPrefix("C-8") ? " · Tramo C-2" : "")")
                .font(CercaniasStyle.font(14))
                .foregroundStyle(CercaniasStyle.gray)

            VStack(spacing: 0) {
                ForEach(Array(r.stops.enumerated()), id: \.offset) { idx, stop in
                    let addMin = (journey.screen == .ride && idx >= 2)
                        ? journey.delay
                        : (journey.screen.rawValue >= CercaniasScreen.platform.rawValue ? 3 : 0)
                    let passed = journey.screen == .ride && journey.tick > idx * 20
                    let isEndpoint = idx == 0 || idx == r.stops.count - 1
                    let tint = Color(hex: r.color)

                    HStack(spacing: 8) {
                        Text(journey.time(minutesOffset: r.minutes[idx] + addMin))
                            .font(CercaniasStyle.font(14, bold: true))
                            .foregroundStyle(CercaniasStyle.ink)
                            .frame(width: 48, alignment: .leading)

                        Canvas { ctx, size in
                            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
                            let startY = idx == 0 ? mid.y : 0
                            let endY = idx == r.stops.count - 1 ? mid.y : size.height
                            var line = Path()
                            line.move(to: CGPoint(x: mid.x, y: startY))
                            line.addLine(to: CGPoint(x: mid.x, y: endY))
                            ctx.stroke(line, with: .color(tint), lineWidth: 4)
                            ctx.fill(Path(ellipseIn: CGRect(x: mid.x - 7, y: mid.y - 7, width: 14, height: 14)), with: .color(tint))
                            ctx.fill(Path(ellipseIn: CGRect(x: mid.x - 4, y: mid.y - 4, width: 8, height: 8)), with: .color(.white))
                        }
                        .frame(width: 22, height: 52)

                        Text(stop)
                            .font(CercaniasStyle.font(16, bold: isEndpoint))
                            .foregroundStyle(passed ? CercaniasStyle.gray : CercaniasStyle.ink)

                        Spacer()
                    }
                    .frame(minHeight: 52)
                }
            }
        }
    }
}

struct CercaniasDetailView: View {
    @Environment(TrenLinkStore.self) private var store

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        let r = journey.route
        ScrollView {
            VStack(spacing: 0) {
                CercaniasMapView(
                    route: r,
                    tick: journey.tick,
                    playing: journey.playing,
                    signal: journey.signal,
                    ride: false,
                    height: 220
                )

                Capsule()
                    .fill(Color.gray.opacity(0.35))
                    .frame(width: 60, height: 4)
                    .padding(12)

                Text("Tiempo estimado")
                    .font(CercaniasStyle.font(15))
                    .foregroundStyle(CercaniasStyle.ink)

                Text("\(r.minutes.last ?? 0) min")
                    .font(CercaniasStyle.font(30))
                    .foregroundStyle(CercaniasStyle.ink)
                    .padding(.vertical, 2)

                Text("Salida \(journey.time(minutesOffset: 0))  →  Llegada \(journey.time(minutesOffset: r.minutes.last ?? 0))")
                    .font(CercaniasStyle.font(16, bold: true))
                    .foregroundStyle(CercaniasStyle.ink)

                HStack(spacing: 6) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(CercaniasStyle.green)
                    Text("TrenLink · Simulación sin cobertura")
                        .font(CercaniasStyle.font(13, bold: true))
                        .foregroundStyle(CercaniasStyle.green)
                }
                .padding(10)

                Divider().background(CercaniasStyle.fog)

                CercaniasTimelineView()
                    .padding(18)
            }
        }
        .background(Color.white)
    }
}

struct CercaniasPlatformView: View {
    @Environment(TrenLinkStore.self) private var store
    let onOpenSheet: (CercaniasSheetKind) -> Void

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        let r = journey.route
        let s = journey.signal ? journey.step : -1
        let good = s == 2
        let alertColor: Color = good ? CercaniasStyle.green : (s == 1 ? CercaniasStyle.blue : CercaniasStyle.red)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(r.stops.first ?? "Estación")
                        .font(CercaniasStyle.font(23, bold: true))
                        .foregroundStyle(CercaniasStyle.ink)
                    Spacer()
                    CercaniasLinkMark(signal: journey.signal) {
                        onOpenSheet(.trenLink)
                    }
                }

                HStack(spacing: 10) {
                    CercaniasBadge(route: r)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Destino \(r.destination)")
                            .font(CercaniasStyle.font(15, bold: true))
                            .foregroundStyle(CercaniasStyle.ink)
                        Text("Tren \(r.train) · \(journey.time(minutesOffset: 3))  (+3 min)")
                            .font(CercaniasStyle.font(13))
                            .foregroundStyle(CercaniasStyle.gray)
                    }
                    Spacer()
                    CercaniasTrackPill(track: r.track + (journey.step > 0 ? 1 : 0))
                }

                Divider().background(CercaniasStyle.fog)

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Image(systemName: good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(alertColor)
                        Text(
                            s == 0 ? "Este no es tu tren" :
                            s == 1 ? "Cambio de vía" :
                            s == 2 ? "Este es tu tren" : "Señal interrumpida"
                        )
                        .font(CercaniasStyle.font(18, bold: true))
                        .foregroundStyle(alertColor)
                    }
                    Text(
                        s == 0 ? "Entra el \(journey.other.line) a \(journey.other.destination) (\(journey.other.train)). Espera al \(r.line)." :
                        s == 1 ? "Tu tren sale ahora de la vía \(r.track + 1). Antes, vía \(r.track)." :
                        s == 2 ? "Tren \(r.train) detectado en la vía \(r.track + 1)." :
                        "Toca «Sin señal» para volver a conectar."
                    )
                    .font(CercaniasStyle.font(15))
                    .foregroundStyle(CercaniasStyle.ink)
                }
                .padding(15)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alertColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .animation(.easeInOut(duration: 0.2), value: s)

                if let pkt = journey.packet {
                    CercaniasCoachesView(packet: pkt)
                }

                CercaniasCaptionCard(onOpen: { onOpenSheet(.megafonia) })

                if journey.step < 2 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tu recorrido")
                            .font(CercaniasStyle.font(17, bold: true))
                            .foregroundStyle(CercaniasStyle.ink)
                        CercaniasTimelineView()
                    }
                }
            }
            .padding(16)
        }
        .background(Color.white)
    }
}

struct CercaniasCoachesView: View {
    @Environment(TrenLinkStore.self) private var store
    let packet: CercaniasPacket

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        let best = packet.best(pmr: journey.pmr)

        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(CercaniasStyle.green)
                Text(journey.pmr ? "Menor ocupación · PMR" : "Menor ocupación")
                    .font(CercaniasStyle.font(17, bold: true))
                    .foregroundStyle(CercaniasStyle.ink)
            }

            Text(journey.recommendation)
                .font(CercaniasStyle.font(21, bold: true))
                .foregroundStyle(CercaniasStyle.green)
                .contentTransition(.numericText())

            Text(journey.direction(from: journey.coach, to: best))
                .font(CercaniasStyle.font(15, bold: true))
                .foregroundStyle(CercaniasStyle.ink)

            HStack {
                Text("← Cabeza")
                Spacer()
                Text("Cola →")
            }
            .font(CercaniasStyle.font(12))
            .foregroundStyle(CercaniasStyle.gray)

            HStack(spacing: 4) {
                ForEach(Array(packet.occupancy.enumerated()), id: \.offset) { index, load in
                    let n = index + 1
                    let isBest = n == best
                    let isUserCoach = journey.coach == n
                    let fg: Color = isBest ? .white : CercaniasStyle.ink
                    let fill: Color = load >= 75 ? CercaniasStyle.red : (load >= 45 ? CercaniasStyle.amber : CercaniasStyle.green)

                    Button {
                        journey.coach = n
                        journey.onSyncLiveActivity?()
                    } label: {
                        VStack(spacing: 5) {
                            Text("\(n)")
                                .font(CercaniasStyle.font(15, bold: true))
                                .foregroundStyle(fg)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(fg.opacity(0.15))
                                    Capsule()
                                        .fill(isBest ? Color.white : fill)
                                        .frame(width: max(4, geo.size.width * CGFloat(load) / 100.0))
                                        .animation(.easeInOut(duration: 0.45), value: load)
                                }
                            }
                            .frame(height: 5)
                            .padding(.horizontal, 4)

                            Text("\(load)%")
                                .font(CercaniasStyle.font(12, bold: true))
                                .foregroundStyle(fg)
                        }
                        .padding(.horizontal, 3)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .background(isBest ? CercaniasStyle.green : CercaniasStyle.fog, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(isUserCoach ? CercaniasStyle.ink : .clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Estás junto al coche \(journey.coach). Toca otro para cambiar tu posición.")
                .font(CercaniasStyle.font(13))
                .foregroundStyle(CercaniasStyle.gray)

            HStack(spacing: 8) {
                CercaniasChip(label: "Solo PMR", active: journey.pmr) {
                    journey.pmr.toggle()
                    journey.onSyncLiveActivity?()
                }
                CercaniasChip(label: "Simular subida", active: false) {
                    journey.wave += 1
                    journey.onSyncLiveActivity?()
                }
            }

            if journey.pmr {
                Text("Acceso adaptado en los coches 2 y 5.")
                    .font(CercaniasStyle.font(13))
                    .foregroundStyle(CercaniasStyle.blue)
            }
        }
    }
}

struct CercaniasCaptionCard: View {
    @Environment(TrenLinkStore.self) private var store
    let onOpen: () -> Void

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        @Bindable var bindableStore = store
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(journey.signal ? CercaniasStyle.green : CercaniasStyle.gray)
                Text("Megafonía")
                    .font(CercaniasStyle.font(16, bold: true))
                    .foregroundStyle(CercaniasStyle.ink)
                Spacer()
                Text(journey.signal ? (journey.history.first?.source ?? "TrenLink") : "Historial")
                    .font(CercaniasStyle.font(12, bold: true))
                    .foregroundStyle(CercaniasStyle.gray)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(CercaniasStyle.ink)
            }

            if journey.signal {
                Text(journey.announcement(for: store.selectedLanguage))
                    .font(CercaniasStyle.font(16))
                    .foregroundStyle(CercaniasStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CercaniasLanguageMenu(selectedLanguage: $bindableStore.selectedLanguage)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CercaniasStyle.fog, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture(perform: onOpen)
    }
}

struct CercaniasServicesView: View {
    let signal: Bool
    let limit: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if signal {
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(CercaniasStyle.green)
                    Text("Servicios del tren")
                        .font(CercaniasStyle.font(18, bold: true))
                        .foregroundStyle(CercaniasStyle.ink)
                }
                Text("Aseo adaptado · Coche 2 · \(limit ? "Ocupado" : "Libre")")
                    .font(CercaniasStyle.font(15))
                Text("Aseo · Coche 5 · \(limit ? "Libre" : "Ocupado")")
                    .font(CercaniasStyle.font(15))
                Text("Climatización · \(limit ? "24 °C · Ajustando" : "22 °C · En servicio")")
                    .font(CercaniasStyle.font(15))
                Text("Wi-Fi local · Activa · Sin internet")
                    .font(CercaniasStyle.font(15))
                Text("Cafetería · No disponible en este tren")
                    .font(CercaniasStyle.font(14))
                    .foregroundStyle(CercaniasStyle.gray)
            } else {
                Text("Servicios sin actualizar · Sin señal")
                    .font(CercaniasStyle.font(15))
                    .foregroundStyle(CercaniasStyle.ink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CercaniasRideView: View {
    @Environment(TrenLinkStore.self) private var store
    let onOpenSheet: (CercaniasSheetKind) -> Void

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tiempo restante")
                                .font(CercaniasStyle.font(13))
                                .foregroundStyle(CercaniasStyle.gray)
                            Text(journey.signal ? "\(journey.remaining) min" : "—")
                                .font(CercaniasStyle.font(18, bold: true))
                                .foregroundStyle(CercaniasStyle.ink)
                        }
                        Spacer()
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Llegada")
                                .font(CercaniasStyle.font(13))
                                .foregroundStyle(CercaniasStyle.gray)
                            Text(journey.signal ? journey.eta : "—")
                                .font(CercaniasStyle.font(18, bold: true))
                                .foregroundStyle(CercaniasStyle.ink)
                        }
                        CercaniasLinkMark(signal: journey.signal) {
                            onOpenSheet(.trenLink)
                        }
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                    .background(CercaniasStyle.fog)

                    ZStack(alignment: .topLeading) {
                        CercaniasMapView(
                            route: journey.route,
                            tick: journey.tick,
                            playing: journey.playing,
                            signal: journey.signal,
                            ride: true,
                            height: 225
                        )
                        HStack(spacing: 8) {
                            CercaniasBadge(route: journey.route)
                            Text(journey.signal ? "\(journey.speed) km/h" : "Sin señal")
                                .font(CercaniasStyle.font(14, bold: true))
                                .foregroundStyle(CercaniasStyle.ink)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white, in: Capsule())
                        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                        .padding(12)
                    }

                    VStack(spacing: 11) {
                        Button {
                            onOpenSheet(.stops)
                        } label: {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(
                                        !journey.signal ? "Esperando a TrenLink" :
                                        journey.arrived ? "Has llegado a \(journey.nextStop)" :
                                        "Próxima parada: \(journey.nextStop)"
                                    )
                                    .font(CercaniasStyle.font(16, bold: true))
                                    .foregroundStyle(.white)

                                    Text(
                                        !journey.signal ? "Ver recorrido" :
                                        journey.arrived ? "Fin del trayecto" :
                                        journey.limit ? "Obras · Límite 25 km/h · +5 min" :
                                        "En \(journey.untilNext) min · +\(journey.delay) min"
                                    )
                                    .font(CercaniasStyle.font(14))
                                    .foregroundStyle(.white)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CercaniasStyle.ink, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            onOpenSheet(.onboard)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(journey.signal ? CercaniasStyle.green : CercaniasStyle.gray)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(journey.recommendation)
                                        .font(CercaniasStyle.font(16, bold: true))
                                        .foregroundStyle(CercaniasStyle.ink)
                                    Text(journey.signal ? "Aseo 2 \(journey.limit ? "ocupado" : "libre") · \(journey.limit ? 24 : 22) °C · Servicios" : "Ver servicios")
                                        .font(CercaniasStyle.font(13))
                                        .foregroundStyle(CercaniasStyle.gray)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(CercaniasStyle.ink)
                            }
                            .padding(13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.gray.opacity(0.35), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        CercaniasCaptionCard(onOpen: { onOpenSheet(.megafonia) })
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                }
            }
            .background(Color.white)

            if journey.arrived {
                CercaniasActionButton(label: "Finalizar trayecto") {
                    journey.finishToPlanner()
                }
                .background(Color.white)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CercaniasChip(label: journey.playing ? "Pausar" : "Continuar", active: true) {
                            journey.setPlaying(!journey.playing)
                        }
                        if journey.tick < 23 {
                            CercaniasChip(label: "Obras") {
                                journey.advance(25)
                            }
                        }
                        CercaniasChip(label: "Siguiente parada") {
                            journey.advance((journey.section + 1) * 20)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .background(Color.white)
            }
        }
    }
}

struct CercaniasModalSheet: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let sheet: CercaniasSheetKind

    private var journey: CercaniasJourneyStore {
        store.cercanias
    }

    var body: some View {
        @Bindable var bindableStore = store
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(sheet.rawValue)
                        .font(CercaniasStyle.font(23, bold: true))
                        .foregroundStyle(CercaniasStyle.ink)
                    Spacer()
                    Button("Cerrar") {
                        dismiss()
                    }
                    .font(CercaniasStyle.font(14, bold: true))
                    .foregroundStyle(CercaniasStyle.red)
                }

                switch sheet {
                case .trenLink:
                    Text(store.liveActivity.state == .active ? "Live Activity de iOS activa" : "Tarjeta de viaje TrenLink")
                        .font(CercaniasStyle.font(14, bold: true))
                        .foregroundStyle(CercaniasStyle.blue)

                    HStack(spacing: 8) {
                        CercaniasChip(label: store.liveActivity.state == .active ? "Live Activity activa" : "Activar Live Activity", active: store.liveActivity.state == .active) {
                            journey.onSyncLiveActivity?()
                        }
                        CercaniasChip(label: "Always-On: \(store.alwaysOnDisplayEnabled ? "ON" : "OFF")", active: store.alwaysOnDisplayEnabled) {
                            store.alwaysOnDisplayEnabled.toggle()
                        }
                    }

                    let beaconSource = journey.receivedBeaconPacket.map { "Tren \($0.train)" } ?? "Estación de \(journey.route.stops.first ?? "Madrid")"
                    Text("Baliza activa · \(journey.signal ? beaconSource : "Sin señal")")
                        .font(CercaniasStyle.font(15))
                        .foregroundStyle(CercaniasStyle.ink)

                    Text("El icono de ondas señala la información local de TrenLink. La demo funciona sin datos móviles y recibe locuciones reales de Raspberry Pi Pico 2 W.")
                        .font(CercaniasStyle.font(15))
                        .foregroundStyle(CercaniasStyle.gray)

                    CercaniasActionButton(label: journey.signal ? "Simular pérdida de señal" : "Recuperar señal") {
                        journey.signal.toggle()
                        journey.onSyncLiveActivity?()
                        dismiss()
                    }

                case .megafonia:
                    CercaniasLanguageMenu(selectedLanguage: $bindableStore.selectedLanguage)

                    if journey.signal {
                        CercaniasActionButton(label: "Recibir locución por TrenLink") {
                            journey.demoTranscript()
                        }
                    }

                    ForEach(journey.history) { notice in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(notice.time)   ·   \(notice.source)")
                                .font(CercaniasStyle.font(13, bold: true))
                                .foregroundStyle(CercaniasStyle.green)
                            Text(notice.text(for: store.selectedLanguage))
                                .font(CercaniasStyle.font(18))
                                .foregroundStyle(CercaniasStyle.ink)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CercaniasStyle.fog, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                case .onboard:
                    CercaniasServicesView(signal: journey.signal, limit: journey.limit)
                    if journey.signal, let pkt = journey.packet {
                        CercaniasCoachesView(packet: pkt)
                    }
                    CercaniasTimelineView()

                case .stops:
                    CercaniasTimelineView()
                }
            }
            .padding(20)
        }
        .background(Color.white)
    }
}

struct CercaniasLivePAView: View {
    @Environment(TrenLinkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var bindableStore = store
        VStack(alignment: .leading, spacing: 0) {
            CercaniasHeader(title: "Megafonía en vivo", onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        CercaniasLanguageMenu(selectedLanguage: $bindableStore.selectedLanguage)

                        if store.bleCentral.isScanning {
                            CercaniasChip(label: "Parar") {
                                store.bleCentral.stopScanning()
                            }
                        } else {
                            CercaniasChip(label: "Escuchar TrenLink", active: true) {
                                store.bleCentral.startScanning()
                            }
                        }
                    }

                    Text(store.bleCentral.picoStatusText)
                        .font(CercaniasStyle.font(14, bold: true))
                        .foregroundStyle(CercaniasStyle.gray)

                    if store.picoLiveHistory.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Esperando paquete BLE v2 de Raspberry Pi Pico 2 W (0xFFFF · TL\\x02\\x04)...")
                                .font(CercaniasStyle.font(16))
                                .foregroundStyle(CercaniasStyle.gray)
                            CercaniasChip(label: "Probar aviso simulado Pico 2 W", active: true) {
                                store.bleCentral.injectSimulatedPicoPA(translations: [
                                    "es": "Próxima estación, Madrid-Atocha Cercanías. Enlace con líneas C-1, C-2, C-3, C-4, C-5, C-7, C-8, C-10 y Alta Velocidad.",
                                    "en": "Next station, Madrid-Atocha Cercanías. Connection with commuter lines C-1 to C-10 and High Speed.",
                                    "fr": "Prochaine gare, Madrid-Atocha Cercanías. Correspondance avec les lignes C-1 à C-10 et Grande Vitesse.",
                                    "ca": "Pròxima estació, Madrid-Atocha Cercanías. Enllaç amb les línies C-1 a C-10 i Alta Velocitat.",
                                    "eu": "Hurrengo geltokia, Madrid-Atocha Cercanías. Lotura C-1etik C-10era arteko lineekin eta Abiadura Handiarekin.",
                                    "gl": "Próxima estación, Madrid-Atocha Cercanías. Ligazón coas liñas C-1 a C-10 e Alta Velocidade."
                                ])
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CercaniasStyle.fog, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        ForEach(Array(store.picoLiveHistory.enumerated()), id: \.element.id) { index, notice in
                            Text(notice.text(for: store.selectedLanguage))
                                .font(CercaniasStyle.font(index == 0 ? 24 : 17, bold: index == 0))
                                .foregroundStyle(CercaniasStyle.ink)
                                .padding(18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(CercaniasStyle.fog, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(Color.white)
        .onAppear {
            if !store.bleCentral.isScanning && store.bleCentral.adapterState == .poweredOn {
                store.bleCentral.startScanning()
            }
        }
    }
}

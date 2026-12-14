import SwiftUI
import CoreImage.CIFilterBuiltins
import TrenLinkCore

struct EnRutaRootView: View {
    @Environment(TrenLinkStore.self) private var store

    var body: some View {
        Group {
            switch store.enRuta.page {
            case .ticket:
                AVETicketView()
            case .route:
                AVERouteView()
            }
        }
        .background(EnRutaStyle.paper.ignoresSafeArea())
        .onAppear {
            if !store.bleCentral.isScanning && store.bleCentral.adapterState == .poweredOn {
                store.bleCentral.startScanning()
            }
        }
    }
}

struct AVEPanel<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(EnRutaStyle.line, lineWidth: 1)
        )
    }
}

struct AVEBrandPill: View {
    var body: some View {
        Text("AVE")
            .font(EnRutaStyle.font(12, bold: true))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(EnRutaStyle.purple, in: Capsule())
    }
}

struct AVEAnnouncementPanel: View {
    @Environment(TrenLinkStore.self) private var store
    @State private var showPrevious: Bool = false

    var body: some View {
        @Bindable var bindableStore = store
        let captions = store.picoLiveHistory.map { $0.text(for: store.selectedLanguage) }

        AVEPanel {
            HStack {
                Text(store.selectedLanguage.paTitle)
                    .font(EnRutaStyle.font(16, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)
                Spacer()
                Menu {
                    ForEach(AppLanguage.picoLanguages) { lang in
                        Button {
                            bindableStore.selectedLanguage = lang
                        } label: {
                            if store.selectedLanguage == lang {
                                Label(lang.displayName, systemImage: "checkmark")
                            } else {
                                Text(lang.displayName)
                            }
                        }
                    }
                } label: {
                    Text("\(store.selectedLanguage.displayName) ▾")
                        .font(EnRutaStyle.font(14, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                }
            }

            Text(store.bleCentral.picoStatusText)
                .font(EnRutaStyle.font(13, bold: true))
                .foregroundStyle(EnRutaStyle.purple)

            Button(store.bleCentral.isScanning ? "Pausar escucha" : "Activar escucha") {
                if store.bleCentral.isScanning {
                    store.bleCentral.stopScanning()
                    store.bleCentral.picoStatusText = "Escucha pausada"
                } else {
                    store.bleCentral.startScanning()
                }
            }
            .font(EnRutaStyle.font(14, medium: true))
            .foregroundStyle(EnRutaStyle.purple)

            if let latest = captions.first {
                Text(latest)
                    .font(EnRutaStyle.font(16))
                    .foregroundStyle(EnRutaStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("En espera de avisos de megafonía por BLE (Pico 2 W).")
                    .font(EnRutaStyle.font(14))
                    .foregroundStyle(EnRutaStyle.muted)
            }

            if captions.count > 1 {
                Button(showPrevious ? "Ocultar anteriores" : "Avisos anteriores") {
                    showPrevious.toggle()
                }
                .font(EnRutaStyle.font(14, medium: true))
                .foregroundStyle(EnRutaStyle.purple)

                if showPrevious {
                    ForEach(Array(captions.dropFirst().enumerated()), id: \.offset) { _, line in
                        Divider().background(EnRutaStyle.line)
                        Text(line)
                            .font(EnRutaStyle.font(14))
                            .foregroundStyle(EnRutaStyle.ink)
                    }
                }
            }
        }
    }
}

struct AVETicketView: View {
    @Environment(TrenLinkStore.self) private var store

    private var enRuta: AVEEnRutaStore {
        store.enRuta
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Button {
                        enRuta.page = .route
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(EnRutaStyle.ink)
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Volver")

                    Text("Tu billete")
                        .font(EnRutaStyle.font(22, bold: true))
                        .foregroundStyle(EnRutaStyle.ink)
                }

                AVEPanel {
                    HStack {
                        AVEBrandPill()
                        Spacer()
                        Text("Billete de demostración")
                            .font(EnRutaStyle.font(13, medium: true))
                            .foregroundStyle(EnRutaStyle.purple)
                    }

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AVEEnRutaData.clock(minute: 0))
                                .font(EnRutaStyle.font(24, bold: true))
                                .foregroundStyle(EnRutaStyle.ink)
                            Text(AVEEnRutaData.stops.first?.name ?? "")
                                .font(EnRutaStyle.font(14))
                                .foregroundStyle(EnRutaStyle.ink)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text("→")
                            .font(EnRutaStyle.font(22, bold: true))
                            .foregroundStyle(EnRutaStyle.ink)
                            .padding(.horizontal, 8)

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(AVEEnRutaData.clock(minute: AVEEnRutaData.stops.last?.minute ?? 214))
                                .font(EnRutaStyle.font(24, bold: true))
                                .foregroundStyle(EnRutaStyle.ink)
                            Text(AVEEnRutaData.stops.last?.name ?? "")
                                .font(EnRutaStyle.font(14))
                                .foregroundStyle(EnRutaStyle.ink)
                                .multilineTextAlignment(.trailing)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    ZStack {
                        AVEQRPreview(payload: "TRENLINK-DEMO-AVE-02076")
                            .frame(width: 92, height: 92)
                        Text("DEMO")
                            .font(EnRutaStyle.font(14, bold: true))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 4)
                            .background(EnRutaStyle.purple, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)

                    Text("Sin validez para viajar")
                        .font(EnRutaStyle.font(15, bold: true))
                        .foregroundStyle(EnRutaStyle.purple)
                        .frame(maxWidth: .infinity, alignment: .center)

                    AVEDashedRule()

                    HStack {
                        AVETicketField(label: "Tren", value: "AVE 02076")
                        Spacer()
                        AVETicketField(label: "Coche", value: "\(AVEEnRutaData.ticketCoach)")
                        Spacer()
                        AVETicketField(label: "Plaza", value: AVEEnRutaData.ticketSeat)
                    }

                    Text("Localizador   DEMO-AVE")
                        .font(EnRutaStyle.font(14, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                }

                AVEAnnouncementPanel()

                Button {
                    enRuta.followFromTicket()
                    Task {
                        await store.feedback.requestNotificationPermission()
                    }
                } label: {
                    Text("Seguir viaje")
                        .font(EnRutaStyle.font(15, bold: true))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(EnRutaStyle.purple, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    enRuta.openTrainPlanFromTicket()
                } label: {
                    Text("Ver plano del tren")
                        .font(EnRutaStyle.font(15, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.clear, in: Capsule())
                        .overlay(Capsule().strokeBorder(EnRutaStyle.stopGrey, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .background(EnRutaStyle.paper)
    }
}

private struct AVETicketField: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(EnRutaStyle.font(12, medium: true))
                .foregroundStyle(EnRutaStyle.muted)
            Text(value)
                .font(EnRutaStyle.font(16, bold: true))
                .foregroundStyle(EnRutaStyle.ink)
        }
    }
}

private struct AVEDashedRule: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 9
            var x: CGFloat = 0
            while x < size.width {
                var seg = Path()
                seg.move(to: CGPoint(x: x, y: size.height / 2))
                seg.addLine(to: CGPoint(x: min(x + step / 2, size.width), y: size.height / 2))
                context.stroke(seg, with: .color(EnRutaStyle.line), lineWidth: 1)
                x += step
            }
        }
        .frame(height: 16)
    }
}

private struct AVEQRPreview: View {
    let payload: String

    var body: some View {
        if let image = qrImage(from: payload) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
        }
    }

    private func qrImage(from string: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let context = CIContext()
        guard let cg = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct AVERouteView: View {
    @Environment(TrenLinkStore.self) private var store

    private var enRuta: AVEEnRutaStore {
        store.enRuta
    }

    var body: some View {
        let reading = enRuta.progress
        let buttonTitle: String = {
            if enRuta.accelerated { return "Pausar simulación" }
            if reading.nextStop == nil { return "Repetir simulación acelerada" }
            if reading.minute == 0 { return "Iniciar simulación acelerada" }
            return "Continuar simulación acelerada"
        }()

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Text("MZA")
                            .font(EnRutaStyle.font(11, bold: true))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 50)
                            .background(EnRutaStyle.purple, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Text("En ruta")
                            .font(EnRutaStyle.font(22, bold: true))
                            .foregroundStyle(EnRutaStyle.ink)

                        Spacer()

                        Text("TrenLink · Demo")
                            .font(EnRutaStyle.font(13, medium: true))
                            .foregroundStyle(EnRutaStyle.purple)
                    }

                    AVEAnnouncementPanel()

                    HStack(spacing: 8) {
                        Button {
                            enRuta.page = .ticket
                        } label: {
                            Text("Ver billete")
                                .font(EnRutaStyle.font(14, medium: true))
                                .foregroundStyle(EnRutaStyle.purple)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .overlay(Capsule().strokeBorder(EnRutaStyle.stopGrey, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Button {
                            withAnimation {
                                proxy.scrollTo("trainSection", anchor: .top)
                            }
                        } label: {
                            Text("Tu tren")
                                .font(EnRutaStyle.font(14, medium: true))
                                .foregroundStyle(EnRutaStyle.purple)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .overlay(Capsule().strokeBorder(EnRutaStyle.stopGrey, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        enRuta.toggleAcceleratedSimulation()
                    } label: {
                        Text(buttonTitle)
                            .font(EnRutaStyle.font(15, bold: true))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(EnRutaStyle.purple, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    AVETrackingMapCard(
                        progress: reading,
                        showStops: enRuta.showStops,
                        onToggleStops: { enRuta.showStops.toggle() }
                    )

                    if enRuta.showStops {
                        AVERouteStopsCard(progress: reading)
                    }

                    Button {
                        enRuta.advanceToNextStop()
                    } label: {
                        Text("Avanzar a la próxima parada")
                            .font(EnRutaStyle.font(14, medium: true))
                            .foregroundStyle(reading.nextStop != nil && !enRuta.accelerated ? EnRutaStyle.purple : EnRutaStyle.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .overlay(Capsule().strokeBorder(EnRutaStyle.stopGrey, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(reading.nextStop == nil || enRuta.accelerated)

                    HStack {
                        Button(reading.delay == 0 ? "Simular +8 min" : "Quitar retraso") {
                            enRuta.toggleDelay()
                        }
                        .font(EnRutaStyle.font(14, medium: true))
                        .foregroundStyle(reading.nextStop != nil ? EnRutaStyle.purple : EnRutaStyle.muted)
                        .disabled(reading.nextStop == nil)

                        Spacer()

                        Button("Reiniciar") {
                            enRuta.resetSimulation()
                        }
                        .font(EnRutaStyle.font(14, medium: true))
                        .foregroundStyle(EnRutaStyle.purple)
                    }

                    Button {
                        enRuta.toggleLiveActivity()
                        Task {
                            await store.feedback.requestNotificationPermission()
                        }
                    } label: {
                        Text(enRuta.liveEnabled ? "Detener Live Activity" : "Activar Live Activity")
                            .font(EnRutaStyle.font(14, medium: true))
                            .foregroundStyle(reading.nextStop != nil ? EnRutaStyle.purple : EnRutaStyle.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .overlay(Capsule().strokeBorder(EnRutaStyle.stopGrey, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(reading.nextStop == nil)

                    AVETrainSectionView(
                        progress: reading,
                        accelerated: enRuta.accelerated,
                        onPause: { enRuta.pauseSimulation() }
                    )
                    .id("trainSection")
                }
                .padding(20)
            }
            .background(EnRutaStyle.paper)
            .onChange(of: enRuta.scrollToTrainTrigger) { _, _ in
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(80))
                    withAnimation {
                        proxy.scrollTo("trainSection", anchor: .top)
                    }
                }
            }
            .onAppear {
                if enRuta.scrollToTrainTrigger > 0 {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(100))
                        withAnimation {
                            proxy.scrollTo("trainSection", anchor: .top)
                        }
                    }
                }
            }
        }
    }
}

private struct AVETrackingMapCard: View {
    let progress: AVEProgress
    let showStops: Bool
    let onToggleStops: () -> Void

    var body: some View {
        let late = progress.delay > 0
        let nextStop = progress.nextStop

        VStack(spacing: 0) {
            AVEGeographicMapView(progress: progress)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AVEBrandPill()
                    Text("DEMO")
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(EnRutaStyle.muted)
                    Spacer()
                    Text(late ? "+\(progress.delay) min" : "En hora")
                        .font(EnRutaStyle.font(13, medium: true))
                        .foregroundStyle(late ? EnRutaStyle.delayText : EnRutaStyle.onTimeText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(late ? EnRutaStyle.delayBg : EnRutaStyle.onTimeBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Text(nextStop == nil ? "Llegada a destino" : "Próxima parada")
                    .font(EnRutaStyle.font(14))
                    .foregroundStyle(EnRutaStyle.muted)

                Text(nextStop?.name ?? AVEEnRutaData.stops.last?.name ?? "Granada")
                    .font(EnRutaStyle.font(24, bold: true))
                    .foregroundStyle(EnRutaStyle.ink)

                AVEStopProgressBar(progress: progress)

                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(EnRutaStyle.purple)
                    Text("Llegada a las \(progress.timeAt(AVEEnRutaData.stops.last!))")
                        .font(EnRutaStyle.font(14))
                        .foregroundStyle(EnRutaStyle.muted)
                }

                Text(
                    progress.minutesToNext.map { "\($0) min a próxima parada · \(progress.minutesRemaining) min a destino" }
                        ?? "Viaje simulado finalizado"
                )
                .font(EnRutaStyle.font(14))
                .foregroundStyle(EnRutaStyle.muted)

                Button(showStops ? "Ocultar ruta" : "Ver ruta", action: onToggleStops)
                    .font(EnRutaStyle.font(14, medium: true))
                    .foregroundStyle(EnRutaStyle.purple)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(EnRutaStyle.line, lineWidth: 1)
        )
    }
}

private struct AVEStopProgressBar: View {
    let progress: AVEProgress

    var body: some View {
        let stops = AVEEnRutaData.stops
        let nextIndex = progress.nextStop.flatMap { stops.firstIndex(of: $0) }

        Canvas { context, size in
            let y = size.height / 2
            func x(_ index: Int) -> CGFloat {
                9 + (size.width - 18) * CGFloat(index) / CGFloat(max(1, stops.count - 1))
            }

            var bgLine = Path()
            bgLine.move(to: CGPoint(x: x(0), y: y))
            bgLine.addLine(to: CGPoint(x: x(stops.count - 1), y: y))
            context.stroke(bgLine, with: .color(EnRutaStyle.line), lineWidth: 3)

            if let nextIndex {
                var activeLine = Path()
                activeLine.move(to: CGPoint(x: x(nextIndex), y: y))
                activeLine.addLine(to: CGPoint(x: x(stops.count - 1), y: y))
                context.stroke(activeLine, with: .color(EnRutaStyle.purple), lineWidth: 3)
            }

            for (index, stop) in stops.enumerated() {
                let pt = CGPoint(x: x(index), y: y)
                let selected = index == nextIndex
                if selected {
                    context.fill(
                        Path(ellipseIn: CGRect(x: pt.x - 9, y: pt.y - 9, width: 18, height: 18)),
                        with: .color(EnRutaStyle.purple.opacity(0.15))
                    )
                }
                let dotColor = progress.reached(stop) ? EnRutaStyle.stopGrey : EnRutaStyle.purple
                context.fill(
                    Path(ellipseIn: CGRect(x: pt.x - 5.5, y: pt.y - 5.5, width: 11, height: 11)),
                    with: .color(dotColor)
                )
                if !selected {
                    context.fill(
                        Path(ellipseIn: CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)),
                        with: .color(.white)
                    )
                }
            }
        }
        .frame(height: 28)
    }
}

private struct AVERouteStopsCard: View {
    let progress: AVEProgress

    var body: some View {
        let stops = AVEEnRutaData.stops
        AVEPanel {
            Text("Paradas del trayecto")
                .font(EnRutaStyle.font(18, bold: true))
                .foregroundStyle(EnRutaStyle.ink)

            VStack(spacing: 0) {
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    let highlighted = progress.nextStop == stop
                    let visited = progress.reached(stop)

                    HStack(spacing: 7) {
                        Canvas { context, size in
                            let midY = size.height / 2
                            let x = size.width / 2
                            if index > 0 {
                                var topLine = Path()
                                topLine.move(to: CGPoint(x: x, y: 0))
                                topLine.addLine(to: CGPoint(x: x, y: midY))
                                context.stroke(topLine, with: .color(visited ? EnRutaStyle.purple : EnRutaStyle.line), lineWidth: 2)
                            }
                            if index < stops.count - 1 {
                                var bottomLine = Path()
                                bottomLine.move(to: CGPoint(x: x, y: midY))
                                bottomLine.addLine(to: CGPoint(x: x, y: size.height))
                                context.stroke(bottomLine, with: .color(EnRutaStyle.line), lineWidth: 2)
                            }
                            let dotColor = (visited || highlighted) ? EnRutaStyle.purple : EnRutaStyle.line
                            context.fill(Path(ellipseIn: CGRect(x: x - 5, y: midY - 5, width: 10, height: 10)), with: .color(dotColor))
                            if highlighted {
                                context.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: midY - 2.5, width: 5, height: 5)), with: .color(.white))
                            }
                        }
                        .frame(width: 20, height: 40)

                        Text(stop.name)
                            .font(EnRutaStyle.font(15, bold: highlighted))
                            .foregroundStyle(EnRutaStyle.ink)

                        Spacer()

                        Text(progress.timeAt(stop))
                            .font(EnRutaStyle.font(14))
                            .foregroundStyle(highlighted ? EnRutaStyle.purple : EnRutaStyle.muted)
                    }
                    .frame(minHeight: 40)
                }
            }
        }
    }
}

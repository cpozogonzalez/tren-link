import SwiftUI
import TrenLinkCore

struct OnboardView: View {
    @Environment(TrenLinkStore.self) private var store

    private var telemetry: OnboardTelemetryPayload {
        store.onboardTelemetry
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    OnboardTrainHeaderCard(
                        telemetry: telemetry,
                        viaBLE: store.hasActiveBLESignal || store.isTunnelOfflineSimulated,
                        liveActivityState: store.liveActivity.state,
                        liveActivityMessage: store.liveActivity.statusMessage,
                        onToggleLiveActivity: { store.toggleLiveActivity() },
                        onSwitchToCercanias: { store.runScenarioSolTunnelLTV() },
                        onSwitchToAVE: { store.runScenarioAVES103() }
                    )

                    HStack(spacing: 12) {
                        SpeedometerCard(
                            speedKmh: telemetry.speedKmh,
                            maxSpeedKmh: telemetry.maxSpeedKmh,
                            limitKmh: telemetry.ltv.isActive ? telemetry.ltv.limitKmh : telemetry.ltv.normalKmh,
                            ltvActive: telemetry.ltv.isActive
                        )
                        NextStopCard(
                            stopName: telemetry.nextStopName,
                            etaMinutes: telemetry.nextStopEtaMinutes,
                            distanceKm: telemetry.distanceToNextStopKm,
                            doorsSide: telemetry.services.doorsSide,
                            delayMinutes: telemetry.delayMinutes
                        )
                    }
                    .padding(.horizontal, 16)

                    if telemetry.ltv.isActive {
                        LTVBannerCard(ltv: telemetry.ltv)
                            .padding(.horizontal, 16)
                    }

                    TrainOccupancySection(
                        cars: telemetry.cars,
                        detectedCar: telemetry.detectedCarNumber
                    )
                    .padding(.horizontal, 16)

                    OnboardServicesGrid(
                        services: telemetry.services,
                        cars: telemetry.cars
                    )
                    .padding(.horizontal, 16)

                    UpcomingStopsTimeline(stops: telemetry.stops)
                        .padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
            .background(RenfeTheme.groupedBackground)
            .navigationTitle("Onboard")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct OnboardTrainHeaderCard: View {
    let telemetry: OnboardTelemetryPayload
    let viaBLE: Bool
    let liveActivityState: LiveActivityRunState
    let liveActivityMessage: String
    let onToggleLiveActivity: () -> Void
    let onSwitchToCercanias: () -> Void
    let onSwitchToAVE: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                RenfeLineBadge(lineCode: telemetry.lineCode, font: .headline.bold(), horizontalPadding: 10, verticalPadding: 6)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(telemetry.origin) → \(telemetry.destination)")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(telemetry.trainSeries) · Train #\(telemetry.trainNumber) · Car \(telemetry.detectedCarNumber)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                }
                Spacer()
            }

            HStack(spacing: 8) {
                StatusPill(
                    title: telemetry.inTunnel ? "Tunnel · BLE Active" : (viaBLE ? "BLE Beacon" : "Simulated"),
                    systemImage: "dot.radiowaves.left.and.right",
                    tint: .green
                )

                Spacer()

                Button(action: onSwitchToCercanias) {
                    Text("C-4a Tunnel")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(telemetry.serviceMode == .cercanias ? Color.white : Color.white.opacity(0.18), in: Capsule())
                        .foregroundStyle(telemetry.serviceMode == .cercanias ? RenfeTheme.renfePurple : .white)
                }

                Button(action: onSwitchToAVE) {
                    Text("AVE S-103")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(telemetry.serviceMode == .largaDistancia ? Color.white : Color.white.opacity(0.18), in: Capsule())
                        .foregroundStyle(telemetry.serviceMode == .largaDistancia ? RenfeTheme.renfePurple : .white)
                }
            }

            Button(action: onToggleLiveActivity) {
                HStack {
                    Image(systemName: liveActivityState == .active ? "bolt.badge.checkmark.fill" : "iphone.gen3.radiowaves.left.and.right")
                    VStack(alignment: .leading, spacing: 1) {
                        Text(liveActivityState == .active ? "Live Activity Active (Tap to stop)" : "Pin to Lock Screen (Live Activity)")
                            .font(.caption.bold())
                        Text(liveActivityMessage)
                            .font(.caption2)
                            .opacity(0.85)
                    }
                    Spacer()
                    Image(systemName: liveActivityState == .active ? "stop.circle.fill" : "play.circle.fill")
                        .font(.title3)
                }
                .padding(11)
                .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(RenfeTheme.headerGradient)
    }
}

private struct SpeedometerCard: View {
    let speedKmh: Int
    let maxSpeedKmh: Int
    let limitKmh: Int
    let ltvActive: Bool

    private var progress: Double {
        guard maxSpeedKmh > 0 else { return 0 }
        return min(1.0, max(0.0, Double(speedKmh) / Double(maxSpeedKmh)))
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .trim(from: 0.15, to: 0.85)
                    .stroke(Color.secondary.opacity(0.2), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(90))

                Circle()
                    .trim(from: 0.15, to: 0.15 + (0.70 * progress))
                    .stroke(ltvActive ? RenfeTheme.warningAmber : RenfeTheme.renfePurple, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .animation(.easeOut(duration: 0.4), value: progress)

                VStack(spacing: 1) {
                    Text("\(speedKmh)")
                        .font(.title2.bold().monospacedDigit())
                    Text("km/h")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 96, height: 88)

            Text(ltvActive ? "TSR Limit: \(limitKmh) km/h" : "Normal speed")
                .font(.caption2.bold())
                .foregroundStyle(ltvActive ? RenfeTheme.warningAmber : .secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct NextStopCard: View {
    let stopName: String
    let etaMinutes: Int
    let distanceKm: Double
    let doorsSide: String
    let delayMinutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NEXT STOP")
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Text(stopName)
                .font(.headline)
                .lineLimit(2)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(etaMinutes) min")
                    .font(.title2.bold().monospacedDigit())
                    .foregroundStyle(RenfeTheme.renfePurple)
                Text(String(format: "%.1f km", distanceKm))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                Label("Doors \(doorsSide)", systemImage: "door.left.hand.open")
                    .font(.caption2.bold())
                    .foregroundStyle(.primary)
            }
            if delayMinutes > 0 {
                Text("Est. delay: +\(delayMinutes) min")
                    .font(.caption2.bold())
                    .foregroundStyle(RenfeTheme.warningAmber)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct LTVBannerCard: View {
    let ltv: LTVInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("ADIF TEMPORARY SPEED RESTRICTION (TSR)", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.bold())
                    .foregroundStyle(RenfeTheme.warningAmber)
                Spacer()
                Text(ltv.adifCode)
                    .font(.caption2.monospaced())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(RenfeTheme.warningAmber.opacity(0.18), in: Capsule())
            }
            Text("\(ltv.segmentName): temporary limit of **\(ltv.limitKmh) km/h** (normal \(ltv.normalKmh) km/h).")
                .font(.subheadline)
            Text(ltv.reason)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(RenfeTheme.warningAmber.opacity(0.6), lineWidth: 1.5)
        )
    }
}

private struct TrainOccupancySection: View {
    let cars: [CarOccupancy]
    let detectedCar: Int

    private func color(for level: OccupancyLevel) -> Color {
        switch level {
        case .low: return RenfeTheme.confirmGreen
        case .medium: return RenfeTheme.warningAmber
        case .high: return RenfeTheme.dangerRed
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Car occupancy (BLE Telemetry)")
                    .font(.headline)
                Spacer()
                Text("Car \(detectedCar)")
                    .font(.caption.bold())
                    .foregroundStyle(RenfeTheme.renfePurple)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(cars) { car in
                        let isUserHere = car.carNumber == detectedCar
                        VStack(spacing: 6) {
                            if isUserHere {
                                Text("YOU ARE HERE")
                                    .font(.system(size: 8, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(RenfeTheme.renfePurple, in: Capsule())
                                    .foregroundStyle(.white)
                            } else {
                                Text("Car \(car.carNumber)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.secondary)
                            }

                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.secondary.opacity(0.14))
                                    .frame(width: 64, height: 52)
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(color(for: car.level).opacity(0.75))
                                    .frame(width: 64, height: max(12, 52 * CGFloat(car.occupancyPercent) / 100.0))
                                Text("\(car.occupancyPercent)%")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(.primary)
                                    .padding(.bottom, 6)
                            }

                            HStack(spacing: 4) {
                                if car.hasPMR {
                                    Image(systemName: "figure.roll")
                                        .font(.caption2)
                                }
                                if car.hasBikes {
                                    Image(systemName: "bicycle")
                                        .font(.caption2)
                                }
                                if car.isQuietCar {
                                    Image(systemName: "speaker.slash.fill")
                                        .font(.caption2)
                                }
                                if car.toiletState != .none {
                                    Image(systemName: "toilet.fill")
                                        .font(.caption2)
                                        .foregroundStyle(car.toiletState == .available ? RenfeTheme.confirmGreen : (car.toiletState == .outOfService ? RenfeTheme.dangerRed : RenfeTheme.warningAmber))
                                }
                            }
                            .frame(height: 14)
                        }
                        .padding(8)
                        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(isUserHere ? RenfeTheme.renfePurple : Color.clear, lineWidth: 2)
                        )
                    }
                }
            }
        }
    }
}

private struct OnboardServicesGrid: View {
    let services: OnboardServices
    let cars: [CarOccupancy]

    private var toiletSummary: String {
        let withToilet = cars.filter { $0.toiletState != .none }
        let available = withToilet.filter { $0.toiletState == .available }.map { "C\($0.carNumber)" }
        let out = withToilet.filter { $0.toiletState == .outOfService }.map { "C\($0.carNumber)" }
        if available.isEmpty && out.isEmpty { return "No restrooms on unit" }
        var parts: [String] = []
        if !available.isEmpty { parts.append("Free: \(available.joined(separator: ", "))") }
        if !out.isEmpty { parts.append("Out: \(out.joined(separator: ", "))") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Onboard services")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ServiceTile(
                    icon: "thermometer.medium",
                    title: "Climate",
                    value: String(format: "%.1f °C", services.hvacTemperatureC),
                    detail: services.hvacStatus,
                    tint: RenfeTheme.confirmGreen
                )
                ServiceTile(
                    icon: "toilet.fill",
                    title: "Restrooms",
                    value: toiletSummary,
                    detail: "Onboard sensor",
                    tint: .blue
                )
                ServiceTile(
                    icon: services.wifiConnected ? "wifi" : "dot.radiowaves.left.and.right",
                    title: "Connectivity",
                    value: services.wifiConnected ? "PlayRenfe Active" : "Local BLE Only",
                    detail: services.wifiStatus,
                    tint: RenfeTheme.renfePurple
                )
                if let cafe = services.cafeStatus {
                    ServiceTile(
                        icon: "cup.and.saucer.fill",
                        title: "Café Bar",
                        value: services.cafeCarNumber.map { "Car \($0)" } ?? "Available",
                        detail: cafe,
                        tint: RenfeTheme.warningAmber
                    )
                } else {
                    ServiceTile(
                        icon: "figure.roll",
                        title: "Accessibility",
                        value: "PMR Ready",
                        detail: services.accessibilityStatus,
                        tint: RenfeTheme.confirmGreen
                    )
                }
            }
        }
    }
}

private struct ServiceTile: View {
    let icon: String
    let title: String
    let value: String
    let detail: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.subheadline.bold())
                .lineLimit(2)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct UpcomingStopsTimeline: View {
    let stops: [UpcomingStop]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Route & upcoming stops")
                .font(.headline)

            VStack(spacing: 0) {
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            Circle()
                                .fill(stop.isCurrent ? RenfeTheme.renfePurple : (stop.isNext ? RenfeTheme.confirmGreen : (stop.isPassed ? Color.secondary.opacity(0.4) : Color.primary)))
                                .frame(width: stop.isCurrent || stop.isNext ? 14 : 10, height: stop.isCurrent || stop.isNext ? 14 : 10)
                            if index < stops.count - 1 {
                                Rectangle()
                                    .fill(stop.isPassed ? Color.secondary.opacity(0.3) : RenfeTheme.renfePurple.opacity(0.4))
                                    .frame(width: 2, height: 34)
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(stop.stationName)
                                    .font(stop.isNext || stop.isCurrent ? .subheadline.bold() : .subheadline)
                                    .foregroundStyle(stop.isPassed ? .secondary : .primary)
                                Spacer()
                                Text(stop.isPassed ? "Passed" : (stop.isCurrent ? "At station" : "\(stop.etaMinutes) min (\(stop.scheduledTime))"))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(stop.isNext ? RenfeTheme.renfePurple : .secondary)
                            }
                            if !stop.connections.isEmpty {
                                Text("Connections: \(stop.connections.joined(separator: " · "))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(14)
            .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

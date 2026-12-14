import SwiftUI
import TrenLinkCore

struct HomeView: View {
    @Environment(TrenLinkStore.self) private var store
    @State private var showStationPicker: Bool = false
    var onOpenOnboard: () -> Void

    private var filteredDepartures: [Departure] {
        let query = store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.departures }
        return store.departures.filter {
            $0.destination.localizedCaseInsensitiveContains(query) ||
            $0.lineCode.localizedCaseInsensitiveContains(query) ||
            $0.trainNumber.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        @Bindable var bindableStore = store
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    RenfeHomeHeader(
                        serviceMode: $bindableStore.serviceMode,
                        searchQuery: $bindableStore.searchQuery,
                        selectedStation: store.selectedStation,
                        isFavorite: store.favoriteStationIds.contains(store.selectedStation.id),
                        isTunnelOffline: store.isTunnelOfflineSimulated,
                        hasActiveBLE: store.hasActiveBLESignal,
                        openDataStatus: store.openDataStatusText,
                        onTapStationPicker: { showStationPicker = true },
                        onToggleFavorite: { store.toggleFavorite(store.selectedStation.id) },
                        onRefresh: {
                            Task { await store.refreshOpenData() }
                        }
                    )

                    FavoriteStationsStrip(
                        stations: MadridCatalog.stations.filter { store.favoriteStationIds.contains($0.id) },
                        selectedStationId: store.selectedStation.id,
                        onSelect: { store.selectStation($0) }
                    )

                    RemoteControlStatusStrip(
                        connectedBeaconName: store.bleCentral.connectedBeaconName,
                        liveActivityState: store.liveActivity.state,
                        alwaysOnDisplayEnabled: $bindableStore.alwaysOnDisplayEnabled,
                        hardwareSupportsAOD: store.hardwareSupportsAOD,
                        onToggleLiveActivity: { store.toggleLiveActivity() },
                        onTestNotification: {
                            store.feedback.postNotification(
                                title: "TrenLink · Track Change Alert",
                                body: "Your C-4a to Alcobendas now departs from Platform 6 (BLE Demo).",
                                urgency: .critical
                            )
                        }
                    )
                    .padding(.horizontal, 16)

                    if let matchResult = store.platformMatchResult {
                        PlatformConfirmationBanner(
                            result: matchResult,
                            beacon: store.activePlatformBeacon,
                            onSimulateTrackChange: { store.runScenarioAtochaTrackChange() },
                            onBoardTrain: {
                                if store.serviceMode == .largaDistancia {
                                    store.runScenarioAVES103()
                                } else {
                                    store.runScenarioSolTunnelLTV()
                                }
                                onOpenOnboard()
                            }
                        )
                        .padding(.horizontal, 16)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Upcoming trains")
                                .font(.title3.bold())
                            Spacer()
                            if store.isLoadingOpenData {
                                ProgressView()
                                    .scaleEffect(0.85)
                            } else {
                                Button {
                                    Task { await store.refreshOpenData() }
                                } label: {
                                    Label("Refresh", systemImage: "arrow.clockwise")
                                        .font(.caption.bold())
                                }
                            }
                        }

                        ForEach(filteredDepartures) { departure in
                            DepartureRowCard(
                                departure: departure,
                                isSelectedAsExpected: store.expectedDeparture?.id == departure.id,
                                onSelect: { store.selectExpectedDeparture(departure) }
                            )
                        }
                    }
                    .padding(.horizontal, 16)

                    StationAlertsSection(alerts: store.stationAlerts, stationId: store.selectedStation.id)
                        .padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
            .background(RenfeTheme.groupedBackground)
            .navigationBarHidden(true)
            .sheet(isPresented: $showStationPicker) {
                StationPickerSheet(
                    selectedStationId: store.selectedStation.id,
                    favoriteIds: store.favoriteStationIds,
                    onSelect: { station in
                        store.selectStation(station)
                        showStationPicker = false
                    }
                )
            }
        }
    }
}

private struct RenfeHomeHeader: View {
    @Binding var serviceMode: ServiceMode
    @Binding var searchQuery: String
    let selectedStation: Station
    let isFavorite: Bool
    let isTunnelOffline: Bool
    let hasActiveBLE: Bool
    let openDataStatus: String
    let onTapStationPicker: () -> Void
    let onToggleFavorite: () -> Void
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("renfe · TrenLink")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Text(openDataStatus)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: isTunnelOffline ? "wifi.slash" : "dot.radiowaves.left.and.right")
                    Text(isTunnelOffline ? "No Cell · BLE" : (hasActiveBLE ? "BLE Active" : "Online"))
                }
                .font(.caption2.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    (isTunnelOffline || hasActiveBLE) ? Color.green.opacity(0.28) : Color.white.opacity(0.18),
                    in: Capsule()
                )
                .foregroundStyle(.white)
            }

            Picker("Service", selection: $serviceMode) {
                ForEach(ServiceMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .colorScheme(.dark)

            Button(action: onTapStationPicker) {
                HStack(spacing: 12) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("CURRENT STATION")
                                .font(.caption2.bold())
                                .foregroundStyle(.white.opacity(0.75))
                            if selectedStation.hasBLEBeacons {
                                Text("BLE BEACONS")
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.green.opacity(0.35), in: Capsule())
                                    .foregroundStyle(.white)
                            }
                        }
                        Text(selectedStation.name)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button(action: onToggleFavorite) {
                        Image(systemName: isFavorite ? "star.fill" : "star")
                            .foregroundStyle(isFavorite ? .yellow : .white.opacity(0.8))
                    }
                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(12)
                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.white.opacity(0.75))
                TextField(
                    "",
                    text: $searchQuery,
                    prompt: Text("Where to today? Filter line or destination...").foregroundStyle(.white.opacity(0.65))
                )
                .foregroundStyle(.white)
                .autocorrectionDisabled()
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(RenfeTheme.headerGradient)
    }
}

private struct FavoriteStationsStrip: View {
    let stations: [Station]
    let selectedStationId: String
    let onSelect: (Station) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(stations) { station in
                    let selected = station.id == selectedStationId
                    Button {
                        onSelect(station)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: station.isUnderground ? "arrow.down.circle.fill" : "tram.circle.fill")
                                .foregroundStyle(selected ? .white : RenfeTheme.renfePurple)
                            Text(station.shortName)
                                .font(.caption.bold())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(selected ? RenfeTheme.renfePurple : RenfeTheme.cardBackground, in: Capsule())
                        .foregroundStyle(selected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

private struct PlatformConfirmationBanner: View {
    let result: PlatformMatchResult
    let beacon: PlatformBeaconPayload?
    let onSimulateTrackChange: () -> Void
    let onBoardTrain: () -> Void

    var body: some View {
        switch result {
        case let .confirmed(line, number, destination, platform, arrivalSeconds):
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title2)
                        .foregroundStyle(RenfeTheme.confirmGreen)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("THIS IS YOUR TRAIN · PLATFORM \(platform)")
                            .font(.caption.bold())
                            .foregroundStyle(RenfeTheme.confirmGreen)
                        Text("Verified by platform BLE beacon")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    RenfeLineBadge(lineCode: line)
                }

                Text("Train #\(number) bound for **\(destination)** is arriving in **\(arrivalSeconds) s** on platform \(platform).")
                    .font(.subheadline)

                HStack(spacing: 10) {
                    Button(action: onBoardTrain) {
                        Label("Board train (Onboard)", systemImage: "tram.fill")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RenfeTheme.confirmGreen, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)
                    }
                    Button(action: onSimulateTrackChange) {
                        Label("Test track change", systemImage: "arrow.triangle.branch")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(RenfeTheme.warningAmber)
                    }
                }
            }
            .padding(14)
            .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(RenfeTheme.confirmGreen.opacity(0.55), lineWidth: 1.5)
            )

        case let .wrongTrainTrackChange(incomingLine, incomingDest, incomingPlatform, expectedLine, expectedDest, newPlatform, reason):
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .font(.title2)
                        .foregroundStyle(RenfeTheme.dangerRed)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("NOT YOUR TRAIN · TRACK CHANGE")
                            .font(.caption.bold())
                            .foregroundStyle(RenfeTheme.dangerRed)
                        Text("Platform \(incomingPlatform) BLE Beacon · Instant Alert")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    RenfeLineBadge(lineCode: incomingLine)
                }

                Text("The train entering Platform \(incomingPlatform) is **\(incomingLine) → \(incomingDest)**, not your \(expectedLine) (\(expectedDest)).")
                    .font(.subheadline)

                if let newPlatform {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.right.circle.fill")
                            .foregroundStyle(RenfeTheme.warningAmber)
                        Text("Your \(expectedLine) has been reassigned to **Platform \(newPlatform)**.")
                            .font(.subheadline.bold())
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RenfeTheme.warningAmber.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
                }

                Text(reason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(RenfeTheme.dangerRed.opacity(0.7), lineWidth: 2)
            )

        case let .wrongTrain(incomingLine, incomingDest, incomingPlatform, expectedLine, expectedDest):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(RenfeTheme.warningAmber)
                    Text("NOTICE · DIFFERENT TRAIN ON PLATFORM \(incomingPlatform)")
                        .font(.caption.bold())
                        .foregroundStyle(RenfeTheme.warningAmber)
                    Spacer()
                    RenfeLineBadge(lineCode: incomingLine)
                }
                Text("Arriving: **\(incomingLine) to \(incomingDest)**. Your selected train is **\(expectedLine) (\(expectedDest))**.")
                    .font(.subheadline)
            }
            .padding(14)
            .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(RenfeTheme.warningAmber.opacity(0.55), lineWidth: 1.5)
            )

        case let .informational(incomingLine, incomingDest, platform, arrivalSeconds):
            HStack(spacing: 10) {
                RenfeLineBadge(lineCode: incomingLine)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Platform \(platform) Beacon: \(incomingDest)")
                        .font(.subheadline.bold())
                    Text("Arriving in \(arrivalSeconds) s · Tap 'Track' on a train below")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(14)
            .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

private struct DepartureRowCard: View {
    let departure: Departure
    let isSelectedAsExpected: Bool
    let onSelect: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            RenfeLineBadge(lineCode: departure.lineCode, font: .subheadline.bold(), horizontalPadding: 10, verticalPadding: 6)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(departure.destination)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                    if departure.isBLEVerified {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.caption2)
                            .foregroundStyle(RenfeTheme.confirmGreen)
                    }
                }
                HStack(spacing: 8) {
                    Text("Train \(departure.trainNumber)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if departure.delayMinutes > 0 {
                        Text("+\(departure.delayMinutes) min")
                            .font(.caption2.bold())
                            .foregroundStyle(RenfeTheme.dangerRed)
                    } else {
                        Text(departure.status.displayLabel)
                            .font(.caption2)
                            .foregroundStyle(RenfeTheme.confirmGreen)
                    }
                    Text("· \(departure.source.badgeLabel)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(departure.minutesToArrival == 0 ? "Now" : "\(departure.minutesToArrival) min")
                    .font(.subheadline.bold().monospacedDigit())
                HStack(spacing: 4) {
                    Text("Platform \(departure.currentPlatform)")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            departure.platformChanged ? RenfeTheme.warningAmber.opacity(0.22) : Color.secondary.opacity(0.14),
                            in: Capsule()
                        )
                        .foregroundStyle(departure.platformChanged ? RenfeTheme.warningAmber : .primary)
                }
            }

            Button(action: onSelect) {
                Text(isSelectedAsExpected ? "Your train" : "Track")
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(isSelectedAsExpected ? RenfeTheme.renfePurple : Color.secondary.opacity(0.15), in: Capsule())
                    .foregroundStyle(isSelectedAsExpected ? .white : .primary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isSelectedAsExpected ? RenfeTheme.renfePurple.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
    }
}

private struct StationAlertsSection: View {
    let alerts: [StationAlert]
    let stationId: String

    private var relevantAlerts: [StationAlert] {
        let matched = alerts.filter { $0.stopIds.contains(stationId) }
        return matched.isEmpty ? Array(alerts.prefix(3)) : matched
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Service advisories (Renfe Open Data)")
                .font(.headline)

            if relevantAlerts.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(RenfeTheme.confirmGreen)
                    Text("No active incidents reported for this station.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
            } else {
                ForEach(relevantAlerts) { alert in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(alert.severity == .warning ? RenfeTheme.warningAmber : RenfeTheme.renfePurple)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(alert.title)
                                .font(.caption.bold())
                            Text(alert.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }
}

private struct StationPickerSheet: View {
    let selectedStationId: String
    let favoriteIds: [String]
    let onSelect: (Station) -> Void
    @State private var query: String = ""

    private var filtered: [Station] {
        guard !query.isEmpty else { return MadridCatalog.stations }
        return MadridCatalog.stations.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.id.contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { station in
                Button {
                    onSelect(station)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(station.name)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                if station.hasBLEBeacons {
                                    Text("BLE")
                                        .font(.system(size: 10, weight: .bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(RenfeTheme.confirmGreen.opacity(0.18), in: Capsule())
                                        .foregroundStyle(RenfeTheme.confirmGreen)
                                }
                            }
                            Text("ADIF \(station.id) · Lines: \(station.lineCodes.joined(separator: ", "))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if station.id == selectedStationId {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(RenfeTheme.renfePurple)
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Search station or ADIF code")
            .navigationTitle("Select station")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct RemoteControlStatusStrip: View {
    let connectedBeaconName: String?
    let liveActivityState: LiveActivityRunState
    @Binding var alwaysOnDisplayEnabled: Bool
    let hardwareSupportsAOD: Bool
    let onToggleLiveActivity: () -> Void
    let onTestNotification: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: connectedBeaconName != nil ? "antenna.radiowaves.left.and.right.circle.fill" : "dot.radiowaves.left.and.right")
                    .foregroundStyle(connectedBeaconName != nil ? RenfeTheme.confirmGreen : RenfeTheme.renfePurple)
                VStack(alignment: .leading, spacing: 1) {
                    Text(connectedBeaconName.map { "Mac BLE Controller: \($0)" } ?? "Scanning for Mac Web Controller (BLE)")
                        .font(.caption.bold())
                    Text(liveActivityState == .active ? "Dynamic Island & Always-On Live Activity ready" : "Tap Live Activity to show on Lock Screen")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            Toggle(isOn: $alwaysOnDisplayEnabled) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text("Always-On Display")
                            .font(.caption.bold())
                        Text(hardwareSupportsAOD ? "Auto: Pro" : "Auto: Off")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.15), in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                    Text(
                        alwaysOnDisplayEnabled
                            ? "Updates stay on Always-On Live Activity (skips duplicate alerts)"
                            : "Sends Lock Screen notifications to wake display"
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            .tint(RenfeTheme.renfePurple)

            HStack(spacing: 8) {
                Button(action: onToggleLiveActivity) {
                    Label(
                        liveActivityState == .active ? "Live Activity On" : "Start Live Activity",
                        systemImage: liveActivityState == .active ? "bolt.badge.checkmark.fill" : "play.circle.fill"
                    )
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        liveActivityState == .active ? RenfeTheme.confirmGreen.opacity(0.18) : RenfeTheme.renfePurple.opacity(0.16),
                        in: Capsule()
                    )
                    .foregroundStyle(liveActivityState == .active ? RenfeTheme.confirmGreen : RenfeTheme.renfePurple)
                }
                .buttonStyle(.plain)

                Button(action: onTestNotification) {
                    Label("Test Lock Alert", systemImage: "bell.badge.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.orange.opacity(0.16), in: Capsule())
                        .foregroundStyle(RenfeTheme.warningAmber)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(RenfeTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

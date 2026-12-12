import SwiftUI
import MapKit
import TrenLinkCore

struct NetworkMapView: View {
    @Environment(TrenLinkStore.self) private var store
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 40.432, longitude: -3.692),
            span: MKCoordinateSpan(latitudeDelta: 0.14, longitudeDelta: 0.14)
        )
    )
    @State private var selectedLineFilter: String = "All"
    @State private var inspectedStation: Station?
    @State private var inspectedTrain: LiveTrainMarker?

    private let filterOptions = ["All", "C-1", "C-2", "C-3", "C-4a", "C-5", "C-10"]

    private var visibleStations: [Station] {
        guard selectedLineFilter != "All" else { return MadridCatalog.stations }
        return MadridCatalog.stations.filter { $0.lineCodes.contains(selectedLineFilter) }
    }

    private var visibleTrains: [LiveTrainMarker] {
        guard selectedLineFilter != "All" else { return store.liveTrainMarkers }
        return store.liveTrainMarkers.filter { $0.lineCode.caseInsensitiveCompare(selectedLineFilter) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Map(position: $cameraPosition) {
                    ForEach(MadridCatalog.corridorSegments) { segment in
                        let coords = segment.stationIds.compactMap { id -> CLLocationCoordinate2D? in
                            guard let st = MadridCatalog.station(id: id) else { return nil }
                            return CLLocationCoordinate2D(latitude: st.latitude, longitude: st.longitude)
                        }
                        if coords.count >= 2 && (selectedLineFilter == "All" || segment.lineCode == selectedLineFilter) {
                            MapPolyline(coordinates: coords)
                                .stroke(
                                    Color(hex: segment.hexColor),
                                    style: StrokeStyle(
                                        lineWidth: 4.5,
                                        lineCap: .round,
                                        lineJoin: .round,
                                        dash: segment.isUnderground ? [7, 5] : []
                                    )
                                )
                        }
                    }

                    ForEach(visibleStations) { station in
                        Annotation(station.shortName, coordinate: CLLocationCoordinate2D(latitude: station.latitude, longitude: station.longitude)) {
                            Button {
                                inspectedTrain = nil
                                inspectedStation = station
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(station.hasBLEBeacons ? RenfeTheme.renfePurple : Color.gray)
                                        .frame(width: 24, height: 24)
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                    Image(systemName: station.hasBLEBeacons ? "dot.radiowaves.left.and.right" : "tram.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                    }

                    ForEach(visibleTrains) { train in
                        Annotation(train.lineCode, coordinate: CLLocationCoordinate2D(latitude: train.latitude, longitude: train.longitude)) {
                            Button {
                                inspectedStation = nil
                                inspectedTrain = train
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "tram.fill")
                                        .font(.system(size: 10))
                                    Text(train.lineCode)
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(Color(hex: MadridCatalog.line(for: train.lineCode).hexColor), in: Capsule())
                                .foregroundStyle(MadridCatalog.line(for: train.lineCode).usesDarkText ? .black : .white)
                                .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                                .shadow(radius: 2)
                            }
                        }
                    }
                }
                .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))

                VStack(spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filterOptions, id: \.self) { option in
                                let selected = selectedLineFilter == option
                                Button {
                                    selectedLineFilter = option
                                } label: {
                                    Text(option)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(selected ? RenfeTheme.renfePurple : Color(.systemBackground).opacity(0.92), in: Capsule())
                                        .foregroundStyle(selected ? .white : .primary)
                                        .shadow(color: .black.opacity(0.1), radius: 3)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    HStack(spacing: 12) {
                        Label("Dashed line = Tunnel without cellular (BLE active)", systemImage: "dot.radiowaves.left.and.right")
                        Spacer()
                        Text("\(store.liveTrainMarkers.count) trains")
                            .bold()
                    }
                    .font(.caption2)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
            }
            .overlay(alignment: .bottom) {
                if let station = inspectedStation {
                    StationMapCallout(station: station) {
                        store.selectStation(station)
                        inspectedStation = nil
                    } onClose: {
                        inspectedStation = nil
                    }
                    .padding(16)
                } else if let train = inspectedTrain {
                    TrainMapCallout(train: train) {
                        inspectedTrain = nil
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Madrid Commuter Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await store.refreshOpenData() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }
}

private struct StationMapCallout: View {
    let station: Station
    let onSetActive: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(station.name)
                    .font(.headline)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 6) {
                Text("ADIF \(station.id)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if station.hasBLEBeacons {
                    StatusPill(title: "BLE beacons active", systemImage: "dot.radiowaves.left.and.right", tint: RenfeTheme.confirmGreen)
                }
                if station.isUnderground {
                    StatusPill(title: "Underground", systemImage: "arrow.down.to.line", tint: .orange)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(station.lineCodes, id: \.self) { code in
                        RenfeLineBadge(lineCode: code)
                    }
                }
            }
            Button("View departures in Home", action: onSetActive)
                .buttonStyle(.borderedProminent)
                .tint(RenfeTheme.renfePurple)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(radius: 8)
    }
}

private struct TrainMapCallout: View {
    let train: LiveTrainMarker
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            RenfeLineBadge(lineCode: train.lineCode, font: .headline.bold())
            VStack(alignment: .leading, spacing: 2) {
                Text("Train #\(train.trainNumber)")
                    .font(.subheadline.bold())
                Text(train.statusText + (train.platform.map { " · Platform \($0)" } ?? ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Source: Renfe Open Data GTFS-RT")
                    .font(.caption2)
                    .foregroundStyle(RenfeTheme.renfePurple)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(radius: 8)
    }
}

import SwiftUI
import MapKit

/// Demand radar: aggregated estimate per zone (history, time of day, weather). Never a client address.
struct RadarView: View {
    @Environment(AppStore.self) private var store
    @State private var window: RadarWindow = .tonight
    @State private var selected: String?
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 48.862, longitude: 2.300),
        span: MKCoordinateSpan(latitudeDelta: 0.11, longitudeDelta: 0.11)))

    var body: some View {
        let demand = store.radarDemand(window)
        let positioned = store.currentPro?.positionedZone
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Moment", selection: $window) {
                        ForEach(RadarWindow.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: window)

                    Map(position: $camera, selection: $selected) {
                        ForEach(demand) { d in
                            MapCircle(center: d.zone.coordinate, radius: CLLocationDistance(500 + d.level * 9))
                                .foregroundStyle(color(d.level).opacity(0.28))
                                .stroke(color(d.level), lineWidth: 1.5)
                            Annotation(d.zone.name, coordinate: d.zone.coordinate) {
                                Text("\(d.level)")
                                    .font(.body(12, weight: .heavy))
                                    .foregroundStyle(Color.night)
                                    .padding(6)
                                    .background(color(d.level), in: .circle)
                                    .overlay {
                                        if positioned == d.zone.id {
                                            Circle().strokeBorder(Color.white, lineWidth: 2).padding(-4)
                                        }
                                    }
                            }
                            .tag(d.zone.id)
                        }
                    }
                    .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                    .frame(height: 320)
                    .clipShape(.rect(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(LinearGradient.signatureDiagonal.opacity(0.5), lineWidth: 1))

                    if let w = store.weatherSummary {
                        Label(w, systemImage: "cloud.rain.fill").font(.body(13, weight: .medium)).foregroundStyle(Color.neonCyan)
                    }

                    SectionTitle(text: "Zones chaudes", trailing: window.label)
                    ForEach(Array(demand.prefix(6))) { d in
                        zoneRow(d, positioned: positioned == d.zone.id)
                    }

                    Text("Estimation agrégée à partir de l'historique des réservations, de l'heure et de la météo. Aucune adresse client n'est affichée.")
                        .font(.body(12)).foregroundStyle(Color.inkMuted)
                }
                .padding(16)
            }
            .glozzScreen()
            .navigationTitle("RADAR")
            .onChange(of: selected) { _, z in
                guard let z, let zone = RadarZone.all.first(where: { $0.id == z }) else { return }
                withAnimation { camera = .region(MKCoordinateRegion(center: zone.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04))) }
            }
        }
    }

    private func color(_ level: Int) -> Color {
        level >= 65 ? .neonPink : level >= 40 ? .neonCyan : .inkMuted
    }

    private func zoneRow(_ d: AppStore.ZoneDemand, positioned: Bool) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(d.zone.name.uppercased()).font(.display(22)).foregroundStyle(Color.ink)
                Text("~\(d.expected) demande\(d.expected > 1 ? "s" : "") attendue\(d.expected > 1 ? "s" : "")")
                    .font(.body(13)).foregroundStyle(Color.inkMuted)
                GeometryReader { g in
                    Capsule().fill(Color.cardHigh).overlay(alignment: .leading) {
                        Capsule().fill(color(d.level)).frame(width: g.size.width * CGFloat(d.level) / 100)
                    }
                }
                .frame(height: 5)
            }
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                withAnimation(.snappy) { store.positionPro(in: positioned ? nil : d.zone.id) }
            } label: {
                Text(positioned ? "Positionné" : "M'y placer")
                    .font(.body(13, weight: .bold))
                    .foregroundStyle(positioned ? Color.night : Color.neonCyan)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(positioned ? AnyShapeStyle(LinearGradient.signature) : AnyShapeStyle(Color.neonCyan.opacity(0.12)), in: .capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .neonCard(radius: 16, strong: positioned)
    }
}

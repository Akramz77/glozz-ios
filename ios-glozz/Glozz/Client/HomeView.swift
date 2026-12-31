import SwiftUI

/// Circular Glow Score dial (cyan → pink), score in the middle.
struct GlowRing: View {
    let score: Int
    var size: CGFloat = 120
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.08), lineWidth: size * 0.09)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(AngularGradient(colors: [.neonCyan, .neonPink, .neonCyan], center: .center),
                        style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: .neonCyan.opacity(0.5), radius: 8)
            VStack(spacing: -2) {
                Text("\(score)").font(.display(size * 0.36)).foregroundStyle(Color.ink).neonGlow(.neonCyan)
                    .contentTransition(.numericText())
                Text("GLOW").font(.body(size * 0.1, weight: .heavy)).foregroundStyle(Color.inkMuted).tracking(2)
            }
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.spring(duration: 1.1)) { shown = Double(score) / 100 } }
        .onChange(of: score) { _, v in withAnimation(.spring(duration: 0.8)) { shown = Double(v) / 100 } }
    }

    static func label(_ s: Int) -> String {
        switch s {
        case 85...: "Éclatante"
        case 65..<85: "Correcte"
        case 40..<65: "À rafraîchir"
        default: "Urgence lavage"
        }
    }
}

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @State private var path = NavigationPath()
    @State private var scanVehicle: Vehicle?

    private let quickIDs = ["lavage-ext", "lavage-complet", "polish"]

    private func baseRequest(_ v: Vehicle?, services: [String] = ["lavage-ext"], asap: Bool = false) -> BookingRequest {
        var r = BookingRequest()
        r.serviceIDs = services
        if let c = store.currentClient {
            let v = v ?? c.vehicles.first
            r.vehicleName = v?.name ?? ""
            r.plate = v?.plate ?? ""
            r.size = v?.size ?? .compacte
            r.address = c.address
            r.parking = c.defaultParking ?? .parking
        }
        r.asap = asap
        r.date = asap ? Date() : (Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: Date().addingTimeInterval(86400)) ?? Date())
        return r
    }

    private var activeBooking: Booking? {
        store.bookings(forClient: store.currentClientID).filter { $0.status.isActive }.sorted { $0.date < $1.date }.first
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if let a = store.announcements(for: .clients).first { AnnouncementCard(announcement: a) }
                    if let c = store.currentClient {
                        if c.vehicles.isEmpty {
                            EmptyStateView(icon: "car.fill", title: "Ajoutez votre voiture",
                                           message: "Depuis Profil › Mon garage, pour suivre son Glow Score.")
                        } else {
                            ScrollView(.horizontal) {
                                LazyHStack(spacing: 12) {
                                    ForEach(c.vehicles) { glowCard($0).containerRelativeFrame(.horizontal) { w, _ in c.vehicles.count > 1 ? w - 48 : w - 32 } }
                                }
                                .scrollTargetLayout()
                            }
                            .scrollTargetBehavior(.viewAligned)
                            .contentMargins(.horizontal, 16)
                            .scrollIndicators(.hidden)
                            .padding(.horizontal, -16)
                        }
                    }
                    if let b = activeBooking { activeCard(b) }
                    quickServices
                    loyaltyLine
                }
                .padding(16)
                .padding(.bottom, 20)
            }
            .glozzScreen()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .client) }
            .clientRoutes()
            .sheet(item: $scanVehicle) { v in
                ScanView(initialVehicleID: v.id) { req in
                    path.append(ClientRoute.request(req))
                }
            }
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            GlozzWordmark(size: 26)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Bonjour").font(.body(20, weight: .semibold)).foregroundStyle(Color.ink)
                Text(store.currentClient?.name.split(separator: " ").first.map(String.init) ?? "")
                    .font(.script(30)).foregroundStyle(Color.neonPink)
            }
        }
    }

    private func glowCard(_ v: Vehicle) -> some View {
        let s = store.glowScore(v)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                GlowRing(score: s, size: 112)
                VStack(alignment: .leading, spacing: 6) {
                    Text(v.name.uppercased()).font(.displaySmall(20)).foregroundStyle(Color.ink).lineLimit(1)
                    Text(GlowRing.label(s)).font(.script(24)).foregroundStyle(Color.neonPink)
                    Text(v.lastScanSummary ?? "Scannez votre voiture pour un diagnostic précis.")
                        .font(.body(13)).foregroundStyle(Color.inkMuted).lineLimit(3)
                }
            }
            HStack(spacing: 10) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    scanVehicle = v
                } label: {
                    Label("Scanner", systemImage: "viewfinder").font(.body(15, weight: .bold))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Color.cardHigh, in: .capsule).foregroundStyle(Color.ink)
                }
                NavigationLink(value: ClientRoute.request(baseRequest(v))) {
                    Text("Réserver").font(.body(15, weight: .heavy)).frame(maxWidth: .infinity)
                }
                .buttonStyle(GradientButtonStyle())
            }
        }
        .padding(16)
        .neonCard(radius: 22, strong: true)
    }

    private func activeCard(_ b: Booking) -> some View {
        NavigationLink(value: b.id) {
            HStack(spacing: 12) {
                Image(systemName: "car.side.fill").font(.system(size: 22)).foregroundStyle(Color.night)
                    .frame(width: 46, height: 46).background(LinearGradient.signatureDiagonal, in: .circle)
                VStack(alignment: .leading, spacing: 3) {
                    Text("RÉSERVATION EN COURS").font(.body(11, weight: .heavy)).foregroundStyle(Color.neonCyan).tracking(1)
                    Text(store.pro(b.proID)?.name ?? "Votre pro").font(.body(16, weight: .bold)).foregroundStyle(Color.ink)
                    Text("\(b.date.frDay) · \(b.date.frTime)").font(.body(13)).foregroundStyle(Color.inkMuted)
                }
                Spacer()
                StatusBadge(status: b.status)
            }
            .padding(14)
            .neonCard(radius: 18)
        }
        .buttonStyle(.plain)
    }

    private var quickServices: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Prestations", trailing: nil)
            VStack(spacing: 0) {
                let items = quickIDs.compactMap { store.service($0) }
                ForEach(Array(items.enumerated()), id: \.element.id) { i, s in
                    NavigationLink(value: ClientRoute.request(baseRequest(nil, services: [s.id]))) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.body(16, weight: .bold)).foregroundStyle(Color.ink)
                                Text(s.durationLabel).font(.body(13)).foregroundStyle(Color.inkMuted)
                            }
                            Spacer()
                            Text("dès \(store.minPrice(for: s).euros)").font(.body(14, weight: .heavy)).foregroundStyle(Color.neonCyan)
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.inkMuted)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 13)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if i < items.count - 1 { Divider().overlay(Color.white.opacity(0.06)).padding(.leading, 14) }
                }
            }
            .neonCard(radius: 18)
        }
    }

    private var loyaltyLine: some View {
        let pts = store.points(store.currentClient)
        let tier = GlowTier.tier(for: pts)
        return NavigationLink { LoyaltyView() } label: {
            HStack(spacing: 10) {
                Image(systemName: tier.icon).foregroundStyle(Color.neonPink)
                Text("Glow \(tier.label) · \(pts) pts").font(.body(14, weight: .semibold)).foregroundStyle(Color.ink)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.inkMuted)
            }
            .padding(.horizontal, 4)
        }
        .buttonStyle(.plain)
    }
}

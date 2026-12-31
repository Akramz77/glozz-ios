import SwiftUI
import MapKit

struct ServiceProsView: View {
    @Environment(AppStore.self) private var store
    let request: BookingRequest
    @State private var selectedPro: ProProfile?
    @State private var sort: SortMode = .relevance
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 48.862, longitude: 2.335),
        span: MKCoordinateSpan(latitudeDelta: 0.09, longitudeDelta: 0.13)))

    enum SortMode: String, CaseIterable { case relevance = "Pertinence", price = "Prix", rating = "Note" }

    private func price(_ p: ProProfile) -> Double { p.total(for: request.serviceIDs, size: request.size) }

    /// Sponsored pros always stay first, whatever the sort.
    private var pros: [ProProfile] {
        let list = store.matchingPros(for: request)
        let sponsored = list.filter(\.sponsored)
        let others = list.filter { !$0.sponsored }
        switch sort {
        case .relevance: return list
        case .price: return sponsored + others.sorted { price($0) < price($1) }
        case .rating: return sponsored + others.sorted { $0.rating > $1.rating }
        }
    }

    private var title: String {
        let names = request.serviceIDs.compactMap { store.service($0)?.name }
        return names.count == 1 ? names[0] : "\(names.count) prestations"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                map
                VStack(alignment: .leading, spacing: 16) {
                    requestHeader
                    Picker("Trier par", selection: $sort) {
                        ForEach(SortMode.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)

                    SectionTitle(text: "Pros disponibles", trailing: "\(pros.count) résultats")
                    if pros.isEmpty {
                        EmptyStateView(icon: "person.slash", title: "Aucun pro disponible",
                                       message: request.asap
                                       ? "Personne n'est disponible immédiatement. Choisissez une date et une heure."
                                       : "Essayez un autre créneau, « Peu importe » pour le lieu, ou moins de prestations.")
                    }
                    ForEach(pros) { pro in
                        NavigationLink(value: ClientRoute.pro(pro.id, request)) {
                            ProRow(pro: pro, price: price(pro), highlighted: selectedPro?.id == pro.id)
                        }
                        .buttonStyle(PressableStyle())
                        .simultaneousGesture(TapGesture().onEnded { UIImpactFeedbackGenerator(style: .light).impactOccurred() })
                    }
                    Text("Les pros Sponsorisés apparaissent en premier. Ensuite : pertinence, note et distance. Refuser une mission ne pénalise jamais un pro.")
                        .font(.body(12)).foregroundStyle(Color.inkMuted)
                }
                .padding(16)
            }
        }
        .ignoresSafeArea(edges: .top)
        .glozzScreen()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private var map: some View {
        Map(position: $camera) {
            Annotation("Vous", coordinate: SeedData.clientHome) {
                Circle().fill(Color.neonCyan).frame(width: 16, height: 16)
                    .overlay(Circle().stroke(.white, lineWidth: 3))
                    .shadow(color: .neonCyan, radius: 10)
            }
            ForEach(pros) { pro in
                Annotation(pro.name, coordinate: pro.coordinate) {
                    Button {
                        withAnimation(.snappy) { selectedPro = pro }
                    } label: {
                        VStack(spacing: 2) {
                            Text(price(pro).euros)
                                .font(.body(13, weight: .heavy))
                                .foregroundStyle(Color.night)
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(selectedPro?.id == pro.id ? Color.neonPink : Color.white, in: .capsule)
                                .shadow(color: .neonPink.opacity(0.6), radius: 6)
                            Image(systemName: "triangle.fill").font(.system(size: 7)).rotationEffect(.degrees(180))
                                .foregroundStyle(selectedPro?.id == pro.id ? Color.neonPink : Color.white)
                                .offset(y: -4)
                        }
                    }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
        .frame(height: 330)
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [.clear, .night], startPoint: .top, endPoint: .bottom).frame(height: 40).allowsHitTesting(false)
        }
    }

    private var requestHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(.display(30)).foregroundStyle(Color.ink).neonGlow()
            FlowChips(items: [
                request.location.label,
                request.asap ? "Au plus vite" : "\(request.date.frShort) · \(request.date.frTime)",
                request.size.label,
                request.condition == .normal ? "État normal" : "Plus sale",
            ] + (request.location != .atelier && request.parking == .rue ? ["Sans eau"] : []))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .neonCard()
    }
}

struct FlowChips: View {
    let items: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chipViews }
            VStack(alignment: .leading, spacing: 6) { chipViews }
        }
    }
    @ViewBuilder private var chipViews: some View {
        ForEach(items, id: \.self) { item in
            Label(item, systemImage: "checkmark")
                .font(.body(13, weight: .medium))
                .foregroundStyle(Color.ink)
                .labelStyle(CompactLabelStyle())
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Color.neonCyan.opacity(0.1), in: .capsule)
        }
    }
}

struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(Color.neonCyan).font(.system(size: 10, weight: .bold))
            configuration.title
        }
    }
}

struct ProAvatar: View {
    let pro: ProProfile
    var size: CGFloat = 56
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26)
            .fill(Color.cardHigh)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: pro.symbol)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(LinearGradient.signatureDiagonal)
            }
            .overlay(RoundedRectangle(cornerRadius: size * 0.26).strokeBorder(LinearGradient.signatureDiagonal.opacity(0.5), lineWidth: 1))
    }
}

struct ProRow: View {
    let pro: ProProfile
    let price: Double
    var highlighted: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            ProAvatar(pro: pro)
            VStack(alignment: .leading, spacing: 4) {
                if pro.sponsored {
                    Text("Sponsorisé").font(.body(11, weight: .bold)).foregroundStyle(Color.neonPink)
                }
                Text(pro.name).font(.body(17, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                RatingsLine(pro: pro)
                HStack(spacing: 6) {
                    Text(pro.mode.label).foregroundStyle(Color.neonCyan)
                    Text("·").foregroundStyle(Color.inkMuted)
                    Text(String(format: "%.1f km", pro.distanceKm(from: SeedData.clientHome)).replacingOccurrences(of: ".", with: ","))
                        .foregroundStyle(Color.inkMuted)
                    if pro.availableNow {
                        Circle().fill(Color.success).frame(width: 6, height: 6)
                    }
                }
                .font(.body(13, weight: .medium))
            }
            Spacer(minLength: 4)
            PriceTag(amount: price, size: 16)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.inkMuted)
        }
        .padding(12)
        .neonCard(strong: highlighted)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Voir la fiche de ce professionnel")
    }
}

/// Glozz rating and Google rating, always shown separately.
struct RatingsLine: View {
    let pro: ProProfile
    private func fmt(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                Image(systemName: "star.fill").foregroundStyle(Color.neonPink).font(.system(size: 11))
                if pro.reviewCount > 0 {
                    Text(fmt(pro.rating)).font(.body(14, weight: .bold)).foregroundStyle(Color.ink)
                    Text("Glozz (\(pro.reviewCount))").font(.body(12)).foregroundStyle(Color.inkMuted)
                } else {
                    Text("Nouveau").font(.body(13, weight: .semibold)).foregroundStyle(Color.ink)
                }
            }
            if pro.googleReviewCount > 0 {
                HStack(spacing: 3) {
                    Text("G").font(.system(size: 11, weight: .black)).foregroundStyle(Color.neonCyan)
                    Text(fmt(pro.googleRating)).font(.body(14, weight: .bold)).foregroundStyle(Color.ink)
                    Text("Google (\(pro.googleReviewCount))").font(.body(12)).foregroundStyle(Color.inkMuted)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }
}

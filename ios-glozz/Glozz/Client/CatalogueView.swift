import SwiftUI

enum ClientRoute: Hashable {
    case request(BookingRequest)
    case pros(BookingRequest)
    case pro(String, BookingRequest)
}

extension View {
    func clientRoutes() -> some View {
        navigationDestination(for: ClientRoute.self) { route in
            switch route {
            case .request(let r): RequestFlowView(initial: r)
            case .pros(let r): ServiceProsView(request: r)
            case .pro(let id, let r): ProDetailView(proID: id, request: r)
            }
        }
    }
}

struct CatalogueView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var category: ServiceCategory? = nil

    private func request(for s: ServiceItem) -> ClientRoute {
        var r = BookingRequest()
        r.serviceIDs = [s.id]
        if let c = store.currentClient, let v = c.vehicles.first {
            r.vehicleName = v.name
            r.plate = v.plate
            r.size = v.size
            r.address = c.address
        }
        r.location = s.atelierAdvised ? .atelier : .any
        r.date = Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: Date().addingTimeInterval(86400)) ?? Date()
        return .request(r)
    }

    private var filtered: [ServiceItem] {
        store.services.filter { s in
            (category == nil || s.category == category) &&
            (query.isEmpty || s.name.localizedStandardContains(query) || s.summary.localizedStandardContains(query) || s.category.label.localizedStandardContains(query))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    hero
                    searchField.padding(.horizontal, 16).padding(.top, -36)
                    chips
                    grid.padding(.horizontal, 16)
                    proCount.padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
            .ignoresSafeArea(edges: .top)
            .glozzScreen()
            .toolbar(.hidden, for: .navigationBar)
            .clientRoutes()
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            Image("hero_car")
                .resizable()
                .scaledToFill()
                .frame(height: 400)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay {
                    LinearGradient(colors: [.night.opacity(0.2), .night.opacity(0.5), .night], startPoint: .top, endPoint: .bottom)
                }
                .overlay {
                    LinearGradient(colors: [.night.opacity(0.85), .clear], startPoint: .leading, endPoint: .center)
                }
            VStack(alignment: .leading, spacing: 4) {
                GlozzWordmark(size: 30)
                    .padding(.bottom, 10)
                VStack(alignment: .leading, spacing: -10) {
                    Text("PRESTATIONS")
                    Text("AUTO")
                }
                .font(.display(54))
                .foregroundStyle(Color.ink)
                .neonGlow()
                Text("qui brille")
                    .font(.script(36))
                    .foregroundStyle(Color.neonPink)
                    .neonGlow(.neonPink)
                    .rotationEffect(.degrees(-4))
                    .padding(.leading, 6)
                    .padding(.top, -14)
                Text("Lavage, detailing et protection,\nà domicile ou en atelier.")
                    .font(.body(16, weight: .medium))
                    .foregroundStyle(Color.inkMuted)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 52)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.neonCyan)
            TextField("", text: $query, prompt: Text("Que souhaitez-vous pour votre voiture ?").foregroundStyle(Color.inkMuted))
                .font(.body(16, weight: .medium))
                .foregroundStyle(Color.ink)
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.inkMuted) }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
        .background(.ultraThinMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(LinearGradient.signature.opacity(0.6), lineWidth: 1))
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Button { withAnimation(.snappy) { category = nil } } label: { ChipView(label: "Tout", selected: category == nil) }
                ForEach(ServiceCategory.allCases) { c in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(.snappy) { category = category == c ? nil : c }
                    } label: { ChipView(label: c.label, selected: category == c) }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .buttonStyle(.plain)
    }

    private var grid: some View {
        Group {
            if filtered.isEmpty {
                EmptyStateView(icon: "magnifyingglass", title: "Aucune prestation", message: "Essayez « lavage », « céramique » ou « intérieur ».")
                    .frame(minHeight: 240)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(ServiceCategory.allCases) { cat in
                        let items = filtered.filter { $0.category == cat }
                        if !items.isEmpty {
                            SectionTitle(text: cat.label, trailing: "\(items.count) prestations")
                                .padding(.top, 6)
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                ForEach(items) { service in
                                    NavigationLink(value: request(for: service)) {
                                        ServiceTile(service: service, fromPrice: store.minPrice(for: service))
                                    }
                                    .buttonStyle(PressableStyle())
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var proCount: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.neonCyan)
            Text("\(store.activePros.count) professionnels vérifiés à Paris")
                .font(.body(14, weight: .medium))
                .foregroundStyle(Color.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}

struct ServiceTile: View {
    let service: ServiceItem
    let fromPrice: Double

    var body: some View {
        Color.card
            .aspectRatio(0.78, contentMode: .fit)
            .overlay {
                Image(service.image)
                    .resizable()
                    .scaledToFill()
                    .allowsHitTesting(false)
            }
            .overlay {
                LinearGradient(colors: [.clear, .night.opacity(0.35), .night.opacity(0.95)], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .topLeading) {
                if service.atelierAdvised {
                    Label("Conseillé en atelier", systemImage: "building.2.fill")
                        .font(.body(11, weight: .bold))
                        .foregroundStyle(Color.night)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Color.neonCyan, in: .capsule)
                        .padding(10)
                }
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(service.name)
                        .font(.body(17, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    PriceTag(amount: fromPrice, prefix: "dès", size: 15)
                }
                .padding(12)
            }
            .clipShape(.rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(LinearGradient.signatureDiagonal.opacity(0.4), lineWidth: 1))
            .contentShape(.rect(cornerRadius: 18))
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

import SwiftUI

/// Steps 1–3 of the booking journey: where, when, what.
struct RequestFlowView: View {
    @Environment(AppStore.self) private var store
    @State private var r: BookingRequest
    @State private var vehicleID: String?

    init(initial: BookingRequest) {
        _r = State(initialValue: initial)
    }

    private var client: ClientProfile? { store.currentClient }
    private var selected: [ServiceItem] { r.serviceIDs.compactMap(store.service) }
    private var atelierAdvised: [ServiceItem] { selected.filter(\.atelierAdvised) }
    private var visitsHome: Bool { r.location != .atelier }
    private var photosRequired: Bool { r.condition != .normal || (client?.sanctionLevel ?? 0) >= 2 }
    private var minDate: Date { Date().addingTimeInterval(2 * 3600) }

    private var missing: String? {
        if r.serviceIDs.isEmpty { return "Choisissez au moins une prestation" }
        if r.vehicleName.trimmingCharacters(in: .whitespaces).isEmpty { return "Indiquez votre véhicule" }
        if visitsHome && r.address.trimmingCharacters(in: .whitespaces).isEmpty { return "Indiquez l'adresse" }
        if photosRequired && r.photos.isEmpty { return "Ajoutez au moins une photo du véhicule" }
        if !r.asap && r.date < minDate { return "Choisissez un créneau dans au moins 2 h" }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                whereStep
                whenStep
                whatStep
                vehicleStep
                if visitsHome { parkingStep }
                conditionStep
            }
            .padding(16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .glozzScreen()
        .navigationTitle("Votre demande")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) { footer }
        .onAppear {
            if vehicleID == nil { vehicleID = client?.vehicles.first { $0.name == r.vehicleName }?.id }
        }
    }

    // MARK: Steps

    private func stepHeader(_ n: Int, _ title: String, _ subtitle: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(n)")
                .font(.display(22))
                .foregroundStyle(Color.night)
                .frame(width: 30, height: 30)
                .background(LinearGradient.signatureDiagonal, in: .circle)
            VStack(alignment: .leading, spacing: 1) {
                Text(title.uppercased()).font(.display(24)).foregroundStyle(Color.ink)
                if let subtitle { Text(subtitle).font(.body(13)).foregroundStyle(Color.inkMuted) }
            }
        }
    }

    private var whereStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepHeader(1, "Où ?")
            HStack(spacing: 8) {
                ForEach(LocationChoice.allCases) { loc in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(.snappy) { r.location = loc }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: loc.icon).font(.system(size: 20, weight: .semibold))
                            Text(loc.label).font(.body(13, weight: .bold))
                        }
                        .foregroundStyle(r.location == loc ? Color.night : Color.ink)
                        .frame(maxWidth: .infinity, minHeight: 72)
                        .background {
                            if r.location == loc { RoundedRectangle(cornerRadius: 14).fill(LinearGradient.signatureDiagonal) }
                            else { RoundedRectangle(cornerRadius: 14).fill(Color.card) }
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            if !atelierAdvised.isEmpty {
                Label("\(atelierAdvised.map(\.name).joined(separator: " et ")) : conseillé en atelier (lumière, poussière, temps de séchage).",
                      systemImage: "building.2.fill")
                    .font(.body(13, weight: .medium))
                    .foregroundStyle(Color.neonCyan)
            }
            if visitsHome {
                HStack(spacing: 10) {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(Color.neonCyan)
                    TextField("Adresse d'intervention", text: $r.address)
                        .font(.body(16, weight: .medium))
                        .textContentType(.fullStreetAddress)
                }
                .padding(14)
                .neonCard()
            }
        }
    }

    private var whenStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepHeader(2, "Quand ?")
            HStack(spacing: 8) {
                Button { withAnimation(.snappy) { r.asap = true } } label: {
                    ChipView(label: "Au plus vite", selected: r.asap).frame(maxWidth: .infinity)
                }
                Button { withAnimation(.snappy) { r.asap = false } } label: {
                    ChipView(label: "Date et heure", selected: !r.asap).frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.plain)
            if r.asap {
                Label("Seuls les pros « dispo maintenant » vous sont proposés.", systemImage: "bolt.fill")
                    .font(.body(13, weight: .medium)).foregroundStyle(Color.inkMuted)
            } else {
                DatePicker("Créneau", selection: $r.date,
                           in: minDate...(Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()))
                    .font(.body(16, weight: .semibold))
                    .environment(\.locale, Locale(identifier: "fr_FR"))
                    .padding(14)
                    .neonCard()
            }
        }
    }

    private var whatStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepHeader(3, "Quoi ?", "Combinez plusieurs prestations")
            ForEach(ServiceCategory.allCases) { cat in
                Text(cat.label).font(.body(13, weight: .bold)).foregroundStyle(Color.inkMuted)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(store.services(in: cat)) { s in
                            let on = r.serviceIDs.contains(s.id)
                            Button {
                                UISelectionFeedbackGenerator().selectionChanged()
                                withAnimation(.snappy) {
                                    if on { r.serviceIDs.removeAll { $0 == s.id } } else { r.serviceIDs.append(s.id) }
                                }
                            } label: { ChipView(label: s.name, selected: on) }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .buttonStyle(.plain)
            }
        }
    }

    private var vehicleStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("VÉHICULE").font(.display(22)).foregroundStyle(Color.ink)
            if let vehicles = client?.vehicles, !vehicles.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(vehicles) { v in
                            Button {
                                vehicleID = v.id
                                r.vehicleName = v.name
                                r.plate = v.plate
                                r.size = v.size
                            } label: { ChipView(label: v.name, selected: vehicleID == v.id) }
                        }
                        Button {
                            vehicleID = nil
                            r.vehicleName = ""
                            r.plate = ""
                        } label: { ChipView(label: "+ Autre", selected: vehicleID == nil) }
                    }
                }
                .scrollIndicators(.hidden)
                .buttonStyle(.plain)
            }
            if vehicleID == nil {
                VStack(spacing: 0) {
                    TextField("Modèle (ex. Clio grise)", text: $r.vehicleName).padding(14)
                    Divider().overlay(Color.white.opacity(0.08))
                    TextField("Immatriculation", text: $r.plate).textInputAutocapitalization(.characters).padding(14)
                }
                .font(.body(16, weight: .medium))
                .neonCard()
            }
            Text("Taille du véhicule · fixe le prix").font(.body(13, weight: .bold)).foregroundStyle(Color.inkMuted)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(VehicleSize.allCases) { s in
                        Button { withAnimation(.snappy) { r.size = s } } label: {
                            ChipView(label: s.label, selected: r.size == s)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .buttonStyle(.plain)
        }
    }

    private var parkingStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("STATIONNEMENT").font(.display(22)).foregroundStyle(Color.ink)
            Picker("Stationnement", selection: $r.parking) {
                ForEach(ParkingSpot.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            if r.parking == .rue {
                Label("Lavage à l'eau interdit dans la rue : seuls les pros qui lavent sans eau vous seront proposés.", systemImage: "drop.triangle")
                    .font(.body(13, weight: .medium)).foregroundStyle(Color.warning)
            }
        }
    }

    private var conditionStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ÉTAT DU VÉHICULE").font(.display(22)).foregroundStyle(Color.ink)
            VStack(spacing: 0) {
                ForEach(VehicleCondition.allCases) { c in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(.snappy) { r.condition = c }
                    } label: {
                        HStack {
                            Text(c.label).font(.body(16, weight: .medium)).foregroundStyle(Color.ink)
                            Spacer()
                            Image(systemName: r.condition == c ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(r.condition == c ? Color.neonCyan : Color.inkMuted)
                        }
                        .padding(14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if c != VehicleCondition.allCases.last { Divider().overlay(Color.white.opacity(0.06)) }
                }
            }
            .neonCard()
            if photosRequired {
                Text(r.condition != .normal
                     ? "Photos obligatoires : elles permettent au pro d'estimer le travail et évitent les mauvaises surprises."
                     : "Photos obligatoires sur votre compte suite à un signalement.")
                    .font(.body(13, weight: .medium)).foregroundStyle(Color.warning)
            } else {
                Text("Photos facultatives.").font(.body(13)).foregroundStyle(Color.inkMuted)
            }
            PhotoGrid(photos: r.photos) { r.photos += $0 }
        }
    }

    private var footer: some View {
        let count = store.matchingPros(for: r).count
        return VStack(spacing: 6) {
            if let missing {
                Text(missing).font(.body(13, weight: .semibold)).foregroundStyle(Color.inkMuted)
            }
            NavigationLink(value: ClientRoute.pros(r)) {
                Text(missing == nil ? "Voir les pros disponibles (\(count))" : "Voir les pros disponibles")
            }
            .buttonStyle(GradientButtonStyle(enabled: missing == nil))
            .disabled(missing != nil)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.ultraThinMaterial)
    }
}

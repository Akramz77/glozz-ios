import SwiftUI

// MARK: - Pros

struct AdminProsView: View {
    @Environment(AppStore.self) private var store
    @State private var filter: ProStatus = .active
    @State private var query = ""
    @State private var confirmReset = false
    @State private var suspendID: String?

    private var list: [ProProfile] {
        store.pros.filter { $0.status == filter && (query.isEmpty || $0.name.localizedStandardContains(query) || $0.district.localizedStandardContains(query)) }
            .sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Statut", selection: $filter) {
                        Text("Actifs (\(store.pros.filter { $0.status == .active }.count))").tag(ProStatus.active)
                        Text("En attente (\(store.pendingPros.count))").tag(ProStatus.pending)
                        Text("Suspendus").tag(ProStatus.suspended)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                if list.isEmpty {
                    EmptyStateView(icon: "person.crop.circle.badge.questionmark", title: "Aucun pro", message: "Aucun professionnel dans cette catégorie.")
                        .listRowBackground(Color.clear)
                }
                ForEach(list) { pro in
                    NavigationLink(value: pro) {
                        HStack(spacing: 12) {
                            ProAvatar(pro: pro, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(pro.name).font(.body(16, weight: .bold))
                                    if pro.sponsored { Image(systemName: "megaphone.fill").font(.system(size: 11)).foregroundStyle(Color.neonPink) }
                                    if !pro.dac7Complete || !pro.rcProValid { Image(systemName: "exclamationmark.shield.fill").font(.system(size: 11)).foregroundStyle(Color.warning) }
                                }
                                Text("\(pro.district) · \(pro.activity)").font(.body(13)).foregroundStyle(Color.inkMuted)
                            }
                            Spacer()
                            if pro.reviewCount > 0 {
                                Label(String(format: "%.1f", pro.rating), systemImage: "star.fill")
                                    .font(.body(13, weight: .bold)).foregroundStyle(Color.neonPink)
                            }
                        }
                    }
                    .listRowBackground(Color.card)
                    .swipeActions {
                        if pro.status == .pending {
                            Button("Valider") { store.setProStatus(pro.id, .active) }.tint(.success)
                        } else if pro.status == .active {
                            Button("Suspendre") { suspendID = pro.id }.tint(.danger)
                        } else {
                            Button("Réactiver") { store.setProStatus(pro.id, .active) }.tint(.success)
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Nom ou arrondissement")
            .glozzScreen()
            .navigationTitle("PROS")
            .sheet(item: Binding(get: { suspendID.map(IdentifiedString.init) }, set: { suspendID = $0?.id })) { SuspendProSheet(proID: $0.id) }
            .toolbar { AdminSpaceMenu(confirmReset: $confirmReset) }
            .confirmationDialog("Réinitialiser la démo ?", isPresented: $confirmReset) {
                Button("Réinitialiser", role: .destructive) { store.resetDemo() }
            }
            .navigationDestination(for: ProProfile.self) { AdminProDetailView(proID: $0.id) }
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .admin) }
        }
    }
}

struct AdminProDetailView: View {
    @Environment(AppStore.self) private var store
    let proID: String
    @State private var showSuspend = false

    var body: some View {
        if let pro = store.pro(proID) {
            let bookings = store.bookings(forPro: pro.id)
            let done = bookings.filter { $0.status == .done }
            let volume = done.reduce(0) { $0 + $1.gross }
            let fees = done.reduce(0) { $0 + store.commission(of: $1) }
            List {
                Section {
                    HStack(spacing: 14) {
                        ProAvatar(pro: pro, size: 60)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(pro.name).font(.body(19, weight: .bold))
                            Text(pro.bio).font(.body(14)).foregroundStyle(Color.inkMuted)
                            Text(pro.status.label).font(.body(12, weight: .bold)).foregroundStyle(pro.status.color)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Color.card)

                Section {
                    HStack(spacing: 10) {
                        MetricTile(icon: "checkmark.circle", value: "\(done.count)", label: "missions")
                        MetricTile(icon: "eurosign", value: volume.rounded().euros, label: "volume")
                        MetricTile(icon: "percent", value: fees.rounded().euros, label: "commission")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Dossier") {
                    LabeledContent("Gérant", value: pro.manager)
                    LabeledContent("SIRET", value: pro.siret)
                    LabeledContent("Activité", value: pro.activity)
                    LabeledContent("Zone", value: "\(pro.city) \(pro.district)")
                    LabeledContent("Intervention", value: pro.mode.label)
                    LabeledContent("Inscrit le", value: pro.joinedAt.frShort)
                    LabeledContent("Prestations", value: "\(pro.serviceIDs.count)")
                    LabeledContent("Lavage sans eau", value: pro.waterless ? "Oui" : "Non")
                    LabeledContent("Annulation", value: pro.policy.label)
                }
                .font(.body(15))
                .listRowBackground(Color.card)

                Section("Conformité") {
                    LabeledContent("RC Pro", value: pro.rcProValid ? "\(pro.rcProInsurer) · \(pro.rcProValidUntil?.frShort ?? "")" : "Expirée ou manquante")
                        .foregroundStyle(pro.rcProValid ? Color.ink : Color.danger)
                    LabeledContent("DAC7", value: pro.dac7Complete ? "Complet" : "Incomplet")
                        .foregroundStyle(pro.dac7Complete ? Color.ink : Color.warning)
                    Toggle("Mis en avant (\(store.sponsorshipPrice.euros)/mois)", isOn: Binding(get: { pro.sponsored }, set: { store.setSponsored(pro.id, $0) }))
                        .tint(.neonPink)
                }
                .font(.body(15))
                .listRowBackground(Color.card)

                if pro.status == .suspended {
                    Section("Suspension") {
                        LabeledContent("Depuis", value: pro.suspensionDate?.frShort ?? "—")
                        Text("Motif : \(pro.suspensionReason ?? "—")")
                        if let c = pro.contestation { Text("Contestation : « \(c) »").foregroundStyle(Color.warning) }
                    }
                    .font(.body(15))
                    .listRowBackground(Color.card)
                }

                Section("Contact") {
                    if !pro.phone.isEmpty, let url = URL(string: "tel:\(pro.phone.filter(\.isNumber))") {
                        Link(destination: url) { Label(pro.phone, systemImage: "phone.fill") }
                    }
                    if !pro.email.isEmpty, let url = URL(string: "mailto:\(pro.email)") {
                        Link(destination: url) { Label(pro.email, systemImage: "envelope.fill") }
                    }
                }
                .font(.body(15, weight: .semibold))
                .listRowBackground(Color.card)

                Section {
                    switch pro.status {
                    case .pending:
                        Button("Valider le dossier") { store.setProStatus(pro.id, .active) }.foregroundStyle(Color.success)
                        Button("Refuser", role: .destructive) { showSuspend = true }
                    case .active:
                        Button("Suspendre ce pro", role: .destructive) { showSuspend = true }
                    case .suspended:
                        Button("Réactiver") { store.setProStatus(pro.id, .active) }.foregroundStyle(Color.success)
                    }
                }
                .font(.body(16, weight: .bold))
                .listRowBackground(Color.card)

                if !bookings.isEmpty {
                    Section("Réservations") {
                        ForEach(bookings.reversed().prefix(15)) { b in
                            NavigationLink(value: b.id) { BookingRow(booking: b, perspective: .pro) }
                        }
                    }
                    .listRowBackground(Color.card)
                }
            }
            .glozzScreen()
            .navigationTitle(pro.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            .sheet(isPresented: $showSuspend) { SuspendProSheet(proID: pro.id) }
        }
    }
}

// MARK: - Clients

struct AdminClientsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var confirmReset = false

    var body: some View {
        let list = store.clients.filter { query.isEmpty || $0.name.localizedStandardContains(query) || $0.city.localizedStandardContains(query) }
        NavigationStack {
            List {
                ForEach(list) { c in
                    let count = store.bookings(forClient: c.id).count
                    let spent = store.bookings(forClient: c.id).filter { $0.status == .done }.reduce(0) { $0 + $1.total }
                    NavigationLink(value: c) {
                        HStack(spacing: 12) {
                            Circle().fill(LinearGradient.signatureDiagonal).frame(width: 40, height: 40)
                                .overlay(Text(String(c.name.prefix(1))).font(.display(20)).foregroundStyle(Color.night))
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(c.name).font(.body(16, weight: .bold))
                                    if c.isBusiness { Image(systemName: "building.2.fill").font(.system(size: 11)).foregroundStyle(Color.neonCyan) }
                                    if c.sanctionLevel > 0 { Image(systemName: "flag.fill").font(.system(size: 11)).foregroundStyle(c.sanctionLevel >= 3 ? Color.danger : Color.warning) }
                                }
                                Text("\(c.city) · \(c.vehicle)").font(.body(13)).foregroundStyle(Color.inkMuted).lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(spent.euros).font(.body(14, weight: .heavy))
                                Text("\(count) résa.").font(.body(12)).foregroundStyle(Color.inkMuted)
                            }
                        }
                    }
                    .listRowBackground(Color.card)
                }
            }
            .searchable(text: $query, prompt: "Nom ou ville")
            .glozzScreen()
            .navigationTitle("CLIENTS")
            .toolbar { AdminSpaceMenu(confirmReset: $confirmReset) }
            .confirmationDialog("Réinitialiser la démo ?", isPresented: $confirmReset) {
                Button("Réinitialiser", role: .destructive) { store.resetDemo() }
            }
            .navigationDestination(for: ClientProfile.self) { c in AdminClientDetailView(clientID: c.id) }
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .admin) }
        }
    }
}

struct AdminClientDetailView: View {
    @Environment(AppStore.self) private var store
    let clientID: String

    var body: some View {
        if let c = store.client(clientID) {
            List {
                Section("Client") {
                    LabeledContent("Nom", value: c.name)
                    LabeledContent("E-mail", value: c.email)
                    LabeledContent("Téléphone", value: c.phone)
                    LabeledContent("Adresse", value: c.address)
                    LabeledContent("Véhicules", value: c.vehicles.map(\.name).joined(separator: ", "))
                    LabeledContent("Inscrit le", value: c.joinedAt.frShort)
                    LabeledContent("Code parrainage", value: c.referralCode)
                    LabeledContent("Crédit", value: c.credit.euros)
                    if c.isBusiness { LabeledContent("Entreprise", value: "\(c.companyName) · \(c.siren)") }
                }
                .font(.body(15))
                .listRowBackground(Color.card)
                Section("Sanction") {
                    Picker("Niveau", selection: Binding(get: { c.sanctionLevel }, set: { store.setClientSanction(c.id, level: $0) })) {
                        Text("Aucune").tag(0)
                        Text("Avertissement").tag(1)
                        Text("Photos obligatoires").tag(2)
                        Text("Suspendu").tag(3)
                    }
                    ForEach(store.reports.filter { $0.clientID == c.id }) { r in
                        Text("« \(r.reason) » · \(store.pro(r.proID)?.name ?? "")").font(.body(13)).foregroundStyle(Color.inkMuted)
                    }
                }
                .font(.body(15))
                .listRowBackground(Color.card)
                Section("Réservations") {
                    ForEach(store.bookings(forClient: c.id)) { b in
                        NavigationLink(value: b.id) { BookingRow(booking: b, perspective: .client) }
                    }
                }
                .listRowBackground(Color.card)
            }
            .glozzScreen()
            .navigationTitle(c.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
        }
    }
}

// MARK: - Bookings

struct AdminBookingsView: View {
    @Environment(AppStore.self) private var store
    @State private var status: BookingStatus? = nil
    @State private var confirmReset = false

    var body: some View {
        let list = store.bookings.filter { status == nil || $0.status == status }.sorted { $0.date > $1.date }
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            Button { status = nil } label: { ChipView(label: "Toutes (\(store.bookings.count))", selected: status == nil) }
                            ForEach(BookingStatus.allCases, id: \.self) { s in
                                Button { status = s } label: {
                                    ChipView(label: "\(s.label) (\(store.bookings.filter { $0.status == s }.count))", selected: status == s)
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                ForEach(list.prefix(150)) { b in
                    NavigationLink(value: b.id) { BookingRow(booking: b, perspective: .admin) }
                        .listRowBackground(Color.card)
                }
            }
            .glozzScreen()
            .navigationTitle("RÉSERVATIONS")
            .toolbar { AdminSpaceMenu(confirmReset: $confirmReset) }
            .confirmationDialog("Réinitialiser la démo ?", isPresented: $confirmReset) {
                Button("Réinitialiser", role: .destructive) { store.resetDemo() }
            }
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .admin) }
        }
    }
}

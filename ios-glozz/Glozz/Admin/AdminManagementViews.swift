import SwiftUI

/// Entry tiles on the admin dashboard.
struct AdminManagementSection: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let contested = store.pros.filter { $0.status == .suspended && $0.contestation != nil }.count
        let compliance = store.activePros.filter { !$0.dac7Complete || !$0.rcProValid }.count + contested
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Gestion")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                tile("Réclamations", "exclamationmark.bubble", store.openClaims.count) { AdminClaimsView() }
                tile("Signalements", "flag", store.reports.count) { AdminReportsView() }
                tile("Abonnements", "megaphone", store.sponsoredPros.count) { AdminSponsorsView() }
                tile("Entreprises", "building.2", store.businessClients.count) { AdminBusinessView() }
                tile("Conformité", "checkmark.shield", compliance) { AdminComplianceView() }
                tile("Modération", "photo.on.rectangle", store.growth.posts.filter { $0.status == .pending }.count) { AdminModerationView() }
                tile("Annonces", "megaphone.fill", nil) { AdminAnnouncementsView() }
                tile("Boost / Elite", "bolt.circle", store.growth.zoneSponsors.count) { AdminBoostView() }
                tile("Journal", "list.bullet.rectangle", nil) { AdminAuditView() }
                tile("Paramètres", "slider.horizontal.3", nil) { AdminSettingsView() }
            }
        }
    }

    private func tile<D: View>(_ title: String, _ icon: String, _ count: Int?, @ViewBuilder destination: @escaping () -> D) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.neonCyan)
                    .frame(width: 32, height: 32).background(Color.neonCyan.opacity(0.12), in: .rect(cornerRadius: 9))
                Text(title).font(.body(15, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if let count, count > 0 {
                    Text("\(count)").font(.body(12, weight: .heavy)).foregroundStyle(Color.night)
                        .padding(.horizontal, 7).padding(.vertical, 2).background(Color.neonPink, in: .capsule)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .neonCard(radius: 16)
        }
        .buttonStyle(PressableStyle())
    }
}

private func adminHeader(_ t: String) -> some View {
    Text(t.uppercased()).font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
}

// MARK: - Claims

struct AdminClaimsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            if store.allClaims.isEmpty {
                EmptyStateView(icon: "checkmark.bubble", title: "Aucune réclamation", message: "Les réclamations clients (48 h après la prestation) apparaissent ici.")
                    .listRowBackground(Color.clear)
            }
            ForEach(store.allClaims) { b in
                if let claim = b.claim {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(claim.kind.label).font(.body(16, weight: .bold))
                                Spacer()
                                Text(claim.status.label).font(.body(12, weight: .bold))
                                    .foregroundStyle(claim.status == .open ? Color.warning : Color.success)
                            }
                            Text("\(store.client(b.clientID)?.name ?? "") → \(store.pro(b.proID)?.name ?? "")")
                                .font(.body(13)).foregroundStyle(Color.inkMuted)
                            Text("« \(claim.text) »").font(.body(14))
                            if !claim.photos.isEmpty {
                                ScrollView(.horizontal) {
                                    HStack { ForEach(claim.photos, id: \.self) { PhotoThumb(name: $0, height: 64).frame(width: 64).clipShape(.rect(cornerRadius: 8)) } }
                                }
                            }
                            LabeledContent("Prix de la prestation", value: b.total.euros).font(.body(13))
                        }
                        NavigationLink("Voir la réservation") { BookingDetailView(bookingID: b.id, perspective: .admin) }
                        if claim.status == .open {
                            if claim.kind == .qualite {
                                Button("Demander une retouche au pro") { store.resolveClaim(b.id, .retouche) }
                                Button("Rembourser (max. \(b.total.euros))") { store.resolveClaim(b.id, .refunded) }
                            } else {
                                Button("Transmettre à l'assureur RC Pro") { store.resolveClaim(b.id, .transmitted) }
                            }
                            Button("Clore sans suite", role: .destructive) { store.resolveClaim(b.id, .closed) }
                        } else if claim.status != .closed {
                            Button("Clore") { store.resolveClaim(b.id, .closed) }
                        }
                    }
                    .font(.body(15))
                    .listRowBackground(Color.card)
                }
            }
        }
        .glozzScreen()
        .navigationTitle("Réclamations")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Reports & sanctions

struct AdminReportsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let ids = Array(Set(store.reports.map(\.clientID) + store.clients.filter { $0.sanctionLevel > 0 }.map(\.id))).sorted()
        List {
            Section {
                Label("1 signalement : avertissement automatique", systemImage: "1.circle")
                Label("2 signalements : photos obligatoires", systemImage: "2.circle")
                Label("Suspension : décision humaine uniquement", systemImage: "3.circle")
            }
            .font(.body(14))
            .listRowBackground(Color.card)

            if ids.isEmpty {
                EmptyStateView(icon: "flag", title: "Aucun signalement", message: "Les signalements des pros apparaissent ici.")
                    .listRowBackground(Color.clear)
            }
            ForEach(ids, id: \.self) { id in
                if let c = store.client(id) {
                    Section {
                        HStack {
                            Text(c.name).font(.body(16, weight: .bold))
                            Spacer()
                            Text(c.sanctionLabel).font(.body(12, weight: .bold))
                                .foregroundStyle(c.sanctionLevel >= 3 ? Color.danger : c.sanctionLevel > 0 ? Color.warning : Color.inkMuted)
                        }
                        ForEach(store.reports.filter { $0.clientID == id }) { r in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("« \(r.reason) »").font(.body(14))
                                        .strikethrough(r.cancelled == true)
                                    Text("\(store.pro(r.proID)?.name ?? "") · \(r.date.frShort)").font(.body(12)).foregroundStyle(Color.inkMuted)
                                }
                                Spacer()
                                if r.cancelled == true {
                                    Text("Annulé").font(.body(12, weight: .bold)).foregroundStyle(Color.inkMuted)
                                } else {
                                    Button("Annuler (abusif)") { store.cancelReport(r.id) }
                                        .font(.body(12, weight: .bold)).foregroundStyle(Color.neonPink)
                                        .buttonStyle(.borderless)
                                }
                            }
                        }
                        Picker("Sanction", selection: Binding(get: { c.sanctionLevel }, set: { store.setClientSanction(id, level: $0) })) {
                            Text("Aucune").tag(0)
                            Text("Avertissement").tag(1)
                            Text("Photos obligatoires").tag(2)
                            Text("Suspendu").tag(3)
                        }
                    }
                    .font(.body(15))
                    .listRowBackground(Color.card)
                }
            }
        }
        .glozzScreen()
        .navigationTitle("Signalements")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sponsorship

struct AdminSponsorsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section {
                LabeledContent("Abonnés", value: "\(store.sponsoredPros.count)")
                LabeledContent("Revenu mensuel", value: (Double(store.sponsoredPros.count) * store.sponsorshipPrice).euros)
                Text("Les pros abonnés apparaissent en tête avec la mention « Sponsorisé », comme l'impose la loi.")
                    .font(.body(13)).foregroundStyle(Color.inkMuted)
            }
            .listRowBackground(Color.card)
            Section {
                ForEach(store.activePros.sorted { $0.sponsored && !$1.sponsored }) { p in
                    Toggle(isOn: Binding(get: { p.sponsored }, set: { store.setSponsored(p.id, $0) })) {
                        HStack(spacing: 10) {
                            ProAvatar(pro: p, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(p.name).font(.body(15, weight: .semibold))
                                if let since = p.sponsoredSince {
                                    Text("Depuis le \(since.frShort)").font(.body(12)).foregroundStyle(Color.inkMuted)
                                }
                            }
                        }
                    }
                    .tint(.neonPink)
                }
            } header: { adminHeader("Pros actifs") }
            .listRowBackground(Color.card)
        }
        .glozzScreen()
        .navigationTitle("Abonnements")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Business accounts

struct AdminBusinessView: View {
    @Environment(AppStore.self) private var store
    @State private var pdfs: [String: URL] = [:]

    var body: some View {
        List {
            if store.businessClients.isEmpty {
                EmptyStateView(icon: "building.2", title: "Aucun compte entreprise", message: "Les flottes apparaissent ici.")
                    .listRowBackground(Color.clear)
            }
            ForEach(store.businessClients) { c in
                let month = store.monthlyBookings(for: c.id)
                Section {
                    LabeledContent("Raison sociale", value: c.companyName.isEmpty ? "—" : c.companyName)
                    LabeledContent("SIREN", value: c.siren.isEmpty ? "—" : c.siren)
                    LabeledContent("Véhicules", value: "\(c.vehicles.count)")
                    LabeledContent("Ce mois", value: "\(month.count) · \(month.reduce(0) { $0 + $1.total }.euros)")
                    if let url = pdfs[c.id] {
                        ShareLink(item: url) { Label("Relevé mensuel (PDF)", systemImage: "doc.text.fill") }
                    } else {
                        Button("Générer le relevé mensuel") {
                            pdfs[c.id] = PDFExport.render(MonthlyInvoiceDocument(client: c, bookings: month, month: Date(), pros: store.pros),
                                                          name: "releve-\(c.id)")
                        }
                    }
                } header: { adminHeader(c.name) }
                .font(.body(15))
                .listRowBackground(Color.card)
            }
        }
        .glozzScreen()
        .navigationTitle("Comptes entreprise")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Compliance

struct AdminComplianceView: View {
    @Environment(AppStore.self) private var store
    @State private var suspendID: String?

    private let legalChecklist = [
        "CGU / CGV et mandat de facturation relus par un avocat",
        "Raccordement à une plateforme agréée pour la facture électronique",
        "Convention avec un médiateur de la consommation",
        "Déclaration DAC7 annuelle (avant le 31 janvier)",
        "Raccordement Urssaf pour le précompte (1er janvier 2027)",
        "Paiement Stripe Connect avec vérification d'identité des pros"
    ]

    var body: some View {
        let dac7 = store.activePros.filter { !$0.dac7Complete }
        let rc = store.activePros.filter { !$0.rcProValid }
        let contested = store.pros.filter { $0.status == .suspended && $0.contestation != nil }
        List {
            Section {
                if contested.isEmpty { Text("Aucune contestation en cours.").foregroundStyle(Color.inkMuted) }
                ForEach(contested) { p in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.name).font(.body(15, weight: .bold))
                        Text("Motif : \(p.suspensionReason ?? "—")").font(.body(13)).foregroundStyle(Color.inkMuted)
                        Text("Contestation : « \(p.contestation ?? "") »").font(.body(13))
                        Button("Lever la suspension") { store.setProStatus(p.id, .active) }
                            .font(.body(14, weight: .bold)).foregroundStyle(Color.success)
                    }
                }
            } header: { adminHeader("Contestations") } footer: {
                Text("À examiner par une autre personne que celle qui a suspendu.")
            }
            .listRowBackground(Color.card)

            Section {
                if dac7.isEmpty { Label("Tous les pros actifs sont complets.", systemImage: "checkmark.circle").foregroundStyle(Color.success) }
                ForEach(dac7) { p in
                    NavigationLink(p.name) { AdminProDetailView(proID: p.id) }
                }
            } header: { adminHeader("DAC7 incomplet") }
            .listRowBackground(Color.card)

            Section {
                if rc.isEmpty { Label("Toutes les attestations sont valides.", systemImage: "checkmark.circle").foregroundStyle(Color.success) }
                ForEach(rc) { p in
                    HStack {
                        NavigationLink(p.name) { AdminProDetailView(proID: p.id) }
                        Text(p.rcProValidUntil?.frShort ?? "manquante").font(.body(12)).foregroundStyle(Color.danger)
                    }
                    .swipeActions { Button("Suspendre") { suspendID = p.id }.tint(.danger) }
                }
            } header: { adminHeader("RC Pro expirée") }
            .listRowBackground(Color.card)

            Section {
                LabeledContent("Précompte Urssaf", value: Date() >= AppStore.urssafStart ? "Actif" : "Dès le 1er janv. 2027")
                LabeledContent("Taux appliqué", value: String(format: "%.1f %%", store.urssafRate * 100))
                LabeledContent("Factures entre pros", value: "Factur-X")
                LabeledContent("Factures émises", value: "\(store.bookings.filter { $0.invoiceNumber != nil }.count)")
            } header: { adminHeader("Fiscalité") }
            .listRowBackground(Color.card)

            Section {
                ForEach(legalChecklist, id: \.self) { item in
                    Label(item, systemImage: "circle.dashed").foregroundStyle(Color.ink)
                }
            } header: { adminHeader("À valider hors app") } footer: {
                Text("Ces points relèvent d'un avocat, d'un expert-comptable ou de prestataires externes.")
            }
            .listRowBackground(Color.card)
        }
        .font(.body(15))
        .glozzScreen()
        .navigationTitle("Conformité")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: Binding(get: { suspendID.map(IdentifiedString.init) }, set: { suspendID = $0?.id })) { s in
            SuspendProSheet(proID: s.id)
        }
    }
}

// MARK: - Settings

struct AdminSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmReset = false
    @AppStorage("glozz.freeCancelMinutes") private var freeCancel: Double = 15
    @AppStorage("glozz.validationHours") private var validation: Double = 48

    var body: some View {
        @Bindable var store = store
        List {
            Section {
                Stepper(value: $store.commissionRate, in: 0.05...0.35, step: 0.01) {
                    LabeledContent("Commission", value: "\(Int((store.commissionRate * 100).rounded())) %")
                }
                Stepper(value: $store.urssafRate, in: 0.1...0.3, step: 0.001) {
                    LabeledContent("Taux Urssaf", value: String(format: "%.1f %%", store.urssafRate * 100))
                }
                Stepper(value: $store.sponsorshipPrice, in: 5...200, step: 5) {
                    LabeledContent("Abonnement mise en avant", value: "\(store.sponsorshipPrice.euros)/mois")
                }
                Stepper(value: $store.referralAmount, in: 0...50, step: 1) {
                    LabeledContent("Parrainage", value: store.referralAmount.euros)
                }
                Stepper(value: $store.growth.commissionBroughtRate, in: 0...0.2, step: 0.01) {
                    LabeledContent("Commission client apporté par le pro", value: "\(Int((store.growth.commissionBroughtRate * 100).rounded())) %")
                }
            } header: { adminHeader("Plateforme") }
            .listRowBackground(Color.card)

            Section {
                Stepper(value: $store.growth.passPrice, in: 1.99...29.99, step: 1) {
                    LabeledContent("Prix du Pass", value: "\(store.growth.passPrice.euros)/mois")
                }
                Stepper(value: $store.growth.passDiscountRate, in: 0.05...0.3, step: 0.01) {
                    LabeledContent("Remise Pass", value: "\(Int((store.growth.passDiscountRate * 100).rounded())) %")
                }
                Stepper(value: $store.growth.boostPrice, in: 5...200, step: 1) {
                    LabeledContent("Boost zone", value: "\(store.growth.boostPrice.euros)/mois")
                }
                Stepper(value: $store.growth.elitePrice, in: 5...300, step: 1) {
                    LabeledContent("Elite zone", value: "\(store.growth.elitePrice.euros)/mois")
                }
            } header: { adminHeader("Pass et visibilité") } footer: {
                Text("La remise Pass est financée par Glozz : le pro touche toujours son prix complet.")
            }
            .listRowBackground(Color.card)

            Section {
                Stepper(value: $freeCancel, in: 5...60, step: 5) {
                    LabeledContent("Annulation gratuite", value: "\(Int(freeCancel)) min")
                }
                Stepper(value: $validation, in: 12...96, step: 12) {
                    LabeledContent("Validation automatique", value: "\(Int(validation)) h")
                }
            } header: { adminHeader("Délais") } footer: {
                Text("Après le délai de validation, la prestation est validée si le client n'a rien signalé.")
            }
            .listRowBackground(Color.card)

            Section {
                Button("Réinitialiser la démo", role: .destructive) { confirmReset = true }
            }
            .listRowBackground(Color.card)
        }
        .font(.body(15))
        .glozzScreen()
        .navigationTitle("Paramètres")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Réinitialiser toutes les données ?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Réinitialiser", role: .destructive) { store.resetDemo() }
        }
    }
}

// MARK: - Suspension with reason

struct SuspendProSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let proID: String
    @State private var reason = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Motif (communiqué au pro)", text: $reason, axis: .vertical).lineLimit(3...6)
                } footer: {
                    Text("Le pro voit le motif et peut contester. La décision est toujours prise par un humain.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(NeonBackground())
            .navigationTitle("Suspendre \(store.pro(proID)?.name ?? "")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Suspendre") {
                        store.setProStatus(proID, .suspended, reason: reason)
                        dismiss()
                    }
                    .disabled(reason.trimmingCharacters(in: .whitespaces).count < 5)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

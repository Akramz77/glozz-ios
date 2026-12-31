import SwiftUI
import Charts

struct ProRootView: View {
    var body: some View {
        TabView {
            Tab("Cockpit", systemImage: "gauge.with.dots.needle.67percent") { CockpitView() }
            Tab("Radar", systemImage: "dot.radiowaves.left.and.right") { RadarView() }
            Tab("Missions", systemImage: "list.bullet.clipboard") { ProMissionsView() }
            Tab("Showroom", systemImage: "photo.stack") { ShowroomView() }
            Tab("Profil", systemImage: "person.crop.circle") { ProProfileView() }
        }
    }
}

extension AppStore {
    func proBinding<T>(_ kp: WritableKeyPath<ProProfile, T>, _ fallback: T) -> Binding<T> {
        Binding(get: { self.currentPro?[keyPath: kp] ?? fallback },
                set: { v in self.updateCurrentPro { $0[keyPath: kp] = v } })
    }
}

// MARK: - Mission actions

struct ProBookingActions: View {
    @Environment(AppStore.self) private var store
    let booking: Booking
    var compact = false
    var onSupplement: (() -> Void)? = nil
    var onReport: (() -> Void)? = nil
    @State private var confirmNoShow = false

    var body: some View {
        VStack(spacing: 10) {
            switch booking.status {
            case .pending:
                HStack(spacing: 10) {
                    Button("Refuser", role: .destructive) {
                        UINotificationFeedbackGenerator().notificationOccurred(.warning)
                        withAnimation { store.refuse(booking.id) }
                    }
                    .font(.body(16, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: compact ? 40 : 50)
                    .background(Color.cardHigh, in: .capsule)
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.danger)
                    Button("Accepter") {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        withAnimation { store.accept(booking.id) }
                    }
                    .buttonStyle(GradientButtonStyle())
                    .frame(maxHeight: compact ? 40 : 54)
                }
                if !compact {
                    Text("Vous êtes libre de refuser : cela n'a aucun effet sur votre classement.")
                        .font(.body(12)).foregroundStyle(Color.inkMuted)
                }
            case .accepted, .enRoute, .arrived:
                let onSite = booking.status == .arrived || (booking.status == .accepted && booking.location == .atelier)
                if booking.status == .accepted && booking.location != .atelier {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        withAnimation { store.setEnRoute(booking.id) }
                    } label: {
                        Label("Je pars (suivi en direct)", systemImage: "car.side.fill")
                            .font(.body(16, weight: .bold)).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered).tint(.neonCyan)
                }
                if booking.status == .enRoute {
                    Button("Je suis arrivé") {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        withAnimation { store.setArrived(booking.id) }
                    }
                    .buttonStyle(GradientButtonStyle())
                }
                if onSite, let onSupplement {
                    Button { onSupplement() } label: {
                        Label("Proposer un supplément", systemImage: "plus.circle")
                            .font(.body(16, weight: .bold)).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered).tint(.neonPink)
                }
                if onSite {
                    let ready = !booking.beforePhotos.isEmpty && !booking.hasPendingSupplement
                    if !ready {
                        Text(booking.hasPendingSupplement ? "Supplément en attente d'accord du client." : "Ajoutez au moins une photo « avant » pour démarrer.")
                            .font(.body(13, weight: .semibold)).foregroundStyle(Color.warning)
                    }
                    Button("Démarrer la prestation") {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        withAnimation { store.start(booking.id) }
                    }
                    .buttonStyle(GradientButtonStyle(enabled: ready))
                    .disabled(!ready)
                }
                if Date() > booking.date.addingTimeInterval(-15 * 60) {
                    Button("Client absent") { confirmNoShow = true }
                        .font(.body(14, weight: .semibold)).foregroundStyle(Color.warning)
                }
            case .inProgress:
                if booking.afterPhotos.isEmpty {
                    Text("Ajoutez au moins une photo « après » pour terminer.")
                        .font(.body(13, weight: .semibold)).foregroundStyle(Color.warning)
                }
                Button("Terminer la prestation") {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    withAnimation { store.finish(booking.id) }
                }
                .buttonStyle(GradientButtonStyle(enabled: !booking.afterPhotos.isEmpty))
                .disabled(booking.afterPhotos.isEmpty)
            case .awaitingValidation:
                Label("En attente de validation du client. Validation automatique \((booking.autoValidationDate ?? Date()).formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR")))).",
                      systemImage: "hourglass")
                    .font(.body(13, weight: .medium)).foregroundStyle(Color.inkMuted)
            case .done:
                Label("Payé lors du virement du \(store.nextPayoutDate.frShort).", systemImage: "banknote")
                    .font(.body(13, weight: .medium)).foregroundStyle(Color.inkMuted)
            case .cancelled:
                EmptyView()
            }
            if !compact, let onReport, booking.status != .pending, !booking.clientReported {
                Button("Signaler ce client") { onReport() }
                    .font(.body(14, weight: .semibold)).foregroundStyle(Color.danger)
            } else if booking.clientReported && !compact {
                Text("Client signalé à l'équipe Glozz.").font(.body(12)).foregroundStyle(Color.inkMuted)
            }
        }
        .confirmationDialog("Le client est absent ?", isPresented: $confirmNoShow, titleVisibility: .visible) {
            Button("Déclarer l'absence", role: .destructive) { store.markNoShow(booking.id) }
        } message: {
            Text("Des frais d'absence seront facturés selon votre politique d'annulation.")
        }
    }
}

struct SupplementSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bookingID: String
    @State private var level = 1
    @State private var price: Double = Supplement.defaultPrice(level: 1)
    @State private var note = ""
    @State private var photo: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Niveau", selection: $level) {
                        ForEach(1...3, id: \.self) { Text(Supplement.label(level: $0)).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .onChange(of: level) { _, l in price = Supplement.defaultPrice(level: l) }
                } header: { Text("État constaté") }
                Section("Montant") {
                    Stepper(value: $price, in: 5...200, step: 5) {
                        Text(price.euros).font(.body(18, weight: .heavy))
                    }
                }
                Section("Explication") {
                    TextField("Ex. poils d'animaux sur la banquette", text: $note, axis: .vertical).lineLimit(2...4)
                }
                Section {
                    SinglePhotoButton(photo: $photo, label: "Ajouter une photo (obligatoire)")
                } footer: {
                    Text("Le client doit accepter le supplément avant que vous ne commenciez. S'il refuse, vous réalisez la prestation prévue ou annulez sans frais.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(NeonBackground())
            .font(.body(15))
            .navigationTitle("Supplément")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Envoyer") {
                        store.proposeSupplement(bookingID, level: level, price: price, note: note, photo: photo)
                        dismiss()
                    }
                    .disabled(photo == nil || note.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct ReportClientSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bookingID: String
    @State private var reason = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Motif") {
                    TextField("Ex. état du véhicule non déclaré, comportement…", text: $reason, axis: .vertical).lineLimit(3...6)
                }
                Section("Sanctions progressives") {
                    Label("1er signalement : avertissement", systemImage: "1.circle")
                    Label("2e : photos obligatoires à chaque réservation", systemImage: "2.circle")
                    Label("3e : suspension automatique, annulable par l'équipe si abusif", systemImage: "3.circle")
                }
                .font(.body(14))
            }
            .scrollContentBackground(.hidden)
            .background(NeonBackground())
            .navigationTitle("Signaler le client")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Signaler") {
                        store.reportClient(bookingID, reason: reason)
                        dismiss()
                    }
                    .disabled(reason.trimmingCharacters(in: .whitespaces).count < 5)
                }
            }
        }
    }
}

// MARK: - Missions

struct ProMissionsView: View {
    @Environment(AppStore.self) private var store
    @State private var segment = 0

    private var mine: [Booking] { store.bookings(forPro: store.currentProID) }
    private var requests: [Booking] { mine.filter { $0.status == .pending } }
    private var current: [Booking] {
        mine.filter { [.enRoute, .arrived, .inProgress, .awaitingValidation].contains($0.status) || ($0.status == .accepted && Calendar.current.isDateInToday($0.date)) }
    }
    private var upcoming: [Booking] { mine.filter { $0.status == .accepted && !Calendar.current.isDateInToday($0.date) && $0.date > Date() } }
    private var done: [Booking] { Array(mine.filter { $0.status == .done }.reversed().prefix(8)) }

    var body: some View {
        NavigationStack {
            Group {
                if segment == 0 { missions } else { ProAgendaView() }
            }
            .safeAreaInset(edge: .top) {
                Picker("Vue", selection: $segment) {
                    Text("Missions").tag(0)
                    Text("Agenda").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }
            .navigationTitle(segment == 0 ? "MISSIONS" : "AGENDA")
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .pro) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        MessagesListView(perspective: .pro, embedded: true)
                    } label: {
                        Image(systemName: "bubble.left.and.bubble.right")
                    }
                    .accessibilityLabel("Messages")
                }
            }
        }
    }

    private var missions: some View {
            List {
                Section {
                    if requests.isEmpty {
                        Text("Aucune nouvelle demande pour le moment.").font(.body(15)).foregroundStyle(Color.inkMuted)
                    }
                    ForEach(requests) { b in
                        VStack(alignment: .leading, spacing: 12) {
                            NavigationLink(value: b.id) { BookingRow(booking: b, perspective: .pro) }
                            if b.condition != .normal || !b.clientPhotos.isEmpty {
                                Label("\(b.condition.label) · \(b.clientPhotos.count) photo\(b.clientPhotos.count > 1 ? "s" : "")", systemImage: "camera.fill")
                                    .font(.body(12, weight: .bold)).foregroundStyle(Color.warning)
                            }
                            ProBookingActions(booking: b, compact: true)
                        }
                        .padding(.vertical, 6)
                    }
                } header: {
                    sectionHeader("Nouvelles demandes", count: requests.count)
                }
                .listRowBackground(Color.card)

                Section { rows(current, empty: "Rien en cours.") } header: { sectionHeader("Aujourd'hui et en cours", count: current.count) }
                    .listRowBackground(Color.card)
                Section { rows(upcoming, empty: "Aucune mission à venir.") } header: { sectionHeader("À venir", count: upcoming.count) }
                    .listRowBackground(Color.card)
                Section { rows(done, empty: "Aucune mission terminée.") } header: { sectionHeader("Terminées récemment", count: nil) }
                    .listRowBackground(Color.card)
            }
            .glozzScreen()
    }

    @ViewBuilder private func rows(_ list: [Booking], empty: String) -> some View {
        if list.isEmpty {
            Text(empty).font(.body(15)).foregroundStyle(Color.inkMuted)
        }
        ForEach(list) { b in
            NavigationLink(value: b.id) { BookingRow(booking: b, perspective: .pro) }
        }
    }

    private func sectionHeader(_ title: String, count: Int?) -> some View {
        HStack {
            Text(title.uppercased()).font(.display(20)).foregroundStyle(Color.ink)
            if let count, count > 0 {
                Text("\(count)").font(.body(13, weight: .heavy)).foregroundStyle(Color.night)
                    .padding(.horizontal, 8).padding(.vertical, 2).background(Color.neonPink, in: .capsule)
            }
        }
        .textCase(nil)
    }
}

// MARK: - Agenda (duration per service)

struct ProAgendaView: View {
    @Environment(AppStore.self) private var store
    @State private var day = Calendar.current.startOfDay(for: Date())

    private var days: [Date] {
        (0..<14).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: Date())) }
    }

    private func missions(on d: Date) -> [Booking] {
        store.bookings(forPro: store.currentProID).filter {
            Calendar.current.isDate($0.date, inSameDayAs: d) && $0.status != .cancelled
        }
    }

    var body: some View {
            List {
                Section {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(days, id: \.self) { d in
                                let count = missions(on: d).count
                                Button {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    withAnimation(.snappy) { day = d }
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(d.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "fr_FR"))).uppercased())
                                            .font(.body(11, weight: .bold))
                                        Text(d.formatted(.dateTime.day())).font(.display(24))
                                        Circle().fill(count > 0 ? Color.neonPink : .clear).frame(width: 5, height: 5)
                                    }
                                    .foregroundStyle(day == d ? Color.night : Color.ink)
                                    .frame(width: 52, height: 74)
                                    .background {
                                        if day == d { RoundedRectangle(cornerRadius: 14).fill(LinearGradient.signatureDiagonal) }
                                        else { RoundedRectangle(cornerRadius: 14).fill(Color.card) }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }

                let list = missions(on: day)
                Section {
                    if list.isEmpty {
                        Text("Journée libre.").font(.body(15)).foregroundStyle(Color.inkMuted)
                    }
                    ForEach(list) { b in
                        let minutes = store.currentPro?.duration(for: b.items.map(\.serviceID)) ?? 60
                        NavigationLink(value: b.id) {
                            HStack(spacing: 12) {
                                VStack(spacing: 2) {
                                    Text(b.date.frTime).font(.body(15, weight: .heavy)).foregroundStyle(Color.ink)
                                    Text(b.date.addingTimeInterval(Double(minutes) * 60).frTime).font(.body(12)).foregroundStyle(Color.inkMuted)
                                }
                                .frame(width: 56)
                                Capsule().fill(b.status.color).frame(width: 3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(b.serviceNames).font(.body(15, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                                    Text("\(store.client(b.clientID)?.shortName ?? "") · \(minutes.durationLabel) · \(b.location == .atelier ? "Atelier" : "Domicile")")
                                        .font(.body(13)).foregroundStyle(Color.inkMuted)
                                }
                            }
                        }
                    }
                } header: {
                    let total = list.reduce(0) { $0 + (store.currentPro?.duration(for: $1.items.map(\.serviceID)) ?? 0) }
                    HStack {
                        Text(day.frDay.uppercased()).font(.display(20)).foregroundStyle(Color.ink)
                        Spacer()
                        Text(total > 0 ? "\(total.durationLabel) réservées" : "").font(.body(13, weight: .semibold)).foregroundStyle(Color.inkMuted)
                    }
                    .textCase(nil)
                }
                .listRowBackground(Color.card)

                Section {
                    Text("Chaque prestation bloque votre agenda pendant sa durée (réglable dans Profil › Mes prestations). Les créneaux déjà pris ne sont plus proposés aux clients.")
                        .font(.body(13)).foregroundStyle(Color.inkMuted)
                }
                .listRowBackground(Color.clear)
            }
            .glozzScreen()
    }
}

// MARK: - Revenue

struct ProRevenueView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let id = store.currentProID
        let done = Array(store.bookings(forPro: id).filter { $0.status == .done }.reversed())
        let month = done.filter { $0.date >= store.startOfMonth }
        let gross = month.reduce(0) { $0 + $1.gross }
        let fee = month.reduce(0) { $0 + store.commission(of: $1) }
        let urssaf = month.reduce(0) { $0 + store.urssaf(of: $1) }
        let tips = month.reduce(0) { $0 + $1.tip }
        let net = gross - fee - urssaf + tips
        let weeks = store.weeklyCounts(weeks: 5, proID: id)
        let yearStart = Calendar.current.dateInterval(of: .year, for: Date())?.start ?? Date()
        let year = done.filter { $0.date >= yearStart }
        let pending = store.bookings(forPro: id).filter { $0.status == .awaitingValidation }

        return List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Net ce mois").font(.body(14, weight: .medium)).foregroundStyle(Color.inkMuted)
                        Text(net.euros).font(.display(52)).foregroundStyle(LinearGradient.signature).neonGlow()
                        Group {
                            LabeledContent("Brut (prestations + suppléments)", value: gross.euros)
                            LabeledContent("Commission \(Int(store.commissionRate * 100)) %", value: "−" + fee.euros)
                            if urssaf > 0 { LabeledContent("Précompte Urssaf", value: "−" + urssaf.euros) }
                            LabeledContent("Pourboires", value: "+" + tips.euros)
                        }
                        .font(.body(14))
                        Label("Prochain virement le \(store.nextPayoutDate.frDay)", systemImage: "banknote")
                            .font(.body(13, weight: .semibold)).foregroundStyle(Color.neonCyan)
                        if !pending.isEmpty {
                            Text("\(pending.count) prestation\(pending.count > 1 ? "s" : "") en attente de validation client.")
                                .font(.body(12)).foregroundStyle(Color.inkMuted)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Color.card)

                Section {
                    Chart(weeks, id: \.label) { w in
                        BarMark(x: .value("Semaine", w.label), y: .value("€", w.revenue))
                            .foregroundStyle(LinearGradient(colors: [.neonPink, .neonCyan], startPoint: .bottom, endPoint: .top))
                            .clipShape(.rect(cornerRadius: 6))
                    }
                    .frame(height: 180)
                    .padding(.vertical, 8)
                } header: {
                    Text("CHIFFRE PAR SEMAINE").font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
                }
                .listRowBackground(Color.card)

                Section {
                    LabeledContent("Taux", value: String(format: "%.1f %%", store.urssafRate * 100).replacingOccurrences(of: ".", with: ","))
                    Text(Date() >= AppStore.urssafStart
                         ? "Glozz déclare et reverse vos cotisations Urssaf directement à partir de vos revenus."
                         : "À partir du 1er janvier 2027, Glozz prélèvera vos cotisations Urssaf sur chaque prestation et les reversera pour vous. Vous n'aurez plus à les déclarer pour ce chiffre.")
                        .font(.body(13)).foregroundStyle(Color.inkMuted)
                } header: {
                    Text("PRÉCOMPTE URSSAF").font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
                }
                .listRowBackground(Color.card)

                Section {
                    LabeledContent("Revenus \(Calendar.current.component(.year, from: Date()))", value: year.reduce(0) { $0 + $1.gross }.euros)
                    LabeledContent("Prestations", value: "\(year.count)")
                    LabeledContent("Commissions", value: year.reduce(0) { $0 + store.commission(of: $1) }.euros)
                    Text("Ces montants sont transmis à l'administration fiscale (DAC7). Vous recevez votre relevé avant le 31 janvier.")
                        .font(.body(13)).foregroundStyle(Color.inkMuted)
                } header: {
                    Text("RELEVÉ ANNUEL DAC7").font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
                }
                .listRowBackground(Color.card)

                Section {
                    ForEach(Array(done.prefix(20))) { b in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(b.serviceNames).font(.body(15, weight: .semibold)).lineLimit(1)
                                Text("\(store.client(b.clientID)?.shortName ?? "") · \(b.date.frShort)").font(.body(13)).foregroundStyle(Color.inkMuted)
                            }
                            Spacer()
                            Text("+" + store.proNet(of: b).euros).font(.body(15, weight: .bold)).foregroundStyle(Color.success)
                        }
                    }
                } header: {
                    Text("DERNIERS ENCAISSEMENTS").font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
                }
                .listRowBackground(Color.card)
            }
            .font(.body(15))
            .glozzScreen()
            .navigationTitle("REVENUS")
    }
}

// MARK: - Profile

struct ProProfileView: View {
    @Environment(AppStore.self) private var store
    @State private var contest = ""

    var body: some View {
        NavigationStack {
            List {
                if let pro = store.currentPro {
                    Section {
                        HStack(spacing: 14) {
                            ProAvatar(pro: pro, size: 60)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(pro.name).font(.body(19, weight: .bold))
                                Text("\(pro.activity) · Paris \(pro.district)").font(.body(14)).foregroundStyle(Color.inkMuted)
                                Text(pro.status.label).font(.body(12, weight: .bold)).foregroundStyle(pro.status.color)
                            }
                        }
                        .padding(.vertical, 4)
                        LabeledContent("Gérant", value: pro.manager)
                        LabeledContent("SIRET", value: pro.siret)
                    }
                    .listRowBackground(Color.card)

                    if pro.status == .suspended { suspension(pro) }

                    Section {
                        NavigationLink { ProRevenueView() } label: {
                            Label("Mes revenus et virements", systemImage: "eurosign.circle")
                        }
                        NavigationLink { ShowroomView(embedded: true) } label: {
                            Label("Mon Showroom", systemImage: "photo.stack")
                        }
                        LabeledContent("Trust Score", value: "\(store.trustScore(pro)) / 100")
                    }
                    .listRowBackground(Color.card)

                    Section {
                        NavigationLink {
                            ProOffersEditor()
                        } label: {
                            LabeledContent("Mes prestations et prix", value: "\(pro.offers.count)")
                        }
                        Text("Vos prix sont libres. Le prix affiché s'adapte à la taille du véhicule.").font(.body(13)).foregroundStyle(Color.inkMuted)
                    } header: { header("Prestations") }
                    .listRowBackground(Color.card)

                    Section {
                        Picker("Intervention", selection: store.proBinding(\.mode, .domicile)) {
                            ForEach(InterventionMode.allCases, id: \.self) { Text($0.label) }
                        }
                        if pro.mode != .atelier {
                            Stepper(value: store.proBinding(\.radiusKm, 10), in: 2...40, step: 1) {
                                LabeledContent("Rayon d'intervention", value: "\(Int(pro.radiusKm)) km")
                            }
                            Toggle("Je lave sans eau", isOn: store.proBinding(\.waterless, true)).tint(.neonPink)
                            if !pro.waterless {
                                Text("Sans lavage sans eau, vous ne recevez pas les demandes de voitures garées dans la rue.")
                                    .font(.body(12)).foregroundStyle(Color.warning)
                            }
                        }
                    } header: { header("Zone d'intervention") }
                    .listRowBackground(Color.card)

                    Section {
                        Picker("Politique", selection: store.proBinding(\.policy, .moderee)) {
                            ForEach(CancellationPolicy.allCases) { Text($0.label).tag($0) }
                        }
                        Text("\(Int(AppStore.freeCancelMinutes)) min d'annulation gratuite pour le client, puis : \(pro.policy.summary)").font(.body(13)).foregroundStyle(Color.inkMuted)
                    } header: { header("Annulation") }
                    .listRowBackground(Color.card)

                    Section {
                        let mine = store.sponsors(for: pro.id)
                        if mine.isEmpty {
                            Text("Aucune zone sponsorisée.").foregroundStyle(Color.inkMuted)
                        }
                        ForEach(mine) { s in
                            Label("\(s.level.label) · \(RadarZone.all.first { $0.id == s.zone }?.name ?? s.zone) depuis le \(s.since.frShort)",
                                  systemImage: s.level == .elite ? "crown.fill" : "bolt.fill")
                                .foregroundStyle(Color.neonPink)
                        }
                        Text("Boost \(store.growth.boostPrice.euros) / Elite \(store.growth.elitePrice.euros) par zone et par mois, à souscrire sur Glozz Studio (web). Votre fiche apparaît en tête avec la mention « Sponsorisé ».")
                            .font(.body(13)).foregroundStyle(Color.inkMuted)
                    } header: { header("Visibilité sponsorisée") }
                    .listRowBackground(Color.card)

                    Section {
                        TextField("Assureur", text: store.proBinding(\.rcProInsurer, ""))
                        DatePicker("Valable jusqu'au", selection: Binding(get: { pro.rcProValidUntil ?? Date() },
                                                                       set: { v in store.updateCurrentPro { $0.rcProValidUntil = v } }),
                                   displayedComponents: .date)
                        Label(pro.rcProValid ? "Attestation vérifiée" : "Attestation expirée ou manquante",
                              systemImage: pro.rcProValid ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                            .foregroundStyle(pro.rcProValid ? Color.success : Color.danger)
                        Text("Obligatoire : RC Pro couvrant les « biens confiés » (le véhicule du client). Vérifiée chaque année par Glozz.")
                            .font(.body(12)).foregroundStyle(Color.inkMuted)
                    } header: { header("Assurance RC Pro") }
                    .listRowBackground(Color.card)

                    Section {
                        TextField("Numéro fiscal", text: store.proBinding(\.taxID, ""))
                        DatePicker("Date de naissance", selection: Binding(get: { pro.birthDate ?? Date(timeIntervalSince1970: 0) },
                                                                         set: { v in store.updateCurrentPro { $0.birthDate = v } }),
                                   displayedComponents: .date)
                        TextField("Adresse fiscale", text: store.proBinding(\.fiscalAddress, ""))
                        Label(pro.dac7Complete ? "Informations DAC7 complètes" : "Informations DAC7 incomplètes",
                              systemImage: pro.dac7Complete ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(pro.dac7Complete ? Color.success : Color.warning)
                    } header: { header("Informations fiscales (DAC7)") }
                    .listRowBackground(Color.card)

                    Section {
                        NavigationLink("Transparence et classement") { TransparencyView() }
                        NavigationLink("CGU et annulation") { TermsView() }
                    }
                    .listRowBackground(Color.card)
                }
                RoleSwitcherSection()
            }
            .font(.body(15))
            .glozzScreen()
            .navigationTitle("ESPACE PRO")
        }
    }

    private func header(_ t: String) -> some View {
        Text(t.uppercased()).font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
    }

    private func suspension(_ pro: ProProfile) -> some View {
        Section {
            Label("Compte suspendu le \(pro.suspensionDate?.frShort ?? "—")", systemImage: "exclamationmark.octagon.fill")
                .font(.body(15, weight: .bold)).foregroundStyle(Color.danger)
            Text("Motif : \(pro.suspensionReason ?? "non précisé")").font(.body(14))
            if let c = pro.contestation {
                Text("Votre contestation : « \(c) »").font(.body(14)).foregroundStyle(Color.inkMuted)
                Text("Elle sera examinée par une autre personne de l'équipe.").font(.body(12)).foregroundStyle(Color.inkMuted)
            } else {
                TextField("Expliquez pourquoi vous contestez", text: $contest, axis: .vertical).lineLimit(2...5)
                Button("Contester la décision") { store.contestSuspension(contest) }
                    .disabled(contest.trimmingCharacters(in: .whitespaces).count < 5)
            }
        } header: { header("Suspension") } footer: {
            Text("Une suspension est toujours décidée par un humain, avec un motif, et peut être contestée.")
        }
        .listRowBackground(Color.card)
    }
}

struct ProOffersEditor: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            ForEach(ServiceCategory.allCases) { cat in
                Section(cat.label) {
                    ForEach(store.services(in: cat)) { s in
                        OfferEditRow(service: s)
                    }
                }
                .listRowBackground(Color.card)
            }
        }
        .font(.body(15))
        .glozzScreen()
        .navigationTitle("Mes prestations")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct OfferEditRow: View {
    @Environment(AppStore.self) private var store
    let service: ServiceItem

    private var offer: ProOffer? { store.currentPro?.offer(service.id) }

    private func update(_ f: @escaping (inout ProOffer) -> Void) -> Void {
        store.updateCurrentPro { p in
            if let i = p.offers.firstIndex(where: { $0.serviceID == service.id }) { f(&p.offers[i]) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { offer != nil }, set: { on in
                store.updateCurrentPro { p in
                    if on { p.offers += SeedData.offers([service.id], factor: 1) }
                    else { p.offers.removeAll { $0.serviceID == service.id } }
                }
            })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(service.name).font(.body(16, weight: .bold))
                    Text("Prix conseillé \(service.basePrice.euros)").font(.body(12)).foregroundStyle(Color.inkMuted)
                }
            }
            .tint(.neonPink)
            if let o = offer {
                Stepper(value: Binding(get: { o.price }, set: { v in update { $0.price = v } }), in: 5...2000, step: 5) {
                    HStack {
                        Text("Prix citadine")
                        Spacer()
                        PriceTag(amount: o.price, size: 14)
                    }
                }
                Stepper(value: Binding(get: { o.durationMinutes }, set: { v in update { $0.durationMinutes = v } }), in: 15...600, step: 15) {
                    LabeledContent("Durée", value: o.durationMinutes.durationLabel)
                }
                TextField(service.productRequired ? "Produit utilisé (obligatoire)" : "Produits", text: Binding(get: { o.products }, set: { v in update { $0.products = v } }))
                TextField("Technique", text: Binding(get: { o.technique }, set: { v in update { $0.technique = v } }))
                if service.productRequired && o.products.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text("Précisez le produit : il est affiché au client.").font(.body(12)).foregroundStyle(Color.warning)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

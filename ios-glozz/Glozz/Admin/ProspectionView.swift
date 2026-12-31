import SwiftUI

/// Recruitment CRM built from the team's spreadsheet (6 298 pros + networks).
struct ProspectionView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var statusFilter: ProspectStatus? = nil
    @State private var scope: Scope = .paris
    @State private var phoneOnly = true
    @State private var confirmReset = false

    enum Scope: String, CaseIterable, Identifiable {
        case paris = "Paris & PC", idf = "Île-de-France", france = "France", reseaux = "Réseaux"
        var id: String { rawValue }
    }

    private var filtered: [Prospect] {
        store.prospects.filter { p in
            let inScope: Bool
            switch scope {
            case .paris: inScope = p.kind == "pro" && p.priority == 1
            case .idf: inScope = p.kind == "pro" && p.priority <= 2
            case .france: inScope = p.kind == "pro"
            case .reseaux: inScope = p.kind == "reseau"
            }
            guard inScope else { return false }
            if phoneOnly && scope != .reseaux && p.phone == nil { return false }
            if let statusFilter, store.tracking(for: p).status != statusFilter { return false }
            if !query.isEmpty {
                return p.name.localizedStandardContains(query) || (p.city ?? "").localizedStandardContains(query) || (p.dept ?? "").localizedStandardContains(query)
            }
            return true
        }
    }

    var body: some View {
        let list = filtered
        let tracked = store.prospectTracking.values
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(store.prospects.filter { $0.kind == "pro" }.count)")
                                .font(.display(46)).foregroundStyle(LinearGradient.signature).neonGlow()
                            Text("pros à recruter").font(.body(16, weight: .medium)).foregroundStyle(Color.inkMuted)
                        }
                        HStack(spacing: 8) {
                            miniStat("\(tracked.filter { $0.status != .aContacter }.count)", "contactés", .neonCyan)
                            miniStat("\(tracked.filter { $0.status == .interesse }.count)", "intéressés", .success)
                            miniStat("\(tracked.filter { $0.status == .aRappeler }.count)", "à rappeler", .warning)
                            miniStat("\(tracked.filter { $0.status == .inscrit }.count)", "inscrits", .neonPink)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Color.card)

                Section {
                    Picker("Zone", selection: $scope) {
                        ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            Button { phoneOnly.toggle() } label: { ChipView(label: "Avec téléphone", selected: phoneOnly) }
                            Button { statusFilter = nil } label: { ChipView(label: "Tous statuts", selected: statusFilter == nil) }
                            ForEach(ProspectStatus.allCases) { s in
                                Button { statusFilter = statusFilter == s ? nil : s } label: { ChipView(label: s.label, selected: statusFilter == s) }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                } footer: {
                    Text("\(list.count) contacts").font(.body(13))
                }

                ForEach(list.prefix(300)) { p in
                    NavigationLink(value: p) { ProspectRow(prospect: p, tracking: store.tracking(for: p)) }
                        .listRowBackground(Color.card)
                }
                if list.count > 300 {
                    Text("Affinez la recherche pour voir les \(list.count - 300) autres contacts.")
                        .font(.body(13)).foregroundStyle(Color.inkMuted)
                        .listRowBackground(Color.clear)
                }
            }
            .searchable(text: $query, prompt: "Nom, ville ou département")
            .glozzScreen()
            .navigationTitle("PROSPECTION")
            .toolbar { AdminSpaceMenu(confirmReset: $confirmReset) }
            .confirmationDialog("Réinitialiser la démo ?", isPresented: $confirmReset) {
                Button("Réinitialiser", role: .destructive) { store.resetDemo() }
            }
            .navigationDestination(for: Prospect.self) { ProspectDetailView(prospect: $0) }
        }
    }

    private func miniStat(_ v: String, _ l: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(.display(24)).foregroundStyle(c)
            Text(l).font(.body(11, weight: .medium)).foregroundStyle(Color.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.cardHigh, in: .rect(cornerRadius: 10))
    }
}

struct ProspectRow: View {
    let prospect: Prospect
    let tracking: ProspectTracking
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(tracking.status.color).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(prospect.name).font(.body(15, weight: .bold)).lineLimit(1)
                Text([prospect.city, prospect.activity].compactMap { $0 }.joined(separator: " · "))
                    .font(.body(13)).foregroundStyle(Color.inkMuted).lineLimit(1)
                if !tracking.owner.isEmpty {
                    Text("Suivi par \(tracking.owner)").font(.body(12, weight: .medium)).foregroundStyle(Color.neonCyan)
                }
            }
            Spacer()
            if prospect.phone != nil { Image(systemName: "phone.fill").font(.system(size: 12)).foregroundStyle(Color.neonCyan) }
            if prospect.email != nil { Image(systemName: "envelope.fill").font(.system(size: 12)).foregroundStyle(Color.neonPink) }
        }
        .padding(.vertical, 2)
    }
}

struct ProspectDetailView: View {
    @Environment(AppStore.self) private var store
    let prospect: Prospect
    @State private var tracking = ProspectTracking()
    @State private var loaded = false

    private let pitch = "« Bonjour, je suis [prénom], de Glozz. On lance une appli où les clients réservent un lavage ou un detailing près de chez eux, en atelier ou à domicile. Vous fixez vos prestations, vos prix et vos créneaux. Le client paie dans l'appli et vous êtes payé chaque semaine. L'inscription est gratuite : on prend une commission seulement sur les réservations. Je peux vous envoyer la présentation par e-mail ? »"

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(prospect.name).font(.body(20, weight: .bold))
                    Text([prospect.city, prospect.dept, prospect.region].compactMap { $0 }.joined(separator: " · "))
                        .font(.body(14)).foregroundStyle(Color.inkMuted)
                    if let a = prospect.activity { Text(a).font(.body(14, weight: .semibold)).foregroundStyle(Color.neonCyan) }
                    if let s = prospect.services { Text(s).font(.body(14)).foregroundStyle(Color.ink) }
                    if let i = prospect.info { Text(i).font(.body(13)).foregroundStyle(Color.inkMuted) }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color.card)

            Section("Contacter") {
                if let phone = prospect.phone, let url = URL(string: "tel:\(phone.filter(\.isNumber))") {
                    Link(destination: url) { Label(phone, systemImage: "phone.fill") }
                }
                if let email = prospect.email, let url = URL(string: "mailto:\(email)") {
                    Link(destination: url) { Label(email, systemImage: "envelope.fill") }
                }
                if let insta = prospect.instagram, let url = URL(string: "https://instagram.com/\(insta.replacingOccurrences(of: "@", with: ""))") {
                    Link(destination: url) { Label(insta, systemImage: "camera") }
                }
                if let site = prospect.website, !site.hasSuffix("…"), let url = URL(string: "https://\(site)") {
                    Link(destination: url) { Label(site, systemImage: "globe") }
                }
                if prospect.phone == nil,
                   let url = URL(string: "https://www.google.com/search?q=" + ("\(prospect.name) \(prospect.city ?? "")".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")) {
                    Link(destination: url) { Label("Chercher le numéro sur Google", systemImage: "magnifyingglass") }
                }
            }
            .font(.body(15, weight: .semibold))
            .listRowBackground(Color.card)

            Section("Suivi") {
                Picker("Statut", selection: $tracking.status) {
                    ForEach(ProspectStatus.allCases) { s in
                        Text(s.label).tag(s)
                    }
                }
                Picker("Qui s'en occupe", selection: $tracking.owner) {
                    Text("Personne").tag("")
                    ForEach(store.teamMembers, id: \.self) { Text($0).tag($0) }
                }
                if let d = tracking.contactedAt {
                    LabeledContent("Dernier contact", value: d.frShort)
                }
                TextField("Commentaire (ex. rappeler après 14 h)", text: $tracking.note, axis: .vertical)
                    .lineLimit(2...5)
            }
            .font(.body(15))
            .listRowBackground(Color.card)

            Section("Ce qu'on dit au téléphone (30 s)") {
                Text(pitch).font(.body(14)).foregroundStyle(Color.inkMuted)
            }
            .listRowBackground(Color.card)
        }
        .glozzScreen()
        .navigationTitle("Fiche contact")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            if !loaded { tracking = store.tracking(for: prospect); loaded = true }
        }
        .onChange(of: tracking) { old, new in
            if old.status != new.status && new.status != .aContacter {
                tracking.contactedAt = Date()
            }
            store.setTracking(tracking, for: prospect)
        }
    }
}

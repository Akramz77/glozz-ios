import SwiftUI

private func growthHeader(_ t: String) -> some View {
    Text(t.uppercased()).font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
}

// MARK: - Showroom moderation

struct AdminModerationView: View {
    @Environment(AppStore.self) private var store
    @State private var filter: ModerationStatus = .pending

    var body: some View {
        let posts = store.growth.posts.filter { $0.status == filter }
        List {
            Section {
                Picker("Statut", selection: $filter) {
                    Text("À modérer").tag(ModerationStatus.pending)
                    Text("Publiés").tag(ModerationStatus.approved)
                    Text("Refusés").tag(ModerationStatus.rejected)
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)

            if posts.isEmpty {
                EmptyStateView(icon: "photo.on.rectangle", title: "Rien ici", message: "Les avant/après publiés par les pros arrivent ici avant d'être visibles.")
                    .listRowBackground(Color.clear)
            }
            ForEach(posts) { post in
                Section {
                    PostTile(post: post)
                    Text(store.pro(post.proID)?.name ?? "").font(.body(13, weight: .bold)).foregroundStyle(Color.neonCyan)
                    Text("Vérifier : plaque floutée, aucun visage, aucune adresse visible.")
                        .font(.body(12)).foregroundStyle(Color.inkMuted)
                    HStack {
                        if post.status != .approved {
                            Button("Publier") { store.moderatePost(post.id, .approved) }
                                .foregroundStyle(Color.success)
                        }
                        Spacer()
                        if post.status != .rejected {
                            Button("Refuser") { store.moderatePost(post.id, .rejected) }
                                .foregroundStyle(Color.danger)
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.body(15, weight: .bold))
                }
                .listRowBackground(Color.card)
            }
        }
        .glozzScreen()
        .navigationTitle("Modération")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Announcements

struct AdminAnnouncementsView: View {
    @Environment(AppStore.self) private var store
    @State private var title = ""
    @State private var text = ""
    @State private var audience: AnnouncementAudience = .all

    var body: some View {
        List {
            Section {
                TextField("Titre", text: $title)
                TextField("Message", text: $text, axis: .vertical).lineLimit(2...5)
                Picker("Public", selection: $audience) {
                    ForEach(AnnouncementAudience.allCases) { Text($0.label).tag($0) }
                }
                Button("Publier l'annonce") {
                    store.addAnnouncement(title: title.trimmingCharacters(in: .whitespaces), body: text, audience: audience)
                    title = ""; text = ""
                }
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || text.isEmpty)
                .foregroundStyle(Color.neonPink)
            } header: { growthHeader("Nouvelle annonce") } footer: {
                Text("Affichée en haut de l'accueil client ou du cockpit pro. Chacun peut la masquer.")
            }
            .listRowBackground(Color.card)

            Section {
                if store.growth.announcements.isEmpty {
                    Text("Aucune annonce").foregroundStyle(Color.inkMuted)
                }
                ForEach(store.growth.announcements) { a in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(a.title).font(.body(15, weight: .bold))
                        Text(a.body).font(.body(13)).foregroundStyle(Color.inkMuted)
                        Text("\(a.audience.label) · \(a.date.frShort)").font(.body(11)).foregroundStyle(Color.neonCyan)
                    }
                }
                .onDelete { idx in idx.map { store.growth.announcements[$0].id }.forEach(store.deleteAnnouncement) }
            } header: { growthHeader("En ligne") }
            .listRowBackground(Color.card)
        }
        .font(.body(15))
        .glozzScreen()
        .navigationTitle("Annonces")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Zone Boost / Elite (sold on Glozz Studio web)

struct AdminBoostView: View {
    @Environment(AppStore.self) private var store
    @State private var proID = ""
    @State private var zone = RadarZone.all.first?.id ?? ""
    @State private var level: BoostLevel = .boost

    var body: some View {
        List {
            Section {
                Picker("Pro", selection: $proID) {
                    Text("Choisir").tag("")
                    ForEach(store.activePros) { Text($0.name).tag($0.id) }
                }
                Picker("Zone", selection: $zone) {
                    ForEach(RadarZone.all) { Text($0.name).tag($0.id) }
                }
                Picker("Niveau", selection: $level) {
                    ForEach(BoostLevel.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Button("Activer") {
                    store.addZoneSponsor(proID: proID, zone: zone, level: level)
                }
                .disabled(proID.isEmpty)
                .foregroundStyle(Color.neonPink)
            } header: { growthHeader("Ajouter") } footer: {
                Text("Boost \(store.growth.boostPrice.euros)/mois, Elite \(store.growth.elitePrice.euros)/mois. Vendus sur Glozz Studio (web) ; toujours marqués « Sponsorisé » côté client.")
            }
            .listRowBackground(Color.card)

            Section {
                if store.growth.zoneSponsors.isEmpty {
                    Text("Aucune visibilité active").foregroundStyle(Color.inkMuted)
                }
                ForEach(store.growth.zoneSponsors) { s in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.pro(s.proID)?.name ?? s.proID).font(.body(15, weight: .bold))
                        Text("\(s.level.label) · \(RadarZone.all.first { $0.id == s.zone }?.name ?? s.zone) · depuis le \(s.since.frShort)")
                            .font(.body(12)).foregroundStyle(Color.inkMuted)
                    }
                }
                .onDelete { idx in idx.map { store.growth.zoneSponsors[$0].id }.forEach(store.removeZoneSponsor) }
            } header: { growthHeader("Actives") }
            .listRowBackground(Color.card)
        }
        .font(.body(15))
        .glozzScreen()
        .navigationTitle("Boost / Elite")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Audit log

struct AdminAuditView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            if store.growth.audit.isEmpty {
                EmptyStateView(icon: "list.bullet.rectangle", title: "Journal vide", message: "Chaque action d'administration est enregistrée ici.")
                    .listRowBackground(Color.clear)
            }
            ForEach(store.growth.audit) { e in
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.action).font(.body(14))
                    Text("\(e.actor) · \(e.date.frShort) \(e.date.frTime)").font(.body(11)).foregroundStyle(Color.inkMuted)
                }
                .listRowBackground(Color.card)
            }
        }
        .glozzScreen()
        .navigationTitle("Journal d'audit")
        .navigationBarTitleDisplayMode(.inline)
    }
}

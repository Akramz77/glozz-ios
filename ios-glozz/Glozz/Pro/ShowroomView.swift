import SwiftUI

/// Pro portfolio: before/after posts (client consent required, moderated by Glozz).
struct ShowroomView: View {
    @Environment(AppStore.self) private var store
    var embedded = false
    @State private var publishFor: IdentifiedString?

    private var posts: [ShowroomPost] { store.posts(for: store.currentProID, approvedOnly: false) }
    private var eligible: [Booking] {
        store.bookings(forPro: store.currentProID).filter { b in
            b.status == .done && b.showroomConsent == true && !b.beforePhotos.isEmpty && !b.afterPhotos.isEmpty
                && !store.growth.posts.contains { $0.bookingID == b.id }
        }
    }

    var body: some View {
        if embedded { content } else { NavigationStack { content } }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(posts.filter { $0.status == .approved }.count)").font(.display(40)).foregroundStyle(Color.ink).neonGlow()
                    Text("réalisations publiques").font(.body(15, weight: .semibold)).foregroundStyle(Color.inkMuted)
                }

                if !eligible.isEmpty {
                    SectionTitle(text: "À publier", trailing: "client d'accord")
                    ForEach(eligible) { b in
                        Button { publishFor = IdentifiedString(id: b.id) } label: {
                            HStack(spacing: 12) {
                                PhotoThumb(name: b.afterPhotos.first ?? "", height: 56).frame(width: 56)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(b.serviceNames).font(.body(15, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                                    Text(b.date.frShort).font(.body(13)).foregroundStyle(Color.inkMuted)
                                }
                                Spacer()
                                Image(systemName: "plus.circle.fill").font(.system(size: 24)).foregroundStyle(Color.neonPink)
                            }
                            .padding(12)
                            .neonCard(radius: 16)
                        }
                        .buttonStyle(.plain)
                    }
                }

                SectionTitle(text: "Mes posts")
                if posts.isEmpty {
                    EmptyStateView(icon: "photo.stack", title: "Showroom vide",
                                   message: "Après une prestation, si le client est d'accord, publiez l'avant/après ici.")
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(posts) { p in
                        PostTile(post: p, showStatus: true)
                            .contextMenu {
                                Button("Supprimer", systemImage: "trash", role: .destructive) {
                                    withAnimation { store.deletePost(p.id) }
                                }
                            }
                    }
                }
                Text("Chaque post passe par la modération Glozz. Plaques et visages doivent être floutés ; maintenez un post pour le supprimer.")
                    .font(.body(12)).foregroundStyle(Color.inkMuted)
            }
            .padding(16)
        }
        .glozzScreen()
        .navigationTitle("SHOWROOM")
        .sheet(item: $publishFor) { PublishPostSheet(bookingID: $0.id) }
    }
}

struct PostTile: View {
    let post: ShowroomPost
    var showStatus = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 2) {
                PhotoThumb(name: post.before, height: 110)
                PhotoThumb(name: post.after, height: 110)
            }
            .overlay(alignment: .topLeading) {
                if showStatus {
                    Text(post.status.label).font(.body(10, weight: .heavy)).foregroundStyle(post.status.color)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.black.opacity(0.6), in: .capsule)
                        .padding(6)
                }
            }
            Text(post.caption).font(.body(12)).foregroundStyle(Color.ink).lineLimit(2)
        }
        .padding(8)
        .neonCard(radius: 14)
    }
}

/// Approved posts of a pro, for the client-side pro page.
struct ShowroomStrip: View {
    @Environment(AppStore.self) private var store
    let proID: String

    var body: some View {
        let posts = store.posts(for: proID, approvedOnly: true)
        if !posts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Showroom", trailing: "\(posts.count) avant/après")
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(posts) { PostTile(post: $0).frame(width: 220) }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}

struct PublishPostSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bookingID: String
    @State private var caption = ""
    @State private var writing = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                if let b = store.booking(bookingID) {
                    Section {
                        HStack(spacing: 4) {
                            PhotoThumb(name: b.beforePhotos.first ?? "", height: 140)
                            PhotoThumb(name: b.afterPhotos.first ?? "", height: 140)
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                    }
                    if b.showroomConsent != true {
                        Section {
                            Label("Le client n'a pas autorisé la publication de cette prestation.", systemImage: "hand.raised.fill")
                                .foregroundStyle(Color.warning)
                        }
                    } else {
                        Section {
                            TextField("Ex. Céramique 3 ans sur une Golf 8, brillance miroir", text: $caption, axis: .vertical)
                                .lineLimit(2...4)
                            Button {
                                Task { await suggest(b) }
                            } label: {
                                HStack {
                                    Label(writing ? "Rédaction…" : "Proposer une légende (IA)", systemImage: "sparkles")
                                    if writing { Spacer(); ProgressView() }
                                }
                            }
                            .disabled(writing)
                            if let message {
                                Text(message).font(.body(12)).foregroundStyle(Color.danger)
                            }
                        } header: { Text("Légende") } footer: {
                            Text("Seuls les noms des prestations sont envoyés à l'IA, jamais les photos. Le post est vérifié par Glozz avant d'être visible.")
                        }
                    }
                }
            }
            .font(.body(15))
            .scrollContentBackground(.hidden)
            .background(NeonBackground())
            .navigationTitle("Publier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Publier") {
                        if store.publishPost(bookingID: bookingID, caption: caption.trimmingCharacters(in: .whitespacesAndNewlines)) {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            dismiss()
                        } else {
                            message = "Publication impossible (accord du client ou photos manquants, ou déjà publié)."
                        }
                    }
                    .disabled(caption.trimmingCharacters(in: .whitespaces).count < 3 || store.booking(bookingID)?.showroomConsent != true)
                }
            }
        }
    }

    private func suggest(_ b: Booking) async {
        writing = true
        message = nil
        do {
            caption = try await AIService.caption(services: "\(b.serviceNames) sur \(b.vehicleSize.label.lowercased())", before: nil, after: nil)
        } catch {
            message = error.localizedDescription
        }
        writing = false
    }
}

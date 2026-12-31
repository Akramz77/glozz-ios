import SwiftUI

/// Interactive before/after slider, then a shareable 9:16 reel (plates blurred).
struct GlowRevealView: View {
    @Environment(AppStore.self) private var store
    let before: String
    let after: String
    let bookingID: String
    var canShare: Bool = true

    @State private var split: CGFloat = 0.5
    @State private var revealed = false
    @State private var reelURL: URL?
    @State private var making = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("GLOW").font(.display(26)).foregroundStyle(Color.ink).neonGlow()
                Text("reveal").font(.script(28)).foregroundStyle(Color.neonPink)
                Spacer()
                Text("Glissez").font(.body(12, weight: .semibold)).foregroundStyle(Color.inkMuted)
            }
            slider
            if canShare { reelControls }
        }
        .padding(16)
        .neonCard(strong: true)
        .onAppear {
            guard !revealed else { return }
            revealed = true
            split = 0.92
            withAnimation(.spring(response: 1.1, dampingFraction: 0.75).delay(0.3)) { split = 0.5 }
        }
    }

    private var slider: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                PhotoThumb(name: after, height: 240)
                PhotoThumb(name: before, height: 240)
                    .mask(alignment: .leading) { Rectangle().frame(width: max(0, w * split)) }
                Rectangle()
                    .fill(LinearGradient.signature)
                    .frame(width: 3)
                    .shadow(color: .neonCyan, radius: 8)
                    .offset(x: w * split - 1.5)
                Circle()
                    .fill(Color.white)
                    .frame(width: 34, height: 34)
                    .overlay(Image(systemName: "arrow.left.and.right").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.night))
                    .shadow(color: .neonPink.opacity(0.6), radius: 10)
                    .offset(x: w * split - 17)
                HStack {
                    tag("AVANT")
                    Spacer()
                    tag("APRÈS")
                }
                .padding(10)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                split = min(1, max(0, v.location.x / w))
            })
            .sensoryFeedback(.selection, trigger: split > 0.5)
        }
        .frame(height: 240)
        .clipShape(.rect(cornerRadius: 14))
        .accessibilityElement()
        .accessibilityLabel("Comparaison avant et après")
        .accessibilityAdjustableAction { dir in
            split = dir == .increment ? min(1, split + 0.1) : max(0, split - 0.1)
        }
    }

    private func tag(_ t: String) -> some View {
        Text(t).font(.body(11, weight: .heavy)).foregroundStyle(Color.ink)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(.black.opacity(0.45), in: .capsule)
    }

    @ViewBuilder private var reelControls: some View {
        if let reelURL {
            ShareLink(item: reelURL, preview: SharePreview("Mon avant/après Glozz", image: Image(systemName: "play.rectangle.fill"))) {
                Label("Partager mon reel", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GradientButtonStyle())
            .simultaneousGesture(TapGesture().onEnded { award() })
            Text("Plaques floutées automatiquement. +\(GlowPointsRule.reel) points au premier partage.")
                .font(.body(12)).foregroundStyle(Color.inkMuted)
        } else {
            Button {
                Task { await makeReel() }
            } label: {
                HStack(spacing: 8) {
                    if making { ProgressView().tint(Color.night) }
                    Text(making ? "Création du reel…" : "Créer mon reel 9:16")
                }
            }
            .buttonStyle(GradientButtonStyle(enabled: !making))
            .disabled(making)
            if let error {
                Text(error).font(.body(12, weight: .semibold)).foregroundStyle(Color.danger)
            }
        }
    }

    private func makeReel() async {
        guard let b = PhotoStore.uiImage(before), let a = PhotoStore.uiImage(after) else {
            error = "Photos introuvables sur ce téléphone."
            return
        }
        making = true
        error = nil
        let caption = store.booking(bookingID)?.serviceNames ?? ""
        do {
            let url = try await ReelMaker.make(before: b, after: a, caption: caption)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.snappy) { reelURL = url }
        } catch {
            self.error = error.localizedDescription
        }
        making = false
    }

    private func award() {
        guard store.role == .client else { return }
        let key = "glozz.reelShared.\(bookingID)"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        store.reelShared(bookingID: bookingID)
    }
}

/// Pro-only private rating of the client (never shown to the client).
struct PrivateClientNoteCard: View {
    @Environment(AppStore.self) private var store
    let booking: Booking
    @State private var rating = 0
    @State private var note = ""
    @State private var saved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Note privée du client", systemImage: "lock.fill")
                    .font(.body(15, weight: .bold)).foregroundStyle(Color.ink)
                Spacer()
                if store.isReliable(booking.clientID) {
                    Text("Client fiable").font(.body(11, weight: .heavy)).foregroundStyle(Color.success)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.success.opacity(0.14), in: .capsule)
                }
            }
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { i in
                    Button {
                        rating = i
                        saved = false
                    } label: {
                        Image(systemName: i <= rating ? "star.fill" : "star")
                            .font(.system(size: 24))
                            .foregroundStyle(i <= rating ? Color.neonPink : Color.inkMuted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(i) étoile\(i > 1 ? "s" : "")")
                }
            }
            .sensoryFeedback(.selection, trigger: rating)
            TextField("Ex. ponctuel, clés prêtes, accès facile", text: $note, axis: .vertical)
                .lineLimit(1...3)
                .font(.body(14))
                .padding(10)
                .background(Color.cardHigh, in: .rect(cornerRadius: 10))
                .onChange(of: note) { _, _ in saved = false }
            Button(saved ? "Enregistrée" : "Enregistrer") {
                store.setPrivateNote(booking.id, rating: rating, note: note)
                saved = true
            }
            .font(.body(15, weight: .bold))
            .foregroundStyle(saved ? Color.success : Color.neonCyan)
            .disabled(rating == 0)
            Text("Visible uniquement par les pros Glozz. Aide à repérer les clients fiables.")
                .font(.body(12)).foregroundStyle(Color.inkMuted)
        }
        .padding(16)
        .neonCard()
        .onAppear {
            rating = booking.proPrivateRating ?? 0
            note = booking.proPrivateNote ?? ""
            saved = booking.proPrivateRating != nil
        }
    }
}

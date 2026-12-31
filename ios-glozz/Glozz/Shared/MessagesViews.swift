import SwiftUI

struct MessagesListView: View {
    @Environment(AppStore.self) private var store
    let perspective: Perspective
    /// Pushed inside another navigation stack (from a toolbar button).
    var embedded = false

    private var threads: [(ChatThread, Booking)] {
        store.threads.compactMap { t in
            guard let b = store.bookings.first(where: { $0.id == t.bookingID }) else { return nil }
            let mine = perspective == .client ? b.clientID == store.currentClientID : b.proID == store.currentProID
            return mine ? (t, b) : nil
        }
        .sorted { ($0.0.messages.last?.date ?? .distantPast) > ($1.0.messages.last?.date ?? .distantPast) }
    }

    var body: some View {
        if embedded {
            list
        } else {
            NavigationStack { list }
        }
    }

    private var list: some View {
        List {
            if threads.isEmpty {
                EmptyStateView(icon: "bubble.left.and.bubble.right", title: "Aucune conversation",
                               message: "Les échanges liés à vos réservations apparaîtront ici.")
                    .listRowBackground(Color.clear)
            }
            ForEach(threads, id: \.0.id) { thread, booking in
                NavigationLink {
                    ChatView(bookingID: thread.bookingID, perspective: perspective)
                } label: {
                    row(thread, booking)
                }
                .listRowBackground(Color.card)
            }
        }
        .glozzScreen()
        .navigationTitle("MESSAGES")
    }

    private func row(_ thread: ChatThread, _ booking: Booking) -> some View {
        let title = perspective == .client ? (store.pro(booking.proID)?.name ?? "") : (store.client(booking.clientID)?.shortName ?? "")
        let last = thread.messages.last
        return HStack(spacing: 12) {
            if perspective == .client, let p = store.pro(booking.proID) {
                ProAvatar(pro: p, size: 48)
            } else {
                Circle().fill(LinearGradient.signatureDiagonal).frame(width: 48, height: 48)
                    .overlay(Text(String(title.prefix(1))).font(.display(24)).foregroundStyle(Color.night))
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(title).font(.body(16, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                    Spacer()
                    if let d = last?.date {
                        Text(d.formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR"))))
                            .font(.body(12)).foregroundStyle(Color.inkMuted)
                    }
                }
                Text(booking.serviceNames).font(.body(13, weight: .medium)).foregroundStyle(Color.neonCyan).lineLimit(1)
                Text(last?.text ?? "").font(.body(14)).foregroundStyle(Color.inkMuted).lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ChatView: View {
    @Environment(AppStore.self) private var store
    let bookingID: String
    let perspective: Perspective
    @State private var draft = ""
    @FocusState private var focused: Bool

    private var me: Sender { perspective == .pro ? .pro : .client }
    private var messages: [ChatMessage] { store.thread(for: bookingID)?.messages ?? [] }
    private var booking: Booking? { store.bookings.first { $0.id == bookingID } }

    private var title: String {
        guard let b = booking else { return "Conversation" }
        return perspective == .pro ? (store.client(b.clientID)?.shortName ?? "") : (store.pro(b.proID)?.name ?? "")
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    if let b = booking {
                        Text("\(b.serviceNames) · \(b.date.frShort) \(b.date.frTime)")
                            .font(.body(13, weight: .semibold)).foregroundStyle(Color.inkMuted)
                            .multilineTextAlignment(.center)
                            .padding(.top, 8)
                        Label("Restez sur Glozz : numéros et e-mails sont masqués automatiquement.", systemImage: "lock.shield")
                            .font(.body(12, weight: .medium)).foregroundStyle(Color.inkMuted.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .padding(.bottom, 8)
                    }
                    ForEach(messages) { m in
                        bubble(m).id(m.id)
                    }
                }
                .padding(16)
            }
            .defaultScrollAnchor(.bottom)
            .onChange(of: messages.count) { _, _ in
                withAnimation { proxy.scrollTo(messages.last?.id, anchor: .bottom) }
            }
        }
        .safeAreaInset(edge: .bottom) { composer }
        .glozzScreen()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    @ViewBuilder private func bubble(_ m: ChatMessage) -> some View {
        if m.sender == .system {
            Label(m.text, systemImage: "info.circle")
                .font(.body(13, weight: .medium))
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color.card, in: .capsule)
                .frame(maxWidth: .infinity)
        } else {
            let mine = m.sender == me
            HStack {
                if mine { Spacer(minLength: 50) }
                VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                    Text(m.text)
                        .font(.body(16, weight: .medium))
                        .foregroundStyle(mine ? Color.night : Color.ink)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background {
                            if mine {
                                RoundedRectangle(cornerRadius: 18).fill(LinearGradient.signature)
                            } else {
                                RoundedRectangle(cornerRadius: 18).fill(Color.cardHigh)
                            }
                        }
                    Text(m.date.frTime).font(.body(11)).foregroundStyle(Color.inkMuted)
                }
                if !mine { Spacer(minLength: 50) }
            }
        }
    }

    private var composer: some View {
        HStack(spacing: 10) {
            TextField("Votre message", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .font(.body(16))
                .focused($focused)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(Color.card, in: .rect(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(LinearGradient.signature.opacity(0.4), lineWidth: 1))
            Button {
                send()
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.night)
                    .frame(width: 44, height: 44)
                    .background(LinearGradient.signatureDiagonal, in: .circle)
            }
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Envoyer")
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        store.send(text, in: bookingID, as: me)
        draft = ""
    }
}

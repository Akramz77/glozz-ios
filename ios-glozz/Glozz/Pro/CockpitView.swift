import SwiftUI

/// Pro home: availability, today's numbers, Trust Score, next mission and incoming requests.
struct CockpitView: View {
    @Environment(AppStore.self) private var store
    @State private var until = Date().addingTimeInterval(3 * 3600)
    @State private var availabilityError: String?
    @State private var incoming: IdentifiedString?
    @State private var seen: Set<String> = []

    private var mine: [Booking] { store.bookings(forPro: store.currentProID) }
    private var pending: [Booking] { mine.filter { $0.status == .pending }.sorted { $0.createdAt > $1.createdAt } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let pro = store.currentPro {
                        ForEach(store.announcements(for: .pros)) { AnnouncementCard(announcement: $0) }
                        header(pro)
                        availability(pro)
                        if !pending.isEmpty { requestsBanner }
                        kpis(pro)
                        nextMission
                        trust(pro)
                        NavigationLink { ProRevenueView() } label: {
                            HStack {
                                Label("Revenus et virements", systemImage: "eurosign.circle.fill")
                                    .font(.body(16, weight: .bold)).foregroundStyle(Color.ink)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Color.inkMuted)
                            }
                            .padding(16)
                            .neonCard()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .glozzScreen()
            .navigationTitle("COCKPIT")
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .pro) }
        }
        .fullScreenCover(item: $incoming) { item in
            IncomingMissionView(bookingID: item.id)
        }
        .onAppear { presentNewRequest() }
        .onChange(of: pending.map(\.id)) { _, _ in presentNewRequest() }
    }

    private func presentNewRequest() {
        guard incoming == nil, store.currentPro?.status == .active,
              let next = pending.first(where: { !seen.contains($0.id) && Date().timeIntervalSince($0.createdAt) < 3600 }) else { return }
        seen.insert(next.id)
        incoming = IdentifiedString(id: next.id)
    }

    private func header(_ pro: ProProfile) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if pro.status == .suspended {
                Label("Compte suspendu : vous ne recevez plus de demandes. Voir Profil pour contester.", systemImage: "exclamationmark.octagon.fill")
                    .font(.body(14, weight: .bold)).foregroundStyle(Color.danger)
            }
            HStack(spacing: 12) {
                ProAvatar(pro: pro, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Salut").font(.body(17, weight: .semibold)).foregroundStyle(Color.inkMuted)
                        Text(pro.manager.split(separator: " ").first.map(String.init) ?? pro.name)
                            .font(.script(26)).foregroundStyle(Color.neonPink)
                    }
                    RatingsLine(pro: pro)
                }
                Spacer()
            }
        }
    }

    private func availability(_ pro: ProProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(get: { pro.availableNow }, set: { on in
                availabilityError = store.setAvailableNow(on, until: until)
                if availabilityError != nil { UINotificationFeedbackGenerator().notificationOccurred(.error) }
            })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(pro.availableNow ? "DISPO MAINTENANT" : "PAS DISPO MAINTENANT")
                        .font(.display(24))
                        .foregroundStyle(pro.availableNow ? Color.success : Color.inkMuted)
                    Text(pro.availableNow
                         ? "Jusqu'à \(pro.availableUntil?.frTime ?? "—") · reçoit les demandes « au plus vite »"
                         : "Les clients pressés vous voient en premier")
                        .font(.body(12)).foregroundStyle(Color.inkMuted)
                }
            }
            .tint(.success)
            .disabled(pro.status != .active)
            .sensoryFeedback(.impact, trigger: pro.availableNow)
            if !pro.availableNow {
                DatePicker("Jusqu'à", selection: $until, in: Date()..., displayedComponents: .hourAndMinute)
                    .font(.body(15, weight: .semibold))
            }
            if let availabilityError {
                Label(availabilityError, systemImage: "exclamationmark.shield.fill")
                    .font(.body(13, weight: .semibold)).foregroundStyle(Color.danger)
            } else if !pro.rcProValid {
                Label("RC Pro requise pour passer dispo (Profil).", systemImage: "shield.slash")
                    .font(.body(12)).foregroundStyle(Color.warning)
            }
        }
        .padding(16)
        .neonCard(strong: pro.availableNow)
    }

    private var requestsBanner: some View {
        Button {
            if let b = pending.first { incoming = IdentifiedString(id: b.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell.badge.fill").font(.system(size: 22)).foregroundStyle(Color.neonPink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(pending.count) NOUVELLE\(pending.count > 1 ? "S" : "") DEMANDE\(pending.count > 1 ? "S" : "")")
                        .font(.display(22)).foregroundStyle(Color.ink)
                    Text("Touchez pour voir le gain et répondre").font(.body(13)).foregroundStyle(Color.inkMuted)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Color.inkMuted)
            }
            .padding(16)
            .background(Color.neonPink.opacity(0.12), in: .rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.neonPink.opacity(0.6), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func kpis(_ pro: ProProfile) -> some View {
        let monthDone = mine.filter { $0.status == .done && $0.date >= store.startOfMonth }
        let net = monthDone.reduce(0) { $0 + store.proNet(of: $1) }
        let today = mine.filter { Calendar.current.isDateInToday($0.date) && $0.status.isActive && $0.status != .pending }
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            tile(net.euros, "net ce mois", glow: true)
            tile("\(monthDone.count)", "missions ce mois")
            tile("\(today.count)", "aujourd'hui")
            tile(pro.reviewCount > 0 ? String(format: "%.1f", pro.rating).replacingOccurrences(of: ".", with: ",") : "—", "note clients")
        }
    }

    private func tile(_ value: String, _ label: String, glow: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.display(30)).foregroundStyle(Color.ink)
                .shadow(color: glow ? Color.neonCyan.opacity(0.55) : .clear, radius: 10)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.body(13)).foregroundStyle(Color.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .neonCard(radius: 16)
    }

    @ViewBuilder private var nextMission: some View {
        let next = mine.filter { [.accepted, .enRoute, .arrived, .inProgress].contains($0.status) }.sorted { $0.date < $1.date }.first
        SectionTitle(text: "Prochaine mission")
        if let b = next {
            NavigationLink(value: b.id) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(b.date.frTime).font(.display(30)).foregroundStyle(Color.ink)
                        Text(Calendar.current.isDateInToday(b.date) ? "aujourd'hui" : b.date.frShort)
                            .font(.body(14)).foregroundStyle(Color.inkMuted)
                        Spacer()
                        StatusBadge(status: b.status)
                    }
                    Text(b.serviceNames).font(.body(16, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                    Text("\(store.client(b.clientID)?.shortName ?? "") · \(b.vehicle)").font(.body(13)).foregroundStyle(Color.inkMuted).lineLimit(1)
                }
                .padding(16)
                .neonCard()
            }
            .buttonStyle(.plain)
        } else {
            Text("Aucune mission prévue. Passez « Dispo maintenant » ou regardez le Radar.")
                .font(.body(14)).foregroundStyle(Color.inkMuted)
        }
    }

    private func trust(_ pro: ProProfile) -> some View {
        let t = store.trust(pro)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(Color.cardHigh, lineWidth: 9)
                    Circle().trim(from: 0, to: CGFloat(t.score) / 100)
                        .stroke(LinearGradient.signatureDiagonal, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(t.score)").font(.display(30)).foregroundStyle(Color.ink)
                }
                .frame(width: 82, height: 82)
                VStack(alignment: .leading, spacing: 4) {
                    Text("TRUST SCORE").font(.display(22)).foregroundStyle(Color.ink)
                    Text("Influence votre classement. Refuser une mission ne le baisse jamais.")
                        .font(.body(13)).foregroundStyle(Color.inkMuted)
                }
            }
            bar("Note clients", t.rating, "40 %")
            bar("Ponctualité", t.punctuality, "25 %")
            bar("Photos avant/après", t.photos, "20 %")
            bar("Sans litige", t.disputes, "15 %")
        }
        .padding(16)
        .neonCard()
    }

    private func bar(_ label: String, _ value: Double, _ weight: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.body(13, weight: .semibold)).foregroundStyle(Color.ink)
                Text(weight).font(.body(11)).foregroundStyle(Color.inkMuted)
                Spacer()
                Text("\(Int((value * 100).rounded())) %").font(.body(13, weight: .bold)).foregroundStyle(Color.ink)
            }
            GeometryReader { g in
                Capsule().fill(Color.cardHigh)
                    .overlay(alignment: .leading) {
                        Capsule().fill(LinearGradient.signature).frame(width: g.size.width * min(1, max(0, value)))
                    }
            }
            .frame(height: 6)
        }
    }
}

/// Admin announcement shown at the top of a home screen.
struct AnnouncementCard: View {
    @Environment(AppStore.self) private var store
    let announcement: Announcement

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "megaphone.fill").foregroundStyle(Color.neonCyan)
            VStack(alignment: .leading, spacing: 3) {
                Text(announcement.title).font(.body(15, weight: .bold)).foregroundStyle(Color.ink)
                Text(announcement.body).font(.body(13)).foregroundStyle(Color.inkMuted)
            }
            Spacer()
            Button {
                withAnimation(.snappy) { store.dismissAnnouncement(announcement.id) }
            } label: {
                Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.inkMuted)
            }
            .accessibilityLabel("Masquer l'annonce")
        }
        .padding(14)
        .neonCard(radius: 16)
    }
}

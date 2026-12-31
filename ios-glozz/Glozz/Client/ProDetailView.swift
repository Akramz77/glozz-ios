import SwiftUI

/// Step 5: the pro's page — services, prices, products, techniques — and a cart.
struct ProDetailView: View {
    @Environment(AppStore.self) private var store
    let proID: String
    let request: BookingRequest
    @State private var cart: [String] = []
    @State private var showCheckout = false
    @State private var expanded: String?

    var body: some View {
        if let pro = store.pro(proID) {
            content(pro)
        } else {
            EmptyStateView(icon: "person.slash", title: "Pro introuvable", message: "Ce professionnel n'est plus disponible.")
        }
    }

    private func content(_ pro: ProProfile) -> some View {
        let total = pro.total(for: cart, size: request.size)
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(pro)
                badges(pro)
                trustRow(pro)
                ShowroomStrip(proID: pro.id)
                SectionTitle(text: "Prestations", trailing: request.size.label)
                VStack(spacing: 10) {
                    ForEach(pro.offers) { offer in
                        if let s = store.service(offer.serviceID) {
                            offerRow(pro, offer, s)
                        }
                    }
                }
                reviews(pro)
                VStack(alignment: .leading, spacing: 6) {
                    Text("ANNULATION · \(pro.policy.label.uppercased())").font(.display(20)).foregroundStyle(Color.ink)
                    Text("Gratuite pendant \(Int(AppStore.freeCancelMinutes)) min après la réservation. \(pro.policy.summary)")
                        .font(.body(14)).foregroundStyle(Color.inkMuted)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .neonCard()
            }
            .padding(16)
            .padding(.bottom, 20)
        }
        .glozzScreen()
        .navigationTitle(pro.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(cart.count) prestation\(cart.count > 1 ? "s" : "") · \(pro.duration(for: cart).durationLabel)")
                        .font(.body(13, weight: .semibold)).foregroundStyle(Color.inkMuted)
                    PriceTag(amount: total, size: 18)
                }
                Button("Réserver") { showCheckout = true }
                    .buttonStyle(GradientButtonStyle(enabled: !cart.isEmpty))
                    .disabled(cart.isEmpty)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
        .sheet(isPresented: $showCheckout) {
            var r = request
            r.serviceIDs = cart
            return CheckoutSheet(pro: pro, request: r)
                .presentationDetents([.large])
                .presentationBackground(Color.night)
        }
        .onAppear {
            if cart.isEmpty { cart = request.serviceIDs.filter(pro.serviceIDs.contains) }
        }
        .sensoryFeedback(.selection, trigger: cart)
    }

    private func header(_ pro: ProProfile) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ProAvatar(pro: pro, size: 72)
            VStack(alignment: .leading, spacing: 5) {
                if pro.sponsored {
                    Text("Sponsorisé").font(.body(11, weight: .bold)).foregroundStyle(Color.neonPink)
                }
                Text(pro.name.uppercased()).font(.display(28)).foregroundStyle(Color.ink).neonGlow()
                RatingsLine(pro: pro)
                Text("\(pro.mode.label) · Paris \(pro.district) · \(String(format: "%.1f", pro.distanceKm(from: SeedData.clientHome)).replacingOccurrences(of: ".", with: ",")) km")
                    .font(.body(13, weight: .medium)).foregroundStyle(Color.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(BioFooter(bio: pro.bio))
    }

    private func trustRow(_ pro: ProProfile) -> some View {
        let t = store.trust(pro)
        return HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text("\(t.score)").font(.display(30)).foregroundStyle(Color.ink).neonGlow(.neonCyan)
                Text("TRUST").font(.body(10, weight: .heavy)).foregroundStyle(Color.inkMuted).tracking(1.5)
            }
            .frame(width: 64)
            VStack(alignment: .leading, spacing: 4) {
                trustLine("Ponctualité", t.punctuality)
                trustLine("Photos avant/après", t.photos)
                trustLine("Sans litige", t.disputes)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .neonCard()
    }

    private func trustLine(_ label: String, _ v: Double) -> some View {
        HStack {
            Text(label).font(.body(12)).foregroundStyle(Color.inkMuted)
            Spacer()
            Text("\(Int((v * 100).rounded())) %").font(.body(12, weight: .bold)).foregroundStyle(Color.ink)
        }
    }

    private func badges(_ pro: ProProfile) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                if pro.rcProValid { badge("checkmark.shield.fill", "RC Pro vérifiée", .success) }
                if pro.waterless { badge("drop.degreesign.slash", "Lavage sans eau", .neonCyan) }
                if pro.availableNow { badge("bolt.fill", "Dispo maintenant", .success) }
                badge("person.badge.shield.checkmark", "SIRET vérifié", .neonCyan)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func badge(_ icon: String, _ text: String, _ color: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.body(12, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(color.opacity(0.12), in: .capsule)
    }

    private func offerRow(_ pro: ProProfile, _ offer: ProOffer, _ s: ServiceItem) -> some View {
        let inCart = cart.contains(s.id)
        let open = expanded == s.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(s.image).resizable().scaledToFill().frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(s.name).font(.body(16, weight: .bold)).foregroundStyle(Color.ink)
                    Text(offer.durationMinutes.durationLabel).font(.body(13)).foregroundStyle(Color.inkMuted)
                }
                Spacer(minLength: 4)
                PriceTag(amount: pro.price(for: s.id, size: request.size) ?? offer.price, size: 15)
                Button {
                    withAnimation(.snappy) {
                        if inCart { cart.removeAll { $0 == s.id } } else { cart.append(s.id) }
                    }
                } label: {
                    Image(systemName: inCart ? "checkmark" : "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(inCart ? Color.night : Color.ink)
                        .frame(width: 36, height: 36)
                        .background {
                            if inCart { Circle().fill(LinearGradient.signatureDiagonal) } else { Circle().fill(Color.cardHigh) }
                        }
                }
                .accessibilityLabel(inCart ? "Retirer du panier" : "Ajouter au panier")
            }
            if open {
                VStack(alignment: .leading, spacing: 6) {
                    Text(s.summary).font(.body(14)).foregroundStyle(Color.inkMuted)
                    if !offer.products.isEmpty && offer.products != "—" {
                        detail("flask.fill", s.productRequired ? "Produit (précisé par le pro)" : "Produits", offer.products)
                    }
                    if !offer.technique.isEmpty { detail("wand.and.stars", "Technique", offer.technique) }
                    FlowChips(items: s.includes)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(12)
        .neonCard(strong: inCart)
        .contentShape(.rect)
        .onTapGesture { withAnimation(.snappy) { expanded = open ? nil : s.id } }
    }

    private func detail(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).foregroundStyle(Color.neonCyan).font(.system(size: 12)).frame(width: 16)
            Text("\(label) : ").font(.body(13, weight: .bold)).foregroundStyle(Color.ink)
                + Text(value).font(.body(13)).foregroundStyle(Color.ink)
        }
    }

    @ViewBuilder private func reviews(_ pro: ProProfile) -> some View {
        let list = store.bookings(forPro: pro.id).filter { $0.review != nil }.suffix(3)
        if !list.isEmpty {
            SectionTitle(text: "Avis Glozz")
            ForEach(Array(list)) { b in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 2) {
                        ForEach(1...5, id: \.self) { i in
                            Image(systemName: i <= (b.rating ?? 0) ? "star.fill" : "star").font(.system(size: 11)).foregroundStyle(Color.neonPink)
                        }
                        Spacer()
                        Text(store.client(b.clientID)?.shortName ?? "").font(.body(12, weight: .semibold)).foregroundStyle(Color.inkMuted)
                    }
                    Text("« \(b.review ?? "") »").font(.body(14)).foregroundStyle(Color.ink)
                }
                .padding(12)
                .neonCard()
            }
        }
    }
}

private struct BioFooter: ViewModifier {
    let bio: String
    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content
            Text(bio).font(.body(15)).foregroundStyle(Color.inkMuted)
        }
    }
}

/// Step 6: payment (held until the service is validated).
struct CheckoutSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.clientTab) private var clientTab

    let pro: ProProfile
    @State var request: BookingRequest
    @State private var useCredit = true
    @State private var consent = false
    @State private var recurrence: Recurrence = .none
    @State private var phase: Phase = .form

    enum Phase { case form, paying, done }

    init(pro: ProProfile, request: BookingRequest) {
        self.pro = pro
        _request = State(initialValue: request)
    }

    private var client: ClientProfile? { store.currentClient }
    private var price: Double { pro.total(for: request.serviceIDs, size: request.size) }
    private var credit: Double { useCredit ? min(client?.credit ?? 0, price) : 0 }
    private var total: Double { price - credit }
    private var effectiveDate: Date { request.asap ? Date().addingTimeInterval(3600) : request.date }
    private var isBusiness: Bool { client?.isBusiness ?? false }
    /// Execution before the end of the 14-day withdrawal period needs explicit consent (individuals).
    private var consentNeeded: Bool { !isBusiness && effectiveDate < Date().addingTimeInterval(14 * 86400) }
    private var slotFree: Bool { request.asap || store.isFree(pro, at: request.date, minutes: pro.duration(for: request.serviceIDs)) }
    private var canConfirm: Bool { !request.serviceIDs.isEmpty && (!consentNeeded || consent) && slotFree }

    var body: some View {
        NavigationStack {
            Group {
                if phase == .done { success } else { form }
            }
            .background(NeonBackground())
            .navigationTitle(phase == .done ? "" : "Paiement")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if phase != .done {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fermer", systemImage: "xmark") { dismiss() }
                    }
                }
            }
        }
        .interactiveDismissDisabled(phase == .paying)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    ProAvatar(pro: pro, size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pro.name).font(.body(17, weight: .bold)).foregroundStyle(Color.ink)
                        Text("\(request.location == .atelier || pro.mode == .atelier ? "En atelier" : "À domicile") · \(pro.duration(for: request.serviceIDs).durationLabel)")
                            .font(.body(14)).foregroundStyle(Color.inkMuted)
                    }
                }

                VStack(spacing: 0) {
                    if request.asap {
                        row("bolt.fill", "Au plus vite", "Le pro confirme l'heure d'arrivée")
                    } else {
                        DatePicker(selection: $request.date, in: Date().addingTimeInterval(7200)...) {
                            Label("Créneau", systemImage: "calendar").foregroundStyle(Color.ink)
                        }
                        .font(.body(16, weight: .semibold))
                        .environment(\.locale, Locale(identifier: "fr_FR"))
                        .padding(14)
                        if !slotFree {
                            Text("Ce pro est déjà pris à cette heure, choisissez un autre créneau.")
                                .font(.body(13, weight: .semibold)).foregroundStyle(Color.warning)
                                .padding(.horizontal, 14).padding(.bottom, 10)
                        }
                    }
                    divider
                    row("car", "\(request.vehicleName) \(request.plate.isEmpty ? "" : "· \(request.plate)")", request.size.label)
                    divider
                    row(pro.mode == .atelier || request.location == .atelier ? "building.2" : "mappin.and.ellipse",
                        pro.mode == .atelier || request.location == .atelier ? "Atelier \(pro.name)" : request.address,
                        pro.mode == .atelier || request.location == .atelier ? "Paris \(pro.district)" : request.parking.label)
                    divider
                    Picker(selection: $recurrence) {
                        ForEach(Recurrence.allCases) { Text($0.label).tag($0) }
                    } label: {
                        Label("Récurrence", systemImage: "arrow.trianglehead.2.clockwise").foregroundStyle(Color.ink)
                    }
                    .tint(.neonCyan)
                    .font(.body(16, weight: .semibold))
                    .padding(14)
                }
                .neonCard()

                VStack(spacing: 0) {
                    ForEach(request.serviceIDs, id: \.self) { sid in
                        HStack {
                            Text(store.service(sid)?.name ?? sid).font(.body(15, weight: .medium)).foregroundStyle(Color.ink)
                            Spacer()
                            Text((pro.price(for: sid, size: request.size) ?? 0).euros).font(.body(15, weight: .semibold)).foregroundStyle(Color.ink)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                    }
                    if (client?.credit ?? 0) > 0 {
                        Toggle(isOn: $useCredit) {
                            Text("Utiliser mon crédit (\((client?.credit ?? 0).euros))").font(.body(15, weight: .medium)).foregroundStyle(Color.ink)
                        }
                        .tint(.neonPink)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        if credit > 0 {
                            HStack {
                                Text("Crédit Glozz").font(.body(15)).foregroundStyle(Color.success)
                                Spacer()
                                Text("−" + credit.euros).font(.body(15, weight: .semibold)).foregroundStyle(Color.success)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 6)
                        }
                    }
                    divider
                    HStack {
                        Text("Total").font(.body(17, weight: .bold)).foregroundStyle(Color.ink)
                        Spacer()
                        PriceTag(amount: total, size: 18)
                    }
                    .padding(14)
                }
                .neonCard()

                if consentNeeded {
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        consent.toggle()
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: consent ? "checkmark.square.fill" : "square")
                                .font(.system(size: 22))
                                .foregroundStyle(consent ? Color.neonCyan : Color.inkMuted)
                            Text("Je demande que la prestation soit réalisée avant la fin du délai de rétractation de 14 jours. Une fois entièrement réalisée, je ne pourrai plus me rétracter.")
                                .font(.body(13, weight: .medium)).foregroundStyle(Color.ink)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Label("Paiement retenu : le pro n'est payé qu'après la prestation, une fois validée par vous (ou 48 h après sans réclamation).", systemImage: "lock.shield")
                    Label("Annulation gratuite 15 min, puis politique \(pro.policy.label.lowercased()) : \(pro.policy.summary)", systemImage: "calendar.badge.clock")
                    Label("Une facture vous est envoyée automatiquement.", systemImage: "doc.text")
                }
                .font(.body(13, weight: .medium))
                .foregroundStyle(Color.inkMuted)

                Button {
                    confirm()
                } label: {
                    if phase == .paying {
                        ProgressView().tint(Color.night)
                    } else {
                        Text("Payer \(total.euros)")
                    }
                }
                .buttonStyle(GradientButtonStyle(enabled: canConfirm))
                .disabled(!canConfirm || phase == .paying)
            }
            .padding(16)
        }
    }

    private var divider: some View { Divider().overlay(Color.white.opacity(0.08)) }

    private func row(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.neonCyan).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body(16, weight: .semibold)).foregroundStyle(Color.ink).lineLimit(2)
                Text(subtitle).font(.body(13)).foregroundStyle(Color.inkMuted)
            }
            Spacer()
        }
        .padding(14)
    }

    private var success: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle().fill(LinearGradient.signatureDiagonal).frame(width: 110, height: 110).blur(radius: 30).opacity(0.7)
                Circle().strokeBorder(LinearGradient.signatureDiagonal, lineWidth: 3).frame(width: 110, height: 110)
                Image(systemName: "checkmark")
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .symbolEffect(.bounce, value: phase == .done)
            }
            Text("C'EST RÉSERVÉ").font(.display(42)).foregroundStyle(Color.ink).neonGlow()
            Text("impeccable").font(.script(34)).foregroundStyle(Color.neonPink).neonGlow(.neonPink).padding(.top, -16)
            Text("\(pro.name)\n\(request.asap ? "Au plus vite" : "\(request.date.frDay) à \(request.date.frTime)")")
                .font(.body(16, weight: .medium))
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)
            Text("Le pro va confirmer votre demande. Votre paiement reste bloqué jusqu'à la fin de la prestation.")
                .font(.body(14)).foregroundStyle(Color.inkMuted).multilineTextAlignment(.center).padding(.horizontal, 24)
            Spacer()
            Button("Voir mes réservations") {
                dismiss()
                clientTab?.wrappedValue = .bookings
            }
            .buttonStyle(GradientButtonStyle())
            Button("Terminé") { dismiss() }
                .font(.body(16, weight: .semibold))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 8)
        }
        .padding(20)
        .sensoryFeedback(.success, trigger: phase == .done)
    }

    private func confirm() {
        phase = .paying
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            store.book(request: request, pro: pro, date: request.date, useCredit: credit > 0,
                       consent: consent || isBusiness, recurrence: recurrence)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { phase = .done }
        }
    }
}

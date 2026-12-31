import SwiftUI
import MapKit
import EventKit

/// Saves a booking as an iPhone calendar event (EventKit, write-only access).
@MainActor
enum PhoneCalendar {
    static func add(booking: Booking, proName: String, durationMinutes: Int) async -> String {
        do {
            let eventStore = EKEventStore()
            let granted: Bool
            granted = try await eventStore.requestWriteOnlyAccessToEvents()
            guard granted else {
                return "Accès au calendrier refusé. Autorisez-le dans Réglages › Confidentialité › Calendriers."
            }
            let event = EKEvent(eventStore: eventStore)
            event.title = "Glozz — \(booking.serviceNames)"
            event.location = booking.address
            event.notes = "Prestation par \(proName). Véhicule : \(booking.vehicle). Stationnement : \(booking.parking.label)."
            event.startDate = booking.date
            event.endDate = booking.date.addingTimeInterval(TimeInterval(max(60, durationMinutes) * 60))
            event.calendar = eventStore.defaultCalendarForNewEvents
            try eventStore.save(event, span: .thisEvent)
            return "Réservation ajoutée à votre calendrier le \(booking.date.frShort) à \(booking.date.frTime)."
        } catch {
            return "Impossible d'ajouter au calendrier : \(error.localizedDescription)"
        }
    }
}

struct ClientBookingsView: View {
    @Environment(AppStore.self) private var store
    @State private var segment = 0
    @State private var calendarMessage: String?
    @State private var showCalendarAlert = false

    private var all: [Booking] { store.bookings(forClient: store.currentClientID) }
    private var upcoming: [Booking] { all.filter { $0.status.isActive }.sorted { $0.date < $1.date } }
    private var past: [Booking] { all.filter { !$0.status.isActive } }
    private var toValidate: Int { all.filter { $0.status == .awaitingValidation || $0.hasPendingSupplement }.count }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Période", selection: $segment) {
                        Text("En cours (\(upcoming.count))").tag(0)
                        Text("Historique").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    if segment == 0 && toValidate > 0 {
                        Label("\(toValidate) réservation\(toValidate > 1 ? "s" : "") attend\(toValidate > 1 ? "ent" : "") votre action", systemImage: "exclamationmark.circle.fill")
                            .font(.body(14, weight: .bold))
                            .foregroundStyle(Color.warning)
                            .listRowBackground(Color.clear)
                    }
                }
                let list = segment == 0 ? upcoming : past
                if list.isEmpty {
                    EmptyStateView(icon: "calendar.badge.plus",
                                   title: segment == 0 ? "Aucune réservation" : "Pas encore d'historique",
                                   message: "Choisissez une prestation dans l'onglet Explorer.")
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(list) { b in
                        NavigationLink(value: b.id) { BookingRow(booking: b, perspective: .client) }
                            .listRowBackground(Color.card)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                if segment == 0 {
                                    Button { addToCalendar(b) } label: {
                                        Label("Calendrier", systemImage: "calendar.badge.plus")
                                    }
                                    .tint(Color.neonCyan)
                                }
                            }
                    }
                }
            }
            .glozzScreen()
            .navigationTitle("RÉSERVATIONS")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { MessagesListView(perspective: .client, embedded: true) } label: {
                        Image(systemName: "bubble.left.and.bubble.right")
                    }
                    .accessibilityLabel("Messages")
                }
            }
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .client) }
            .clientRoutes()
            .alert("Calendrier", isPresented: $showCalendarAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(calendarMessage ?? "")
            }
        }
    }

    private func duration(of b: Booking) -> Int {
        let minutes = b.items.compactMap { store.service($0.serviceID)?.durationMinutes }.reduce(0, +)
        return minutes > 0 ? minutes : 60
    }

    private func addToCalendar(_ b: Booking) {
        Task {
            let message = await PhoneCalendar.add(
                booking: b,
                proName: store.pro(b.proID)?.name ?? "Glozz",
                durationMinutes: duration(of: b))
            if message.hasPrefix("Réservation ajoutée") {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            calendarMessage = message
            showCalendarAlert = true
        }
    }
}

enum Perspective { case client, pro, admin }

struct BookingRow: View {
    @Environment(AppStore.self) private var store
    let booking: Booking
    let perspective: Perspective

    var body: some View {
        let service = store.service(booking.items.first?.serviceID ?? booking.serviceID)
        HStack(spacing: 12) {
            if let service {
                Image(service.image).resizable().scaledToFill().frame(width: 54, height: 54).clipShape(.rect(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(booking.serviceNames.isEmpty ? "Prestation" : booking.serviceNames)
                    .font(.body(16, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                Text(subtitle).font(.body(14)).foregroundStyle(Color.inkMuted).lineLimit(1)
                HStack(spacing: 6) {
                    Text(booking.asap && booking.status == .pending ? "Au plus vite" : "\(booking.date.frShort) · \(booking.date.frTime)")
                    if booking.recurrence != .none { Image(systemName: "arrow.trianglehead.2.clockwise") }
                    if booking.hasPendingSupplement { Image(systemName: "plus.circle.fill").foregroundStyle(Color.warning) }
                    if booking.claim != nil { Image(systemName: "exclamationmark.bubble.fill").foregroundStyle(Color.danger) }
                }
                .font(.body(13, weight: .medium)).foregroundStyle(Color.neonCyan)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 6) {
                Text(booking.total.euros).font(.body(15, weight: .heavy)).foregroundStyle(Color.ink)
                StatusBadge(status: booking.status)
            }
        }
        .padding(.vertical, 4)
    }

    private var subtitle: String {
        switch perspective {
        case .client: store.pro(booking.proID)?.name ?? ""
        case .pro: store.client(booking.clientID)?.shortName ?? ""
        case .admin: "\(store.client(booking.clientID)?.name ?? "") → \(store.pro(booking.proID)?.name ?? "")"
        }
    }
}

struct BookingDetailView: View {
    @Environment(AppStore.self) private var store
    let bookingID: String
    let perspective: Perspective
    @State private var showCancel = false
    @State private var showWithdraw = false
    @State private var showRate = false
    @State private var showChat = false
    @State private var showClaim = false
    @State private var showSupplement = false
    @State private var showReport = false
    @State private var showPost = false
    @State private var calendarMessage: String?
    @State private var showCalendarAlert = false

    var body: some View {
        if let b = store.booking(bookingID) {
            content(b)
        } else {
            EmptyStateView(icon: "questionmark", title: "Introuvable", message: "Cette réservation n'existe plus.")
        }
    }

    private func content(_ b: Booking) -> some View {
        let service = store.service(b.items.first?.serviceID ?? b.serviceID)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ZStack(alignment: .bottomLeading) {
                    Color.card.frame(height: 190)
                        .overlay {
                            if let service { Image(service.image).resizable().scaledToFill().allowsHitTesting(false) }
                        }
                        .overlay(LinearGradient(colors: [.clear, .night.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                    VStack(alignment: .leading, spacing: 6) {
                        StatusBadge(status: b.status)
                        Text(b.serviceNames.uppercased()).font(.display(30)).foregroundStyle(Color.ink).neonGlow().lineLimit(2)
                    }
                    .padding(16)
                }
                .clipShape(.rect(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(LinearGradient.signatureDiagonal.opacity(0.5), lineWidth: 1))

                StatusTimeline(status: b.status)

                if b.status == .enRoute, let pro = store.pro(b.proID) {
                    LiveTrackingCard(booking: b, pro: pro)
                }
                if b.status == .arrived {
                    Label(perspective == .client ? "Votre pro est sur place. Il prend les photos « avant »." : "Vous êtes sur place : photos « avant » puis démarrez.",
                          systemImage: "mappin.circle.fill")
                        .font(.body(15, weight: .bold)).foregroundStyle(Color.neonPink)
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading).neonCard(strong: true)
                }

                supplementsCard(b)
                if [.awaitingValidation, .done].contains(b.status), let before = b.beforePhotos.first, let after = b.afterPhotos.first {
                    GlowRevealView(before: before, after: after, bookingID: b.id, canShare: perspective != .admin)
                }
                if perspective == .client && b.status == .awaitingValidation { validationCard(b) }
                if let claim = b.claim { claimCard(claim) }
                if perspective == .pro && b.status == .done { PrivateClientNoteCard(booking: b) }
                if perspective == .pro && b.status == .done && b.showroomConsent == true
                    && !store.growth.posts.contains(where: { $0.bookingID == b.id }) {
                    Button { showPost = true } label: {
                        Label("Publier dans mon Showroom", systemImage: "sparkles.rectangle.stack")
                            .font(.body(16, weight: .bold)).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered).tint(.neonPink)
                }
                photosCard(b)
                infoCard(b)
                priceCard(b)
                if let rating = b.rating { ratingCard(b, rating) }
                actions(b)
            }
            .padding(16)
        }
        .glozzScreen()
        .navigationTitle("Réservation")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .confirmationDialog(perspective == .admin ? "Annuler et rembourser ?" : "Annuler cette réservation ?", isPresented: $showCancel, titleVisibility: .visible) {
            Button("Annuler la réservation", role: .destructive) {
                if perspective == .admin { store.proCancel(b.id) } else { store.cancel(b.id) }
            }
        } message: {
            let fee = store.cancellationFee(for: b)
            Text(perspective == .admin ? "Le client sera intégralement remboursé." :
                    fee > 0 ? "Frais d'annulation selon la politique du pro : \(fee.euros)." : "Annulation gratuite.")
        }
        .confirmationDialog("Renoncer au contrat ?", isPresented: $showWithdraw, titleVisibility: .visible) {
            Button("Renoncer au contrat", role: .destructive) { store.withdraw(b.id) }
        } message: {
            Text("Vous exercez votre droit de rétractation de 14 jours. Remboursement intégral, sans frais ni justification.")
        }
        .sheet(isPresented: $showRate) { RateSheet(bookingID: b.id).presentationDetents([.large]) }
        .sheet(isPresented: $showClaim) { ClaimSheet(bookingID: b.id) }
        .sheet(isPresented: $showSupplement) { SupplementSheet(bookingID: b.id) }
        .sheet(isPresented: $showReport) { ReportClientSheet(bookingID: b.id).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $showPost) { PublishPostSheet(bookingID: b.id) }
        .alert("Calendrier", isPresented: $showCalendarAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(calendarMessage ?? "")
        }
        .navigationDestination(isPresented: $showChat) {
            ChatView(bookingID: b.id, perspective: perspective == .pro ? .pro : .client)
        }
    }

    // MARK: Cards

    @ViewBuilder private func supplementsCard(_ b: Booking) -> some View {
        if !b.supplements.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("SUPPLÉMENTS").font(.display(22)).foregroundStyle(Color.ink)
                ForEach(b.supplements) { s in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            if let photo = s.photo { PhotoThumb(name: photo, height: 64).frame(width: 64) }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(Supplement.label(level: s.level)).font(.body(14, weight: .bold)).foregroundStyle(Color.ink)
                                Text(s.note).font(.body(13)).foregroundStyle(Color.inkMuted)
                                Text(s.status == .proposed ? "En attente de votre accord" : s.status == .accepted ? "Accepté" : "Refusé")
                                    .font(.body(12, weight: .bold))
                                    .foregroundStyle(s.status == .proposed ? Color.warning : s.status == .accepted ? Color.success : Color.inkMuted)
                            }
                            Spacer()
                            PriceTag(amount: s.price, prefix: "+", size: 14)
                        }
                        if s.status == .proposed && perspective == .client {
                            HStack(spacing: 10) {
                                Button("Refuser") { withAnimation { store.respondSupplement(b.id, supplementID: s.id, accept: false) } }
                                    .font(.body(15, weight: .bold)).foregroundStyle(Color.danger)
                                    .frame(maxWidth: .infinity, minHeight: 44).background(Color.cardHigh, in: .capsule)
                                    .buttonStyle(.plain)
                                Button("Accepter") {
                                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                                    withAnimation { store.respondSupplement(b.id, supplementID: s.id, accept: true) }
                                }
                                .buttonStyle(GradientButtonStyle())
                                .frame(maxHeight: 46)
                            }
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .neonCard(strong: b.hasPendingSupplement)
        }
    }

    private func validationCard(_ b: Booking) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("VALIDEZ LA PRESTATION").font(.display(22)).foregroundStyle(Color.ink).neonGlow()
            Text("Vérifiez les photos avant/après. Votre paiement de \(b.total.euros) sera versé au pro une fois validé.")
                .font(.body(14)).foregroundStyle(Color.inkMuted)
            if let auto = b.autoValidationDate {
                Label("Validation automatique \(auto.formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR"))))",
                      systemImage: "timer")
                    .font(.body(13, weight: .semibold)).foregroundStyle(Color.warning)
            }
            Button("Tout est parfait, je valide") {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation { store.validate(b.id) }
                showRate = true
            }
            .buttonStyle(GradientButtonStyle(enabled: b.claim == nil))
            .disabled(b.claim != nil)
            if store.canClaim(b) {
                Button("Signaler un problème") { showClaim = true }
                    .font(.body(15, weight: .semibold)).foregroundStyle(Color.danger)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
        }
        .padding(14)
        .neonCard(strong: true)
    }

    private func claimCard(_ c: Claim) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(c.kind.label, systemImage: c.kind == .dommage ? "car.side.rear.and.collision.and.car.side.front" : "exclamationmark.bubble")
                .font(.body(15, weight: .bold)).foregroundStyle(Color.danger)
            Text(c.text).font(.body(14)).foregroundStyle(Color.ink)
            if !c.photos.isEmpty { PhotoGrid(photos: c.photos) }
            Text("Statut : \(c.status.label)\(c.refund > 0 ? " · \(c.refund.euros)" : "")")
                .font(.body(13, weight: .semibold)).foregroundStyle(Color.inkMuted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .neonCard()
    }

    @ViewBuilder private func photosCard(_ b: Booking) -> some View {
        let proCanAddBefore = perspective == .pro && (b.status == .arrived || (b.status == .accepted && b.location == .atelier))
        let proCanAddAfter = perspective == .pro && b.status == .inProgress
        if !b.clientPhotos.isEmpty || !b.beforePhotos.isEmpty || !b.afterPhotos.isEmpty || proCanAddBefore || proCanAddAfter {
            VStack(alignment: .leading, spacing: 12) {
                Text("PHOTOS").font(.display(22)).foregroundStyle(Color.ink)
                if !b.clientPhotos.isEmpty {
                    photoSection("Envoyées par le client · état \(b.condition.label.lowercased())", b.clientPhotos, add: nil)
                }
                if !b.beforePhotos.isEmpty || proCanAddBefore {
                    photoSection("Avant", b.beforePhotos, add: proCanAddBefore ? { store.addPhotos(b.id, before: $0) } : nil)
                }
                if !b.afterPhotos.isEmpty || proCanAddAfter {
                    photoSection("Après", b.afterPhotos, add: proCanAddAfter ? { store.addPhotos(b.id, after: $0) } : nil)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .neonCard()
        }
    }

    private func photoSection(_ title: String, _ photos: [String], add: (([String]) -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.body(13, weight: .bold)).foregroundStyle(Color.inkMuted)
            PhotoGrid(photos: photos, onAdd: add)
        }
    }

    private func infoCard(_ b: Booking) -> some View {
        VStack(spacing: 0) {
            infoRow("calendar", "Date", b.asap && b.status == .pending ? "Au plus vite" : "\(b.date.frDay) à \(b.date.frTime)")
            infoRow(b.location == .atelier ? "building.2" : "mappin.and.ellipse", b.location == .atelier ? "En atelier" : "À domicile", b.address)
            infoRow("car", "Véhicule", "\(b.vehicle) · \(b.vehicleSize.label)")
            if b.location != .atelier { infoRow("parkingsign", "Stationnement", b.parking.label) }
            infoRow("sparkle.magnifyingglass", "État déclaré", b.condition.label)
            if b.recurrence != .none { infoRow("arrow.trianglehead.2.clockwise", "Récurrence", b.recurrence.label) }
            if perspective != .client, let c = store.client(b.clientID) {
                infoRow("person", "Client", perspective == .pro ? c.shortName : c.name)
                if c.sanctionLevel > 0 { infoRow("exclamationmark.triangle", "Compte client", c.sanctionLabel) }
            }
            if perspective != .pro, let p = store.pro(b.proID) {
                infoRow("wrench.and.screwdriver", "Professionnel", p.name)
            }
        }
        .neonCard()
    }

    private func priceCard(_ b: Booking) -> some View {
        VStack(spacing: 0) {
            ForEach(b.items) { line($0.name, $0.price.euros) }
            ForEach(b.supplements.filter { $0.status == .accepted }) { line("Supplément niveau \($0.level)", "+" + $0.price.euros) }
            if b.discount > 0 { line("Crédit Glozz", "−" + b.discount.euros, color: .success) }
            if let pass = b.passDiscount, pass > 0, perspective != .pro { line("Glozz Pass (−10 %)", "−" + pass.euros, color: .success) }
            HStack {
                Text(b.status == .cancelled ? "Total (annulée)" : "Total").font(.body(16, weight: .semibold)).foregroundStyle(Color.ink)
                Spacer()
                PriceTag(amount: b.total)
            }
            .padding(14)
            if b.cancellationFee > 0 { line(b.noShow ? "Frais d'absence" : "Frais d'annulation", b.cancellationFee.euros, color: .warning) }
            if b.withdrawn { line("Rétractation", "Remboursement intégral", color: .success) }
            if b.tip > 0 { line("Pourboire", b.tip.euros, color: .neonPink) }
            if perspective != .client {
                line("Commission Glozz (\(Int((store.commissionRate(for: b) * 100).rounded())) %)", (perspective == .pro ? "−" : "+") + store.commission(of: b).euros, color: perspective == .pro ? .inkMuted : .success)
                if store.urssaf(of: b) > 0 { line("Précompte Urssaf", "−" + store.urssaf(of: b).euros) }
                if perspective == .pro { line("Net pour vous", store.proNet(of: b).euros, color: .success) }
            }
            if perspective == .client && !b.status.started && b.status != .cancelled {
                Label("Montant retenu, versé au pro après validation", systemImage: "lock.shield")
                    .font(.body(12, weight: .medium)).foregroundStyle(Color.inkMuted)
                    .padding(.horizontal, 14).padding(.bottom, 12)
            }
        }
        .neonCard()
    }

    private func line(_ l: String, _ r: String, color: Color = .ink) -> some View {
        HStack {
            Text(l).font(.body(14)).foregroundStyle(Color.inkMuted)
            Spacer()
            Text(r).font(.body(15, weight: .bold)).foregroundStyle(color)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }

    private func ratingCard(_ b: Booking, _ rating: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 3) {
                ForEach(1...5, id: \.self) { i in
                    Image(systemName: i <= rating ? "star.fill" : "star").foregroundStyle(Color.neonPink)
                }
            }
            if let review = b.review { Text("« \(review) »").font(.body(15)).foregroundStyle(Color.ink) }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading).neonCard()
    }

    // MARK: Actions

    @ViewBuilder private func actions(_ b: Booking) -> some View {
        VStack(spacing: 10) {
            if perspective != .admin && b.status != .cancelled {
                Button { showChat = true } label: {
                    Label(perspective == .client ? "Écrire au professionnel" : "Écrire au client", systemImage: "bubble.left.and.bubble.right")
                        .font(.body(16, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.bordered)
                .tint(.neonCyan)
            }
            switch perspective {
            case .client: clientActions(b)
            case .pro:
                ProBookingActions(booking: b, onSupplement: { showSupplement = true }, onReport: { showReport = true })
            case .admin:
                if b.status.isActive && !b.status.started {
                    Button("Annuler et rembourser", role: .destructive) { showCancel = true }
                        .font(.body(16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                if b.status == .done && b.invoiceNumber != nil {
                    NavigationLink("Voir la facture") { InvoiceView(bookingID: b.id) }
                        .font(.body(16, weight: .semibold)).tint(.neonCyan)
                }
            }
        }
    }

    @ViewBuilder private func clientActions(_ b: Booking) -> some View {
        if [.pending, .accepted, .enRoute, .arrived, .inProgress].contains(b.status) {
            Button {
                Task {
                    let minutes = b.items.compactMap { store.service($0.serviceID)?.durationMinutes }.reduce(0, +)
                    let message = await PhoneCalendar.add(
                        booking: b,
                        proName: store.pro(b.proID)?.name ?? "Glozz",
                        durationMinutes: minutes > 0 ? minutes : 60)
                    if message.hasPrefix("Réservation ajoutée") {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    }
                    calendarMessage = message
                    showCalendarAlert = true
                }
            } label: {
                Label("Ajouter au calendrier", systemImage: "calendar.badge.plus")
                    .font(.body(16, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.bordered)
            .tint(.neonCyan)
        }
        if b.status == .done && b.rating == nil {
            Button("Noter et laisser un pourboire") { showRate = true }.buttonStyle(GradientButtonStyle())
        }
        if b.status == .done || b.status == .cancelled {
            NavigationLink(value: ClientRoute.pros(store.rebook(b))) {
                Label("Réserver à nouveau", systemImage: "arrow.clockwise")
                    .font(.body(16, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.bordered)
            .tint(.neonPink)
        }
        if b.status == .done, b.invoiceNumber != nil {
            NavigationLink { InvoiceView(bookingID: b.id) } label: {
                Label("Facture \(b.invoiceNumber ?? "")", systemImage: "doc.text")
                    .font(.body(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .tint(.neonCyan)
        }
        if b.status == .done && store.canClaim(b) {
            Button("Signaler un problème (\(Int(AppStore.validationHours)) h)") { showClaim = true }
                .font(.body(15, weight: .semibold)).foregroundStyle(Color.danger)
                .frame(maxWidth: .infinity, minHeight: 40)
        }
        if [.pending, .accepted, .enRoute, .arrived].contains(b.status) {
            let freeLeft = AppStore.freeCancelMinutes * 60 - Date().timeIntervalSince(b.createdAt)
            Button("Annuler la réservation", role: .destructive) { showCancel = true }
                .font(.body(16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
            if freeLeft > 0 {
                Text("Annulation gratuite encore \(Int(freeLeft / 60) + 1) min.").font(.body(12)).foregroundStyle(Color.inkMuted)
            }
        }
        if store.canWithdraw(b) {
            Button("Renoncer au contrat") { showWithdraw = true }
                .font(.body(14, weight: .semibold))
                .foregroundStyle(Color.inkMuted)
                .underline()
                .frame(maxWidth: .infinity, minHeight: 36)
        }
    }

    private func infoRow(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.neonCyan).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.body(12, weight: .medium)).foregroundStyle(Color.inkMuted)
                Text(value).font(.body(16, weight: .semibold)).foregroundStyle(Color.ink)
            }
            Spacer()
        }
        .padding(14)
        .overlay(alignment: .bottom) { Divider().overlay(Color.white.opacity(0.06)).padding(.leading, 48) }
    }
}

// MARK: - Live tracking (simulated route from the pro's base to the client)

struct LiveTrackingCard: View {
    let booking: Booking
    let pro: ProProfile

    private var destination: CLLocationCoordinate2D { SeedData.clientHome }
    private var travelSeconds: Double { max(8, pro.distanceKm(from: destination) * 3) * 60 }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let elapsed = context.date.timeIntervalSince(booking.enRouteAt ?? context.date)
            let t = min(1, max(0, elapsed / travelSeconds))
            let pos = CLLocationCoordinate2D(
                latitude: pro.latitude + (destination.latitude - pro.latitude) * t,
                longitude: pro.longitude + (destination.longitude - pro.longitude) * t)
            let remaining = max(0, Int((travelSeconds - elapsed) / 60) + 1)
            VStack(alignment: .leading, spacing: 0) {
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: (pro.latitude + destination.latitude) / 2,
                                                   longitude: (pro.longitude + destination.longitude) / 2),
                    span: MKCoordinateSpan(latitudeDelta: abs(pro.latitude - destination.latitude) * 1.8 + 0.01,
                                           longitudeDelta: abs(pro.longitude - destination.longitude) * 1.8 + 0.01)))) {
                    MapPolyline(coordinates: [pos, destination]).stroke(Color.neonCyan, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                    Annotation("Vous", coordinate: destination) {
                        Circle().fill(Color.neonCyan).frame(width: 14, height: 14).overlay(Circle().stroke(.white, lineWidth: 3))
                    }
                    Annotation(pro.name, coordinate: pos) {
                        Image(systemName: "car.side.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.night)
                            .padding(7)
                            .background(Color.neonPink, in: .circle)
                            .shadow(color: .neonPink, radius: 8)
                    }
                    .annotationTitles(.hidden)
                }
                .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                .environment(\.colorScheme, .dark)
                .frame(height: 200)
                .allowsHitTesting(false)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t >= 1 ? "VOTRE PRO EST ARRIVÉ" : "ARRIVÉE DANS \(remaining) MIN")
                            .font(.display(22)).foregroundStyle(Color.ink).neonGlow()
                        Text("\(pro.name) · suivi en direct").font(.body(13)).foregroundStyle(Color.inkMuted)
                    }
                    Spacer()
                    Circle().fill(Color.success).frame(width: 10, height: 10)
                        .shadow(color: .success, radius: 6)
                }
                .padding(14)
            }
        }
        .clipShape(.rect(cornerRadius: 18))
        .neonCard(strong: true)
    }
}

struct StatusTimeline: View {
    let status: BookingStatus
    private let steps = ["Confirmé", "En route", "Sur place", "Terminé"]

    private var current: Int {
        switch status {
        case .pending, .cancelled: -1
        case .accepted: 0
        case .enRoute: 1
        case .arrived, .inProgress: 2
        case .awaitingValidation, .done: 3
        }
    }

    var body: some View {
        if status == .cancelled {
            Label("Réservation annulée", systemImage: "xmark.circle")
                .font(.body(15, weight: .semibold)).foregroundStyle(Color.inkMuted)
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).neonCard()
        } else {
            VStack(spacing: 8) {
            if status == .pending {
                Label("En attente de confirmation du pro", systemImage: "hourglass")
                    .font(.body(13, weight: .semibold)).foregroundStyle(Color.warning)
            }
            HStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    VStack(spacing: 6) {
                        Circle()
                            .fill(i <= current ? AnyShapeStyle(LinearGradient.signatureDiagonal) : AnyShapeStyle(Color.cardHigh))
                            .frame(width: 14, height: 14)
                            .shadow(color: i == current ? .neonPink : .clear, radius: 6)
                        Text(i == 2 && status == .inProgress ? "En cours" : (i == 3 && status == .awaitingValidation ? "À valider" : step))
                            .font(.body(11, weight: i == current ? .bold : .medium))
                            .foregroundStyle(i <= current ? Color.ink : Color.inkMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .background(alignment: .top) {
                GeometryReader { geo in
                    Capsule().fill(Color.cardHigh).frame(height: 2)
                        .padding(.horizontal, geo.size.width / 8)
                        .offset(y: 6)
                }
            }
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .neonCard()
        }
    }
}

// MARK: - Sheets

/// Step 8: rating out of 5 and tip.
struct RateSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bookingID: String
    @State private var stars = 5
    @State private var review = ""
    @State private var tip: Double = 0
    @State private var customTip = false
    @State private var customAmount = ""
    @State private var showroom = true

    private var finalTip: Double {
        customTip ? (Double(customAmount.replacingOccurrences(of: ",", with: ".")) ?? 0).rounded() : tip
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("VOTRE AVIS").font(.display(32)).foregroundStyle(Color.ink).neonGlow().padding(.top, 24)
                HStack(spacing: 10) {
                    ForEach(1...5, id: \.self) { i in
                        Button {
                            UISelectionFeedbackGenerator().selectionChanged()
                            stars = i
                        } label: {
                            Image(systemName: i <= stars ? "star.fill" : "star")
                                .font(.system(size: 34))
                                .foregroundStyle(i <= stars ? Color.neonPink : Color.inkMuted)
                                .symbolEffect(.bounce, value: stars == i)
                        }
                        .accessibilityLabel("\(i) étoiles")
                    }
                }
                TextField("Un commentaire (facultatif)", text: $review, axis: .vertical)
                    .lineLimit(3...5)
                    .font(.body(16))
                    .padding(14)
                    .neonCard()
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("POURBOIRE").font(.display(22)).foregroundStyle(Color.ink)
                        Text("merci !").font(.script(22)).foregroundStyle(Color.neonPink)
                    }
                    HStack(spacing: 8) {
                        ForEach([0.0, 1, 3, 5], id: \.self) { v in
                            Button {
                                UISelectionFeedbackGenerator().selectionChanged()
                                tip = v
                                customTip = false
                            } label: {
                                ChipView(label: v == 0 ? "Aucun" : v.euros, selected: !customTip && tip == v).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                        Button {
                            UISelectionFeedbackGenerator().selectionChanged()
                            customTip = true
                        } label: {
                            ChipView(label: "Libre", selected: customTip).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                    if customTip {
                        TextField("Montant en €", text: $customAmount)
                            .keyboardType(.decimalPad)
                            .font(.body(17, weight: .bold))
                            .padding(12)
                            .neonCard()
                    }
                    Text("100 % du pourboire est reversé au pro.").font(.body(12)).foregroundStyle(Color.inkMuted)
                }
                Toggle(isOn: $showroom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Montrer mon avant/après").font(.body(15, weight: .bold)).foregroundStyle(Color.ink)
                        Text("Le pro peut publier les photos dans son Showroom Glozz. Plaque floutée, aucun nom. Vous pouvez retirer cet accord à tout moment.")
                            .font(.body(12)).foregroundStyle(Color.inkMuted)
                    }
                }
                .tint(.neonPink)
                .padding(14)
                .neonCard()
                Button(finalTip > 0 ? "Envoyer avec \(finalTip.euros)" : "Envoyer") {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    store.rate(bookingID, stars: stars, review: review, tip: min(200, max(0, finalTip)))
                    store.setShowroomConsent(bookingID, showroom)
                    dismiss()
                }
                .buttonStyle(GradientButtonStyle())
            }
            .padding(20)
        }
        .background(NeonBackground())
    }
}

struct ClaimSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bookingID: String
    @State private var kind: ClaimKind = .qualite
    @State private var text = ""
    @State private var photos: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(ClaimKind.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } footer: { Text(kind.detail) }
                Section("Décrivez le problème") {
                    TextField("Ce qui ne va pas…", text: $text, axis: .vertical).lineLimit(3...6)
                }
                Section {
                    PhotoGrid(photos: photos) { photos += $0 }
                } header: { Text("Photos") } footer: {
                    Text("Vous avez \(Int(AppStore.validationHours)) h après la prestation pour signaler un problème. Le paiement du pro est bloqué pendant l'examen.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(NeonBackground())
            .font(.body(15))
            .navigationTitle("Signaler un problème")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Envoyer") {
                        store.openClaim(bookingID, kind: kind, text: text, photos: photos)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespaces).count < 5 || (kind == .dommage && photos.isEmpty))
                }
            }
        }
    }
}

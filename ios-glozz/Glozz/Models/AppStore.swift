import SwiftUI
import Observation
import CoreLocation

struct PersistedState: Codable {
    var role: AppRole
    var pros: [ProProfile]
    var clients: [ClientProfile]
    var bookings: [Booking]
    var threads: [ChatThread]
    var reports: [ClientReport]
    var prospectTracking: [Int: ProspectTracking]
    var commissionRate: Double
    var urssafRate: Double
    var sponsorshipPrice: Double
    var referralAmount: Double
    var invoiceCounter: Int
    var teamMembers: [String]
    var seededAt: Date
}

@Observable
final class AppStore {
    var role: AppRole = .client { didSet { save() } }
    var pros: [ProProfile] = [] { didSet { save() } }
    var clients: [ClientProfile] = [] { didSet { save() } }
    var bookings: [Booking] = [] { didSet { save() } }
    var threads: [ChatThread] = [] { didSet { save() } }
    var reports: [ClientReport] = [] { didSet { save() } }
    var prospectTracking: [Int: ProspectTracking] = [:] { didSet { save() } }
    var commissionRate: Double = 0.18 { didSet { save() } }
    /// Urssaf withholding for micro-entrepreneurs (services), applied from 1 Jan 2027.
    var urssafRate: Double = 0.212 { didSet { save() } }
    var sponsorshipPrice: Double = 29 { didSet { save() } }
    var referralAmount: Double = 5 { didSet { save() } }
    var invoiceCounter: Int = 500 { didSet { save() } }
    var teamMembers: [String] = ["Rayan", "Claude (e-mail)"] { didSet { save() } }
    /// Loyalty, showroom, moderation, announcements, audit and growth settings (own file).
    var growth = GrowthState() { didSet { saveGrowth() } }
    /// Extra Glow Score loss from recent rain or pollen, set by the weather service.
    var weatherPenalty: Double = 0
    var weatherSummary: String?

    let services = SeedData.services
    let currentClientID = SeedData.demoClientID
    let currentProID = SeedData.demoProID
    private(set) var prospects: [Prospect] = []

    static let urssafStart: Date = {
        var c = DateComponents()
        c.year = 2027; c.month = 1; c.day = 1
        return Calendar.current.date(from: c) ?? .distantFuture
    }()
    /// Free cancellation window (minutes), adjustable by the admin.
    static var freeCancelMinutes: Double {
        let v = UserDefaults.standard.double(forKey: "glozz.freeCancelMinutes")
        return v > 0 ? v : 15
    }
    /// Validation / claim window (hours), adjustable by the admin.
    static var validationHours: Double {
        let v = UserDefaults.standard.double(forKey: "glozz.validationHours")
        return v > 0 ? v : 48
    }

    private var loading = true
    private let fileURL: URL
    private let growthURL: URL

    /// `directory` is where the state files live; tests pass a temporary folder.
    init(directory: URL = .documentsDirectory) {
        fileURL = directory.appending(path: "glozz-state-v2.json")
        growthURL = directory.appending(path: "glozz-growth-v1.json")
        if let state = load(PersistedState.self, from: fileURL) {
            apply(state)
        } else {
            seed()
        }
        if let g = load(GrowthState.self, from: growthURL) {
            growth = g
        } else {
            growth = SeedData.growth(now: Date())
        }
        loading = false
        save()
        saveGrowth()
        loadProspects()
        runAutoValidation()
        refreshAvailability()
    }

    /// Saved files the app could not read at launch. Each one was copied next to the original
    /// before demo data replaced it, so the user's data can still be recovered.
    private(set) var unreadableBackups: [URL] = []

    /// Reads a saved file. Nothing saved yet returns nil. A file that exists but cannot be
    /// decoded (damaged, or written by another version) is copied aside first: the caller
    /// falls back to demo data and the next save would otherwise destroy it.
    private func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? JSONDecoder().decode(type, from: data) { return value }
        let stamp = Int(Date().timeIntervalSince1970)
        let backup = url.deletingPathExtension().appendingPathExtension("illisible-\(stamp)-\(UUID().uuidString.prefix(4)).json")
        if (try? data.write(to: backup, options: .atomic)) != nil { unreadableBackups.append(backup) }
        return nil
    }

    private func saveGrowth() {
        guard !loading else { return }
        if let data = try? JSONEncoder().encode(growth) {
            try? data.write(to: growthURL, options: .atomic)
        }
    }

    // MARK: Persistence

    private func apply(_ s: PersistedState) {
        role = s.role
        pros = s.pros
        clients = s.clients
        bookings = s.bookings
        threads = s.threads
        reports = s.reports
        prospectTracking = s.prospectTracking
        commissionRate = s.commissionRate
        urssafRate = s.urssafRate
        sponsorshipPrice = s.sponsorshipPrice
        referralAmount = s.referralAmount
        invoiceCounter = s.invoiceCounter
        teamMembers = s.teamMembers
    }

    private func seed() {
        let now = Date()
        pros = SeedData.pros(now: now)
        clients = SeedData.clients(now: now)
        bookings = SeedData.bookings(now: now, pros: pros, clients: clients)
        threads = SeedData.threads(now: now)
        reports = SeedData.reports(now: now)
        prospectTracking = [:]
        commissionRate = 0.18
        urssafRate = 0.212
        sponsorshipPrice = 29
        referralAmount = 5
        invoiceCounter = 500
    }

    func resetDemo() {
        loading = true
        seed()
        let onboarded = growth.onboardingDone
        growth = SeedData.growth(now: Date())
        growth.onboardingDone = onboarded
        role = .admin
        loading = false
        save()
        saveGrowth()
    }

    private func save() {
        guard !loading else { return }
        let state = PersistedState(role: role, pros: pros, clients: clients, bookings: bookings, threads: threads,
                                   reports: reports, prospectTracking: prospectTracking, commissionRate: commissionRate,
                                   urssafRate: urssafRate, sponsorshipPrice: sponsorshipPrice, referralAmount: referralAmount,
                                   invoiceCounter: invoiceCounter, teamMembers: teamMembers, seededAt: Date())
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private func loadProspects() {
        guard let url = Bundle.main.url(forResource: "prospects", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Prospect].self, from: data) else { return }
        prospects = list
    }

    // MARK: Lookups

    func service(_ id: String) -> ServiceItem? { services.first { $0.id == id } }
    func services(in category: ServiceCategory) -> [ServiceItem] { services.filter { $0.category == category } }
    func pro(_ id: String) -> ProProfile? { pros.first { $0.id == id } }
    func client(_ id: String) -> ClientProfile? { clients.first { $0.id == id } }
    func booking(_ id: String) -> Booking? { bookings.first { $0.id == id } }
    var currentClient: ClientProfile? { client(currentClientID) }
    var currentPro: ProProfile? { pro(currentProID) }

    var activePros: [ProProfile] { pros.filter { $0.status == .active } }
    var pendingPros: [ProProfile] { pros.filter { $0.status == .pending } }

    /// Cheapest price from active pros for a service (citadine size), shown on the catalogue.
    func minPrice(for service: ServiceItem) -> Double {
        activePros.compactMap { $0.price(for: service.id, size: .citadine) }.min() ?? service.basePrice
    }

    func proCount(for service: ServiceItem) -> Int {
        activePros.filter { $0.serviceIDs.contains(service.id) }.count
    }

    /// True when the pro has no other booking overlapping the requested slot.
    func isFree(_ pro: ProProfile, at date: Date, minutes: Int) -> Bool {
        let end = date.addingTimeInterval(Double(max(minutes, 30)) * 60)
        return !bookings.contains { b in
            guard b.proID == pro.id, b.status.isActive || b.status == .awaitingValidation else { return false }
            guard b.status != .awaitingValidation else { return false }
            let bEnd = b.date.addingTimeInterval(Double(pro.duration(for: b.items.map(\.serviceID))) * 60)
            return b.date < end && bEnd > date
        }
    }

    /// Step 4: pros matching every requested service, place, zone and slot. Sponsored first, then relevance and rating.
    /// A refusal never lowers a pro in this ranking.
    func matchingPros(for r: BookingRequest) -> [ProProfile] {
        let home = SeedData.clientHome
        let list = activePros.filter { p in
            guard r.serviceIDs.allSatisfy(p.serviceIDs.contains) else { return false }
            guard p.mode.matches(r.location) else { return false }
            let homeVisit = r.location == .domicile || (r.location == .any && p.mode == .domicile)
            if homeVisit {
                if p.distanceKm(from: home) > p.radiusKm { return false }
                if r.parking == .rue && !p.waterless { return false }
            }
            if r.asap { return p.availableNow }
            return isFree(p, at: r.date, minutes: p.duration(for: r.serviceIDs))
        }
        func score(_ p: ProProfile) -> Double {
            let rating = p.reviewCount > 0 ? p.rating : p.googleRating
            return rating * 2 - p.distanceKm(from: home) * 0.15
        }
        return list.sorted { a, b in
            if a.sponsored != b.sponsored { return a.sponsored }
            return score(a) > score(b)
        }
    }

    func bookings(forClient id: String) -> [Booking] {
        bookings.filter { $0.clientID == id }.sorted { $0.date > $1.date }
    }

    func bookings(forPro id: String) -> [Booking] {
        bookings.filter { $0.proID == id }.sorted { $0.date < $1.date }
    }

    func thread(for bookingID: String) -> ChatThread? { threads.first { $0.bookingID == bookingID } }

    private func index(_ id: String) -> Int? { bookings.firstIndex { $0.id == id } }

    // MARK: Client – booking

    @discardableResult
    func book(request r: BookingRequest, pro: ProProfile, date: Date, useCredit: Bool, consent: Bool,
              recurrence: Recurrence) -> Booking {
        let client = currentClient
        let items = r.serviceIDs.compactMap { sid -> BookingItem? in
            guard let s = service(sid), let price = pro.price(for: sid, size: r.size) else { return nil }
            return BookingItem(serviceID: sid, name: s.name, price: price)
        }
        let price = items.reduce(0) { $0 + $1.price }
        let credit = useCredit ? min(client?.credit ?? 0, price) : 0
        let location: LocationChoice = r.location == .any ? (pro.mode == .atelier ? .atelier : .domicile) : r.location
        var b = Booking(id: "b-\(UUID().uuidString.prefix(8))", clientID: currentClientID, proID: pro.id,
                        serviceID: r.serviceIDs.first ?? "", items: items, date: r.asap ? Date().addingTimeInterval(3600) : date,
                        asap: r.asap, location: location,
                        address: location == .atelier ? "Atelier \(pro.name), Paris \(pro.district)" : (r.address.isEmpty ? client?.address ?? "" : r.address),
                        vehicle: r.plate.isEmpty ? r.vehicleName : "\(r.vehicleName) · \(r.plate)", vehicleSize: r.size,
                        condition: r.condition, parking: r.parking, clientPhotos: r.photos, price: price,
                        status: .pending, createdAt: Date())
        b.discount = credit
        if client?.hasPass == true {
            b.passDiscount = ((price - credit) * growth.passDiscountRate).rounded()
        }
        b.executionConsent = consent
        b.recurrence = recurrence
        b.isBusiness = client?.isBusiness ?? false
        bookings.append(b)
        if credit > 0, let c = clients.firstIndex(where: { $0.id == currentClientID }) {
            clients[c].credit -= credit
        }
        threads.append(ChatThread(bookingID: b.id, messages: [
            ChatMessage(sender: .system, text: "Demande envoyée à \(pro.name). Le paiement est retenu et ne sera versé au pro qu'une fois la prestation validée.", date: Date())
        ]))
        Notifications.requestAfterFirstBooking(self)
        return b
    }

    /// Fee the client would pay if cancelling now.
    func cancellationFee(for b: Booking) -> Double {
        guard b.status == .pending || b.status == .accepted || b.status == .enRoute || b.status == .arrived else { return 0 }
        if Date().timeIntervalSince(b.createdAt) < Self.freeCancelMinutes * 60 { return 0 }
        if b.status == .pending { return 0 }
        let policy = pro(b.proID)?.policy ?? .moderee
        let hoursBefore = b.date.timeIntervalSinceNow / 3600
        // Glozz Pass: softer cancellation (half the usual window, half the fee).
        let pass = client(b.clientID)?.hasPass == true
        if hoursBefore >= policy.freeUntilHours * (pass ? 0.5 : 1) { return 0 }
        return (b.price * policy.lateFee * (pass ? 0.5 : 1)).rounded()
    }

    func cancel(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status.cancellable else { return }
        let fee = cancellationFee(for: bookings[i])
        bookings[i].cancellationFee = fee
        bookings[i].cancelledBy = .client
        bookings[i].status = .cancelled
        refundCredit(bookings[i])
        appendSystem(bookingID, fee > 0
                     ? "Réservation annulée. Frais d'annulation selon la politique du pro : \(fee.euros)."
                     : "Réservation annulée gratuitement. Vous n'avez pas été débité.")
    }

    /// 14-day withdrawal ("Renoncer au contrat"): only for individuals, before the service starts.
    func canWithdraw(_ b: Booking) -> Bool {
        !b.isBusiness && !b.status.started && b.status != .cancelled &&
            Date().timeIntervalSince(b.createdAt) < 14 * 86400
    }

    func withdraw(_ bookingID: String) {
        guard let i = index(bookingID), canWithdraw(bookings[i]) else { return }
        bookings[i].withdrawn = true
        bookings[i].cancelledBy = .client
        bookings[i].status = .cancelled
        refundCredit(bookings[i])
        appendSystem(bookingID, "Vous avez renoncé au contrat (droit de rétractation). Remboursement intégral sous 14 jours.")
    }

    private func refundCredit(_ b: Booking) {
        guard b.discount > 0, b.cancellationFee == 0, let c = clients.firstIndex(where: { $0.id == b.clientID }) else { return }
        clients[c].credit += b.discount
    }

    func respondSupplement(_ bookingID: String, supplementID: String, accept: Bool) {
        guard let i = index(bookingID), let s = bookings[i].supplements.firstIndex(where: { $0.id == supplementID }) else { return }
        bookings[i].supplements[s].status = accept ? .accepted : .declined
        let sup = bookings[i].supplements[s]
        appendSystem(bookingID, accept
                     ? "Supplément niveau \(sup.level) accepté : +\(sup.price.euros)."
                     : "Supplément niveau \(sup.level) refusé. Le pro réalise la prestation prévue ou peut l'annuler sans frais.")
    }

    func validate(_ bookingID: String, auto: Bool = false) {
        guard let i = index(bookingID), bookings[i].status == .awaitingValidation else { return }
        bookings[i].status = .done
        bookings[i].validatedAt = Date()
        bookings[i].autoValidated = auto
        invoiceCounter += 1
        let year = Calendar.current.component(.year, from: Date())
        bookings[i].invoiceNumber = "GLZ-\(year)-\(String(format: "%05d", invoiceCounter))"
        let b = bookings[i]
        appendSystem(bookingID, auto
                     ? "Prestation validée automatiquement après \(Int(Self.validationHours)) h. Paiement de \(b.total.euros) libéré, facture disponible."
                     : "Prestation validée. Paiement de \(b.total.euros) libéré, facture disponible.")
        creditReferrerIfFirst(b)
        scheduleNextIfRecurring(b)
        rewardValidation(b)
    }

    func runAutoValidation() {
        let now = Date()
        for b in bookings where b.status == .awaitingValidation && b.claim == nil {
            if let d = b.autoValidationDate, d <= now { validate(b.id, auto: true) }
        }
    }

    private func scheduleNextIfRecurring(_ b: Booking) {
        guard b.recurrence != .none,
              let next = Calendar.current.date(byAdding: .day, value: b.recurrence.days, to: b.date) else { return }
        var n = b
        n = Booking(id: "b-\(UUID().uuidString.prefix(8))", clientID: b.clientID, proID: b.proID, serviceID: b.serviceID,
                    items: b.items, date: max(next, Date().addingTimeInterval(86400)), location: b.location, address: b.address,
                    vehicle: b.vehicle, vehicleSize: b.vehicleSize, condition: .normal, parking: b.parking,
                    price: b.price, status: .accepted, createdAt: Date())
        n.recurrence = b.recurrence
        n.executionConsent = true
        n.isBusiness = b.isBusiness
        bookings.append(n)
        threads.append(ChatThread(bookingID: n.id, messages: [
            ChatMessage(sender: .system, text: "Réservation récurrente (\(b.recurrence.label.lowercased())) programmée le \(n.date.frDay) à \(n.date.frTime).", date: Date())
        ]))
    }

    func rate(_ bookingID: String, stars: Int, review: String, tip: Double) {
        guard let i = index(bookingID), bookings[i].status == .done else { return }
        let previous = bookings[i].rating
        bookings[i].rating = stars
        bookings[i].review = review.isEmpty ? nil : review
        bookings[i].tip = tip
        if previous == nil { addPoints(bookings[i].clientID, GlowPointsRule.review) }
        let proID = bookings[i].proID
        if let p = pros.firstIndex(where: { $0.id == proID }) {
            // Rating the same booking again replaces its note: the review count stays the same.
            var total = pros[p].rating * Double(pros[p].reviewCount) + Double(stars)
            if let previous, pros[p].reviewCount > 0 {
                total -= Double(previous)
            } else {
                pros[p].reviewCount += 1
            }
            pros[p].rating = (total / Double(pros[p].reviewCount) * 10).rounded() / 10
        }
        if tip > 0 { appendSystem(bookingID, "Pourboire de \(tip.euros) envoyé au pro. Merci !") }
    }

    func canClaim(_ b: Booking) -> Bool {
        b.claim == nil && (b.status == .awaitingValidation || b.status == .done) && (b.claimDeadline ?? .distantPast) > Date()
    }

    func openClaim(_ bookingID: String, kind: ClaimKind, text: String, photos: [String]) {
        guard let i = index(bookingID) else { return }
        bookings[i].claim = Claim(kind: kind, text: text, photos: photos, date: Date())
        appendSystem(bookingID, "\(kind.label) envoyée. L'équipe Glozz revient vers vous sous 48 h. Le paiement reste bloqué en attendant.")
    }

    @discardableResult
    func rebook(_ b: Booking) -> BookingRequest {
        var r = BookingRequest()
        r.location = b.location
        r.asap = false
        r.date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
        r.serviceIDs = b.items.map(\.serviceID)
        let parts = b.vehicle.components(separatedBy: " · ")
        r.vehicleName = parts.first ?? b.vehicle
        r.plate = parts.count > 1 ? parts[1] : ""
        r.size = b.vehicleSize
        r.parking = b.parking
        r.address = b.address
        return r
    }

    // MARK: Client – account

    @discardableResult
    func redeemReferral(_ code: String) -> String? {
        let code = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard let c = clients.firstIndex(where: { $0.id == currentClientID }) else { return "Compte introuvable." }
        guard clients[c].referredBy == nil else { return "Vous avez déjà utilisé un code de parrainage." }
        guard code != clients[c].referralCode else { return "Vous ne pouvez pas utiliser votre propre code." }
        guard clients.contains(where: { $0.referralCode == code }) else { return "Ce code n'existe pas." }
        clients[c].referredBy = code
        clients[c].credit += referralAmount
        return nil
    }

    /// Referrer gets the reward when the referred client's first service is validated.
    private func creditReferrerIfFirst(_ b: Booking) {
        guard let c = clients.first(where: { $0.id == b.clientID }), let code = c.referredBy,
              bookings.filter({ $0.clientID == c.id && $0.status == .done }).count == 1,
              let r = clients.firstIndex(where: { $0.referralCode == code }) else { return }
        clients[r].credit += referralAmount
        addPoints(clients[r].id, GlowPointsRule.referral)
        grantBadge(clients[r].id, "sponsor")
    }

    func referralCount(for client: ClientProfile) -> Int {
        clients.filter { $0.referredBy == client.referralCode }.count
    }

    func updateCurrentClient(_ update: (inout ClientProfile) -> Void) {
        guard let c = clients.firstIndex(where: { $0.id == currentClientID }) else { return }
        update(&clients[c])
    }

    func applyAsPro(name: String, manager: String, siret: String, phone: String, email: String, district: String,
                    activity: String, mode: InterventionMode, serviceIDs: [String], waterless: Bool,
                    taxID: String, birthDate: Date, fiscalAddress: String, insurer: String, rcProUntil: Date) {
        let jitter = Double(pros.count % 7) * 0.006
        var p = ProProfile(id: "p-\(UUID().uuidString.prefix(8))", name: name, manager: manager, city: "Paris",
                           district: district, phone: phone, email: email, siret: siret, activity: activity,
                           bio: "Nouveau prestataire Glozz.", mode: mode, latitude: 48.85 + jitter, longitude: 2.34 + jitter,
                           rating: 0, reviewCount: 0, googleRating: 0, googleReviewCount: 0,
                           offers: SeedData.offers(serviceIDs, factor: 1), status: .pending, availableNow: false,
                           joinedAt: Date(), symbol: "sparkles")
        p.waterless = waterless
        p.taxID = taxID
        p.birthDate = birthDate
        p.fiscalAddress = fiscalAddress
        p.rcProInsurer = insurer
        p.rcProValidUntil = rcProUntil
        pros.append(p)
    }

    // MARK: Pro – missions

    func accept(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status == .pending else { return }
        bookings[i].status = .accepted
        appendSystem(bookingID, "Réservation confirmée par le professionnel.")
    }

    /// Refusing is the pro's right; it never affects ranking.
    func refuse(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status == .pending else { return }
        bookings[i].status = .cancelled
        bookings[i].cancelledBy = .pro
        refundCredit(bookings[i])
        appendSystem(bookingID, "Le professionnel n'est pas disponible. Vous n'avez pas été débité.")
    }

    func proCancel(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status.cancellable else { return }
        bookings[i].status = .cancelled
        bookings[i].cancelledBy = .pro
        refundCredit(bookings[i])
        appendSystem(bookingID, "Le professionnel a annulé la réservation. Remboursement intégral.")
    }

    func setEnRoute(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status == .accepted else { return }
        bookings[i].status = .enRoute
        bookings[i].enRouteAt = Date()
        appendSystem(bookingID, "Votre pro est en route. Suivez son arrivée en direct.")
    }

    func proposeSupplement(_ bookingID: String, level: Int, price: Double, note: String, photo: String?) {
        guard let i = index(bookingID) else { return }
        bookings[i].supplements.append(Supplement(level: level, note: note, price: price, photo: photo))
        appendSystem(bookingID, "Le pro propose un supplément niveau \(level) (\(price.euros)) : \(note). À accepter avant le début.")
    }

    func addPhotos(_ bookingID: String, before: [String] = [], after: [String] = []) {
        guard let i = index(bookingID) else { return }
        bookings[i].beforePhotos += before
        bookings[i].afterPhotos += after
    }

    func start(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status.awaitingService,
              !bookings[i].beforePhotos.isEmpty, !bookings[i].hasPendingSupplement else { return }
        bookings[i].status = .inProgress
        bookings[i].startedAt = Date()
        appendSystem(bookingID, "Le professionnel a pris les photos « avant » et commencé la prestation.")
    }

    func finish(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status == .inProgress, !bookings[i].afterPhotos.isEmpty else { return }
        bookings[i].status = .awaitingValidation
        bookings[i].finishedAt = Date()
        appendSystem(bookingID, "Prestation terminée. Vérifiez les photos et validez, ou signalez un problème sous 48 h. Sans réponse, elle sera validée automatiquement.")
    }

    func markNoShow(_ bookingID: String) {
        guard let i = index(bookingID), bookings[i].status.awaitingService else { return }
        let policy = pro(bookings[i].proID)?.policy ?? .moderee
        bookings[i].noShow = true
        bookings[i].cancelledBy = .pro
        bookings[i].cancellationFee = (bookings[i].price * policy.noShowFee).rounded()
        bookings[i].status = .cancelled
        appendSystem(bookingID, "Client absent au rendez-vous. Frais d'absence : \(bookings[i].cancellationFee.euros).")
    }

    /// Automatic progressive sanctions: 1 warning, 2 photos required, 3 suspension.
    /// An admin can cancel an abusive report, which lowers the level again.
    func reportClient(_ bookingID: String, reason: String) {
        guard let i = index(bookingID) else { return }
        let b = bookings[i]
        bookings[i].clientReported = true
        reports.append(ClientReport(clientID: b.clientID, proID: b.proID, bookingID: b.id, reason: reason, date: Date()))
        recomputeSanction(b.clientID)
    }

    func cancelReport(_ reportID: String) {
        guard let r = reports.firstIndex(where: { $0.id == reportID }) else { return }
        reports[r].cancelled = true
        let clientID = reports[r].clientID
        recomputeSanction(clientID)
        log("Signalement annulé (abusif) pour \(client(clientID)?.name ?? clientID)")
    }

    private func recomputeSanction(_ clientID: String) {
        let count = reports.filter { $0.clientID == clientID && $0.cancelled != true }.count
        guard let c = clients.firstIndex(where: { $0.id == clientID }) else { return }
        clients[c].sanctionLevel = min(3, count)
    }

    func reports(for clientID: String) -> [ClientReport] { reports.filter { $0.clientID == clientID } }

    func updatePro(_ pro: ProProfile) {
        guard let i = pros.firstIndex(where: { $0.id == pro.id }) else { return }
        pros[i] = pro
    }

    func updateCurrentPro(_ update: (inout ProProfile) -> Void) {
        guard let i = pros.firstIndex(where: { $0.id == currentProID }) else { return }
        update(&pros[i])
    }

    func contestSuspension(_ text: String) {
        updateCurrentPro { $0.contestation = text }
    }

    // MARK: Messaging

    /// Names and contact details are never exchanged: phone numbers and e-mails are masked.
    static func mask(_ text: String) -> String {
        var t = text
        let patterns = [
            #"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}"#,
            #"(\+33|0033|0)\s*[1-9]([\s.\-]*\d{2}){4}"#,
            #"\b\d{10}\b"#
        ]
        for p in patterns {
            t = t.replacingOccurrences(of: p, with: "[coordonnées masquées]", options: [.regularExpression, .caseInsensitive])
        }
        return t
    }

    func send(_ text: String, in bookingID: String, as sender: Sender) {
        let body = sender == .system ? text : Self.mask(text)
        let msg = ChatMessage(sender: sender, text: body, date: Date())
        if let i = threads.firstIndex(where: { $0.bookingID == bookingID }) {
            threads[i].messages.append(msg)
        } else {
            threads.append(ChatThread(bookingID: bookingID, messages: [msg]))
        }
    }

    private func appendSystem(_ bookingID: String, _ text: String) {
        send(text, in: bookingID, as: .system)
    }

    // MARK: Admin

    func setProStatus(_ id: String, _ status: ProStatus, reason: String? = nil) {
        guard let i = pros.firstIndex(where: { $0.id == id }) else { return }
        log("\(pros[i].name) : statut → \(status.label)\(reason.map { " (\($0))" } ?? "")")
        pros[i].status = status
        if status == .suspended {
            pros[i].suspensionReason = reason
            pros[i].suspensionDate = Date()
            pros[i].contestation = nil
            pros[i].availableNow = false
        } else {
            pros[i].suspensionReason = nil
            pros[i].suspensionDate = nil
            pros[i].contestation = nil
        }
    }

    func setClientSanction(_ id: String, level: Int) {
        guard let c = clients.firstIndex(where: { $0.id == id }) else { return }
        clients[c].sanctionLevel = max(0, min(3, level))
        log("\(clients[c].name) : sanction → \(clients[c].sanctionLabel)")
    }

    func resolveClaim(_ bookingID: String, _ status: ClaimStatus) {
        guard let i = index(bookingID), var claim = bookings[i].claim else { return }
        claim.status = status
        if status == .refunded { claim.refund = bookings[i].total }
        bookings[i].claim = claim
        log("Réclamation \(bookingID) → \(status.label)")
        switch status {
        case .retouche: appendSystem(bookingID, "Réclamation : le pro va repasser pour une retouche gratuite.")
        case .refunded: appendSystem(bookingID, "Réclamation : remboursement de \(claim.refund.euros) (limité au prix de la prestation).")
        case .transmitted: appendSystem(bookingID, "Dommage transmis à l'assureur RC Pro « biens confiés » du pro.")
        case .closed: appendSystem(bookingID, "Réclamation close.")
        case .open: break
        }
        if status != .open && bookings[i].status == .awaitingValidation { validate(bookingID) }
    }

    func setSponsored(_ proID: String, _ on: Bool) {
        guard let i = pros.firstIndex(where: { $0.id == proID }) else { return }
        pros[i].sponsored = on
        pros[i].sponsoredSince = on ? Date() : nil
        log("\(pros[i].name) : mise en avant \(on ? "activée" : "retirée")")
    }

    func tracking(for prospect: Prospect) -> ProspectTracking {
        prospectTracking[prospect.n] ?? ProspectTracking()
    }

    func setTracking(_ t: ProspectTracking, for prospect: Prospect) {
        prospectTracking[prospect.n] = t
    }

    // MARK: Money

    /// Commission paid by the pro: lower rate when the pro brought this client to Glozz.
    func commissionRate(for booking: Booking) -> Double {
        client(booking.clientID)?.broughtByProID == booking.proID ? growth.commissionBroughtRate : commissionRate
    }

    func commission(of booking: Booking) -> Double { (booking.gross * commissionRate(for: booking) * 100).rounded() / 100 }

    /// What Glozz keeps: commission minus the Glozz Pass discount it funds.
    func glozzNet(of booking: Booking) -> Double { commission(of: booking) - (booking.passDiscount ?? 0) }

    /// Urssaf withholding on the pro's net, only for services done from 1 Jan 2027.
    func urssaf(of booking: Booking) -> Double {
        guard booking.date >= Self.urssafStart else { return 0 }
        return ((booking.gross - commission(of: booking)) * urssafRate * 100).rounded() / 100
    }

    func proNet(of booking: Booking) -> Double {
        booking.gross - commission(of: booking) - urssaf(of: booking) + booking.tip
    }

    var doneBookings: [Booking] { bookings.filter { $0.status == .done } }

    func volume(since date: Date) -> Double {
        doneBookings.filter { $0.date >= date }.reduce(0) { $0 + $1.gross }
    }

    var startOfMonth: Date {
        Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    }

    /// Next weekly payout (Monday).
    var nextPayoutDate: Date {
        let cal = Calendar.current
        var c = DateComponents()
        c.weekday = 2
        return cal.nextDate(after: Date(), matching: c, matchingPolicy: .nextTime) ?? Date()
    }

    func weeklyCounts(weeks: Int = 5, proID: String? = nil) -> [(label: String, count: Int, revenue: Double)] {
        let cal = Calendar.current
        let now = Date()
        return (0..<weeks).reversed().map { w in
            let end = cal.date(byAdding: .day, value: -7 * w, to: now) ?? now
            let start = cal.date(byAdding: .day, value: -7, to: end) ?? end
            let list = bookings.filter { $0.date > start && $0.date <= end && $0.status != .cancelled && (proID == nil || $0.proID == proID) }
            return ("S\(weeks - w)", list.count, list.reduce(0) { $0 + $1.gross })
        }
    }

    var openClaims: [Booking] { bookings.filter { ($0.claim?.status ?? .closed) == .open } }
    var allClaims: [Booking] { bookings.filter { $0.claim != nil }.sorted { ($0.claim?.date ?? .distantPast) > ($1.claim?.date ?? .distantPast) } }
    var businessClients: [ClientProfile] { clients.filter(\.isBusiness) }
    var sponsoredPros: [ProProfile] { pros.filter(\.sponsored) }

    func monthlyBookings(for clientID: String, month: Date = Date()) -> [Booking] {
        let cal = Calendar.current
        return bookings.filter {
            $0.clientID == clientID && $0.status == .done && cal.isDate($0.date, equalTo: month, toGranularity: .month)
        }.sorted { $0.date < $1.date }
    }
}

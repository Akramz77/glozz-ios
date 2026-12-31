import Foundation
import CoreLocation

/// Growth features: loyalty, Glow Score, Pass, Trust Score, Radar, Showroom, moderation, audit.
extension AppStore {

    // MARK: Audit

    func log(_ action: String, actor: String = "Admin") {
        growth.audit.insert(AuditEntry(actor: actor, action: action), at: 0)
        if growth.audit.count > 300 { growth.audit.removeLast(growth.audit.count - 300) }
    }

    // MARK: Loyalty

    func addPoints(_ clientID: String, _ n: Int) {
        guard let c = clients.firstIndex(where: { $0.id == clientID }) else { return }
        clients[c].glowPoints = (clients[c].glowPoints ?? 0) + n
    }

    func grantBadge(_ clientID: String, _ id: String) {
        guard let c = clients.firstIndex(where: { $0.id == clientID }) else { return }
        var list = clients[c].badges ?? []
        guard !list.contains(id) else { return }
        list.append(id)
        clients[c].badges = list
    }

    func points(_ client: ClientProfile?) -> Int { client?.glowPoints ?? 0 }

    func rewardValidation(_ b: Booking) {
        addPoints(b.clientID, GlowPointsRule.booking)
        grantBadge(b.clientID, "first")
        if b.items.contains(where: { $0.serviceID.contains("ceram") }) { grantBadge(b.clientID, "ceramic") }
        let street = bookings.filter { $0.clientID == b.clientID && $0.status == .done && $0.parking == .rue }.count
        if street >= 5 { grantBadge(b.clientID, "waterless5") }
        guard let c = clients.firstIndex(where: { $0.id == b.clientID }) else { return }
        if let v = clients[c].vehicles.firstIndex(where: { b.vehicle.hasPrefix($0.name) }) {
            clients[c].vehicles[v].glowScore = 100
            clients[c].vehicles[v].glowUpdatedAt = Date()
        }
    }

    // MARK: Glow Score

    /// Displayed score: last known value, minus ~1.2 point per day and the current weather penalty.
    func glowScore(_ v: Vehicle) -> Int {
        let base = Double(v.glowScore ?? 70)
        let days = v.glowUpdatedAt.map { max(0, Date().timeIntervalSince($0) / 86_400) } ?? 6
        return Int(max(5, min(100, base - days * 1.2 - weatherPenalty)).rounded())
    }

    func applyScan(vehicleID: String, score: Int, summary: String) {
        updateCurrentClient { c in
            guard let i = c.vehicles.firstIndex(where: { $0.id == vehicleID }) else { return }
            c.vehicles[i].glowScore = max(0, min(100, score))
            c.vehicles[i].glowUpdatedAt = Date()
            c.vehicles[i].lastScanSummary = summary
        }
        grantBadge(currentClientID, "scan")
    }

    // MARK: Pass

    func subscribePass() {
        updateCurrentClient { $0.hasPass = true; $0.passSince = Date() }
    }

    func cancelPass() {
        updateCurrentClient { $0.hasPass = false; $0.passSince = nil }
    }

    // MARK: Pro: arrival, availability

    func setArrived(_ bookingID: String) {
        guard let i = bookings.firstIndex(where: { $0.id == bookingID }),
              bookings[i].status == .enRoute || bookings[i].status == .accepted else { return }
        bookings[i].status = .arrived
        bookings[i].arrivedAt = Date()
        send("Votre pro est arrivé. Il prend les photos « avant » puis commence.", in: bookingID, as: .system)
    }

    /// "Dispo maintenant" needs a valid RC Pro and an end time. Returns an error message if refused.
    @discardableResult
    func setAvailableNow(_ on: Bool, until: Date?) -> String? {
        guard let p = currentPro else { return nil }
        if on {
            guard p.rcProValid else { return "Ajoutez une attestation RC Pro valide pour passer « Dispo maintenant »." }
            guard let until, until > Date() else { return "Choisissez une heure de fin." }
            updateCurrentPro { $0.availableNow = true; $0.availableUntil = until }
        } else {
            updateCurrentPro { $0.availableNow = false; $0.availableUntil = nil }
        }
        return nil
    }

    func refreshAvailability() {
        let now = Date()
        for i in pros.indices where pros[i].availableNow {
            if let until = pros[i].availableUntil, until < now {
                pros[i].availableNow = false
                pros[i].availableUntil = nil
            }
        }
    }

    // MARK: Trust Score

    struct TrustBreakdown {
        var score: Int
        var rating: Double
        var punctuality: Double
        var photos: Double
        var disputes: Double
    }

    /// Rating 40 %, punctuality 25 %, photo proof 20 %, disputes 15 %. Refusals never count.
    func trust(_ pro: ProProfile) -> TrustBreakdown {
        let list = bookings.filter { $0.proID == pro.id && $0.status == .done }
        let ratingValue = pro.reviewCount > 0 ? pro.rating : (pro.googleRating > 0 ? pro.googleRating : 4.5)
        let rating = ratingValue / 5
        let timed = list.filter { $0.arrivedAt != nil || $0.startedAt != nil }
        let onTime = timed.filter { (($0.arrivedAt ?? $0.startedAt) ?? .distantFuture) <= $0.date.addingTimeInterval(600) }
        let punctuality = timed.isEmpty ? 0.95 : Double(onTime.count) / Double(timed.count)
        let photos = list.isEmpty ? 0.9 : Double(list.filter { !$0.beforePhotos.isEmpty && !$0.afterPhotos.isEmpty }.count) / Double(list.count)
        let claims = list.filter { $0.claim != nil }.count
        let disputes = list.isEmpty ? 1 : max(0, 1 - Double(claims) / Double(list.count) * 4)
        let score = Int((rating * 40 + punctuality * 25 + photos * 20 + disputes * 15).rounded())
        return TrustBreakdown(score: score, rating: rating, punctuality: punctuality, photos: photos, disputes: disputes)
    }

    func trustScore(_ pro: ProProfile) -> Int { trust(pro).score }

    // MARK: Private client note (pro side)

    func setPrivateNote(_ bookingID: String, rating: Int, note: String) {
        guard let i = bookings.firstIndex(where: { $0.id == bookingID }) else { return }
        bookings[i].proPrivateRating = rating
        bookings[i].proPrivateNote = note.isEmpty ? nil : note
    }

    /// "Client fiable": rated 4+ on average by pros, at least one note, no active report.
    func isReliable(_ clientID: String) -> Bool {
        let notes = bookings.filter { $0.clientID == clientID }.compactMap(\.proPrivateRating)
        guard !notes.isEmpty else { return false }
        let avg = Double(notes.reduce(0, +)) / Double(notes.count)
        let reported = reports.contains { $0.clientID == clientID && $0.cancelled != true }
        return avg >= 4 && !reported
    }

    // MARK: Radar

    struct ZoneDemand: Identifiable {
        var zone: RadarZone
        var level: Int        // 0-100
        var expected: Int     // estimated requests in the window
        var id: String { zone.id }
    }

    func nearestZone(to c: CLLocationCoordinate2D) -> RadarZone {
        let loc = CLLocation(latitude: c.latitude, longitude: c.longitude)
        return RadarZone.all.min {
            loc.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))
                < loc.distance(from: CLLocation(latitude: $1.latitude, longitude: $1.longitude))
        } ?? RadarZone.all[0]
    }

    /// Aggregated estimate per zone: past bookings near each zone, time window, weather. Never a client address.
    func radarDemand(_ window: RadarWindow) -> [ZoneDemand] {
        var counts: [String: Int] = [:]
        for b in bookings where b.status != .cancelled {
            let zoneID: String
            if b.clientID == currentClientID {
                zoneID = nearestZone(to: SeedData.clientHome).id
            } else if let p = pro(b.proID) {
                zoneID = nearestZone(to: p.coordinate).id
            } else { continue }
            counts[zoneID, default: 0] += 1
        }
        let maxCount = max(1, counts.values.max() ?? 1)
        let windowFactor: Double = switch window {
        case .now: 0.8
        case .tonight: 1.0
        case .tomorrow: 1.25
        }
        let weatherFactor = 1 + min(0.4, weatherPenalty / 20)
        let hour = Calendar.current.component(.hour, from: Date())
        return RadarZone.all.enumerated().map { i, z in
            let history = Double(counts[z.id] ?? 0) / Double(maxCount)
            let rhythm = 0.35 + 0.15 * sin(Double(hour + i * 3) / 3)
            let raw = (history * 0.6 + rhythm) * windowFactor * weatherFactor
            let level = Int(max(8, min(100, raw * 85)))
            return ZoneDemand(zone: z, level: level, expected: max(1, level / 14))
        }.sorted { $0.level > $1.level }
    }

    func positionPro(in zoneID: String?) {
        updateCurrentPro { $0.positionedZone = zoneID }
    }

    // MARK: Showroom & moderation

    func setShowroomConsent(_ bookingID: String, _ on: Bool) {
        guard let i = bookings.firstIndex(where: { $0.id == bookingID }) else { return }
        bookings[i].showroomConsent = on
        if !on { growth.posts.removeAll { $0.bookingID == bookingID } }
    }

    func publishPost(bookingID: String, caption: String) -> Bool {
        guard let b = booking(bookingID), b.showroomConsent == true,
              let before = b.beforePhotos.first, let after = b.afterPhotos.first else { return false }
        if growth.posts.contains(where: { $0.bookingID == bookingID }) { return false }
        growth.posts.insert(ShowroomPost(proID: b.proID, bookingID: bookingID, before: before, after: after, caption: caption), at: 0)
        return true
    }

    func posts(for proID: String, approvedOnly: Bool) -> [ShowroomPost] {
        growth.posts.filter { $0.proID == proID && (!approvedOnly || $0.status == .approved) }
    }

    func moderatePost(_ id: String, _ status: ModerationStatus) {
        guard let i = growth.posts.firstIndex(where: { $0.id == id }) else { return }
        growth.posts[i].status = status
        log("Showroom \(pro(growth.posts[i].proID)?.name ?? "") : \(status.label)")
    }

    func deletePost(_ id: String) {
        growth.posts.removeAll { $0.id == id }
    }

    func reelShared(bookingID: String) {
        guard let b = booking(bookingID) else { return }
        addPoints(b.clientID, GlowPointsRule.reel)
        grantBadge(b.clientID, "reel")
    }

    // MARK: Announcements

    func addAnnouncement(title: String, body: String, audience: AnnouncementAudience) {
        growth.announcements.insert(Announcement(title: title, body: body, audience: audience), at: 0)
        log("Annonce publiée : \(title) (\(audience.label))")
    }

    func deleteAnnouncement(_ id: String) {
        growth.announcements.removeAll { $0.id == id }
        log("Annonce supprimée")
    }

    func dismissAnnouncement(_ id: String) {
        guard !growth.dismissedAnnouncements.contains(id) else { return }
        growth.dismissedAnnouncements.append(id)
    }

    func announcements(for audience: AnnouncementAudience) -> [Announcement] {
        growth.announcements.filter {
            ($0.audience == .all || $0.audience == audience) && !growth.dismissedAnnouncements.contains($0.id)
        }
    }

    // MARK: Zone sponsorship (sold on Glozz Studio web, managed by admin)

    func addZoneSponsor(proID: String, zone: String, level: BoostLevel) {
        growth.zoneSponsors.append(ZoneSponsor(proID: proID, zone: zone, level: level))
        if let i = pros.firstIndex(where: { $0.id == proID }), !pros[i].sponsored {
            pros[i].sponsored = true
            pros[i].sponsoredSince = Date()
        }
        log("\(pro(proID)?.name ?? proID) : \(level.label) sur \(RadarZone.all.first { $0.id == zone }?.name ?? zone)")
    }

    func removeZoneSponsor(_ id: String) {
        guard let s = growth.zoneSponsors.first(where: { $0.id == id }) else { return }
        growth.zoneSponsors.removeAll { $0.id == id }
        if !growth.zoneSponsors.contains(where: { $0.proID == s.proID }),
           let i = pros.firstIndex(where: { $0.id == s.proID }) {
            pros[i].sponsored = false
            pros[i].sponsoredSince = nil
        }
        log("\(pro(s.proID)?.name ?? s.proID) : \(s.level.label) retiré")
    }

    func sponsors(for proID: String) -> [ZoneSponsor] { growth.zoneSponsors.filter { $0.proID == proID } }
}

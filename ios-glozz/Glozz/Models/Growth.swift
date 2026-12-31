import SwiftUI
import CoreLocation

// MARK: - Loyalty

enum GlowTier: String, CaseIterable, Identifiable {
    case bronze, silver, gold, diamond
    var id: String { rawValue }
    var label: String {
        switch self {
        case .bronze: "Bronze"
        case .silver: "Silver"
        case .gold: "Gold"
        case .diamond: "Diamond"
        }
    }
    var threshold: Int {
        switch self {
        case .bronze: 0
        case .silver: 500
        case .gold: 1500
        case .diamond: 4000
        }
    }
    var icon: String {
        switch self {
        case .bronze: "seal"
        case .silver: "seal.fill"
        case .gold: "star.circle.fill"
        case .diamond: "diamond.fill"
        }
    }
    var perk: String {
        switch self {
        case .bronze: "Vos points s'accumulent à chaque prestation."
        case .silver: "Accès prioritaire aux créneaux du week-end."
        case .gold: "Un lavage extérieur offert chaque trimestre."
        case .diamond: "Un pro dédié et une céramique offerte par an."
        }
    }
    static func tier(for points: Int) -> GlowTier {
        allCases.last { points >= $0.threshold } ?? .bronze
    }
    var next: GlowTier? {
        let all = Self.allCases
        guard let i = all.firstIndex(of: self), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
}

enum GlowPointsRule {
    static let booking = 100
    static let review = 30
    static let reel = 50
    static let referral = 200
}

struct GlowBadge: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String

    static let all: [GlowBadge] = [
        .init(id: "first", title: "Premier éclat", detail: "Première prestation validée", icon: "sparkle"),
        .init(id: "ceramic", title: "Première céramique", detail: "Une protection céramique réalisée", icon: "shield.lefthalf.filled"),
        .init(id: "waterless5", title: "5 lavages sans eau", detail: "5 prestations validées dans la rue, sans eau", icon: "drop.triangle"),
        .init(id: "reel", title: "Star du reel", detail: "Un avant/après partagé", icon: "play.rectangle.fill"),
        .init(id: "scan", title: "Œil de lynx", detail: "Premier scan IA de votre voiture", icon: "viewfinder"),
        .init(id: "sponsor", title: "Ambassadeur", detail: "Un ami parrainé", icon: "person.2.fill")
    ]
    static func find(_ id: String) -> GlowBadge? { all.first { $0.id == id } }
}

// MARK: - Showroom, moderation, announcements, audit

enum ModerationStatus: String, Codable {
    case pending, approved, rejected
    var label: String {
        switch self {
        case .pending: "En modération"
        case .approved: "Publié"
        case .rejected: "Refusé"
        }
    }
    var color: Color {
        switch self {
        case .pending: .warning
        case .approved: .success
        case .rejected: .danger
        }
    }
}

struct ShowroomPost: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var proID: String
    var bookingID: String
    var before: String
    var after: String
    var caption: String
    var status: ModerationStatus = .pending
    var date: Date = Date()
}

enum AnnouncementAudience: String, Codable, CaseIterable, Identifiable {
    case all, clients, pros
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: "Tout le monde"
        case .clients: "Clients"
        case .pros: "Pros"
        }
    }
}

struct Announcement: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var title: String
    var body: String
    var audience: AnnouncementAudience
    var date: Date = Date()
}

struct AuditEntry: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var actor: String
    var action: String
    var date: Date = Date()
}

enum BoostLevel: String, Codable, CaseIterable, Identifiable {
    case boost, elite
    var id: String { rawValue }
    var label: String { self == .boost ? "Boost" : "Elite" }
}

/// One sponsorship slot: a pro boosted in one zone (sold on the Glozz Studio website).
struct ZoneSponsor: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var proID: String
    var zone: String
    var level: BoostLevel
    var since: Date = Date()
}

// MARK: - Radar zones

struct RadarZone: Identifiable, Hashable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    static let all: [RadarZone] = [
        .init(id: "boulogne", name: "Boulogne", latitude: 48.8352, longitude: 2.2410),
        .init(id: "issy", name: "Issy", latitude: 48.8245, longitude: 2.2700),
        .init(id: "p15", name: "Paris 15e", latitude: 48.8412, longitude: 2.2995),
        .init(id: "p16", name: "Paris 16e", latitude: 48.8637, longitude: 2.2769),
        .init(id: "p17", name: "Paris 17e", latitude: 48.8873, longitude: 2.3067),
        .init(id: "neuilly", name: "Neuilly", latitude: 48.8846, longitude: 2.2697),
        .init(id: "p8", name: "Paris 8e", latitude: 48.8728, longitude: 2.3126),
        .init(id: "p1", name: "Paris 1er", latitude: 48.8606, longitude: 2.3376),
        .init(id: "p11", name: "Paris 11e", latitude: 48.8590, longitude: 2.3790),
        .init(id: "levallois", name: "Levallois", latitude: 48.8950, longitude: 2.2870)
    ]
}

enum RadarWindow: String, CaseIterable, Identifiable {
    case now, tonight, tomorrow
    var id: String { rawValue }
    var label: String {
        switch self {
        case .now: "Maintenant"
        case .tonight: "Ce soir"
        case .tomorrow: "Demain matin"
        }
    }
}

// MARK: - Persisted growth state (separate file, tolerant decoding)

struct GrowthState: Codable {
    var onboardingDone = false
    var aiConsent = false
    var notificationsAsked = false
    var commissionBroughtRate = 0.06
    var passPrice = 8.99
    var passDiscountRate = 0.10
    var boostPrice = 29.0
    var elitePrice = 59.0
    var posts: [ShowroomPost] = []
    var announcements: [Announcement] = []
    var audit: [AuditEntry] = []
    var zoneSponsors: [ZoneSponsor] = []
    var dismissedAnnouncements: [String] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GrowthState()
        onboardingDone = try c.decodeIfPresent(Bool.self, forKey: .onboardingDone) ?? d.onboardingDone
        aiConsent = try c.decodeIfPresent(Bool.self, forKey: .aiConsent) ?? d.aiConsent
        notificationsAsked = try c.decodeIfPresent(Bool.self, forKey: .notificationsAsked) ?? d.notificationsAsked
        commissionBroughtRate = try c.decodeIfPresent(Double.self, forKey: .commissionBroughtRate) ?? d.commissionBroughtRate
        passPrice = try c.decodeIfPresent(Double.self, forKey: .passPrice) ?? d.passPrice
        passDiscountRate = try c.decodeIfPresent(Double.self, forKey: .passDiscountRate) ?? d.passDiscountRate
        boostPrice = try c.decodeIfPresent(Double.self, forKey: .boostPrice) ?? d.boostPrice
        elitePrice = try c.decodeIfPresent(Double.self, forKey: .elitePrice) ?? d.elitePrice
        posts = try c.decodeIfPresent([ShowroomPost].self, forKey: .posts) ?? []
        announcements = try c.decodeIfPresent([Announcement].self, forKey: .announcements) ?? []
        audit = try c.decodeIfPresent([AuditEntry].self, forKey: .audit) ?? []
        zoneSponsors = try c.decodeIfPresent([ZoneSponsor].self, forKey: .zoneSponsors) ?? []
        dismissedAnnouncements = try c.decodeIfPresent([String].self, forKey: .dismissedAnnouncements) ?? []
    }
}

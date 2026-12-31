import SwiftUI
import CoreLocation

enum AppRole: String, Codable, CaseIterable, Identifiable {
    case client, pro, admin
    var id: String { rawValue }
    var label: String {
        switch self {
        case .client: "Espace client"
        case .pro: "Espace pro"
        case .admin: "Espace admin"
        }
    }
    var icon: String {
        switch self {
        case .client: "car.fill"
        case .pro: "wrench.and.screwdriver.fill"
        case .admin: "chart.bar.xaxis"
        }
    }
}

// MARK: - Catalogue

enum ServiceCategory: String, Codable, CaseIterable, Identifiable {
    case lavage, detailing, autres
    var id: String { rawValue }
    var label: String {
        switch self {
        case .lavage: "Lavage"
        case .detailing: "Detailing"
        case .autres: "Autres"
        }
    }
}

struct ServiceItem: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var category: ServiceCategory
    var summary: String
    var includes: [String]
    var durationMinutes: Int
    var basePrice: Double
    var image: String
    var atelierAdvised: Bool = false
    var productRequired: Bool = false

    var durationLabel: String { durationMinutes.durationLabel }
}

extension Int {
    var durationLabel: String {
        self >= 60
            ? (self % 60 == 0 ? "\(self / 60) h" : "\(self / 60) h \(self % 60)")
            : "\(self) min"
    }
}

/// Vehicle size sets the price.
enum VehicleSize: String, Codable, CaseIterable, Identifiable {
    case moto, citadine, compacte, berline, suv, utilitaire
    var id: String { rawValue }
    var label: String {
        switch self {
        case .moto: "Moto / scooter"
        case .citadine: "Citadine"
        case .compacte: "Compacte"
        case .berline: "Berline / break"
        case .suv: "SUV / monospace"
        case .utilitaire: "Utilitaire / van"
        }
    }
    var multiplier: Double {
        switch self {
        case .moto: 0.7
        case .citadine: 1.0
        case .compacte: 1.1
        case .berline: 1.2
        case .suv: 1.35
        case .utilitaire: 1.55
        }
    }
    var icon: String {
        switch self {
        case .utilitaire: "box.truck"
        case .suv: "suv.side"
        case .moto: "scooter"
        default: "car.side"
        }
    }
}

enum VehicleCondition: String, Codable, CaseIterable, Identifiable {
    case propre, normal, sale, tresSale
    var id: String { rawValue }
    var label: String {
        switch self {
        case .propre: "Propre (entretien)"
        case .normal: "Normal"
        case .sale: "Plus sale que la normale"
        case .tresSale: "Très sale (poils, boue, taches)"
        }
    }
}

enum ParkingSpot: String, Codable, CaseIterable, Identifiable {
    case rue, parking, prive
    var id: String { rawValue }
    var label: String {
        switch self {
        case .rue: "Dans la rue"
        case .parking: "Parking ou garage"
        case .prive: "Cour ou allée privée"
        }
    }
}

enum LocationChoice: String, Codable, CaseIterable, Identifiable {
    case domicile, atelier, any
    var id: String { rawValue }
    var label: String {
        switch self {
        case .domicile: "À domicile"
        case .atelier: "En atelier"
        case .any: "Peu importe"
        }
    }
    var icon: String {
        switch self {
        case .domicile: "house"
        case .atelier: "building.2"
        case .any: "arrow.triangle.branch"
        }
    }
}

struct Vehicle: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var plate: String
    var size: VehicleSize
    /// 0-100, 100 right after a validated service, then decays with time and weather; reset by each AI scan.
    var glowScore: Int?
    var glowUpdatedAt: Date?
    var lastScanSummary: String?
}

// MARK: - Pros

enum ProStatus: String, Codable {
    case pending, active, suspended
    var label: String {
        switch self {
        case .pending: "En attente"
        case .active: "Actif"
        case .suspended: "Suspendu"
        }
    }
    var color: Color {
        switch self {
        case .pending: .warning
        case .active: .success
        case .suspended: .danger
        }
    }
}

enum InterventionMode: String, Codable, CaseIterable {
    case domicile, atelier, both
    var label: String {
        switch self {
        case .domicile: "À domicile"
        case .atelier: "En atelier"
        case .both: "Domicile & atelier"
        }
    }
    func matches(_ choice: LocationChoice) -> Bool {
        switch choice {
        case .any: true
        case .domicile: self != .atelier
        case .atelier: self != .domicile
        }
    }
}

enum CancellationPolicy: String, Codable, CaseIterable, Identifiable {
    case souple, moderee, stricte
    var id: String { rawValue }
    var label: String {
        switch self {
        case .souple: "Souple"
        case .moderee: "Modérée"
        case .stricte: "Stricte"
        }
    }
    var freeUntilHours: Double {
        switch self {
        case .souple: 24
        case .moderee: 48
        case .stricte: 72
        }
    }
    var lateFee: Double {
        switch self {
        case .souple: 0.3
        case .moderee: 0.5
        case .stricte: 0.8
        }
    }
    var noShowFee: Double {
        switch self {
        case .souple: 0.5
        case .moderee: 0.75
        case .stricte: 1.0
        }
    }
    var summary: String {
        "Gratuite jusqu'à \(Int(freeUntilHours)) h avant, puis \(Int(lateFee * 100)) % du prix. Absence du client : \(Int(noShowFee * 100)) %."
    }
}

struct ProOffer: Identifiable, Codable, Hashable {
    var id: String { serviceID }
    var serviceID: String
    var price: Double
    var durationMinutes: Int
    var products: String
    var technique: String
    /// Optional price per vehicle size (rawValue -> price). Falls back to price x size multiplier.
    var sizePrices: [String: Double]?
}

struct ProProfile: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var manager: String
    var city: String
    var district: String
    var phone: String
    var email: String
    var siret: String
    var activity: String
    var bio: String
    var mode: InterventionMode
    var latitude: Double
    var longitude: Double
    var rating: Double
    var reviewCount: Int
    var googleRating: Double
    var googleReviewCount: Int
    var offers: [ProOffer]
    var status: ProStatus
    var availableNow: Bool
    var joinedAt: Date
    var symbol: String
    var radiusKm: Double = 10
    var waterless: Bool = true
    var policy: CancellationPolicy = .moderee
    var sponsored: Bool = false
    var sponsoredSince: Date?
    // DAC7 & insurance
    var taxID: String = ""
    var birthDate: Date?
    var fiscalAddress: String = ""
    var rcProInsurer: String = ""
    var rcProValidUntil: Date?
    // Suspension (human decision, can be contested)
    var suspensionReason: String?
    var suspensionDate: Date?
    var contestation: String?
    /// End of the "Dispo maintenant" window.
    var availableUntil: Date?
    /// Radar zone where the pro positioned himself.
    var positionedZone: String?

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var serviceIDs: [String] { offers.map(\.serviceID) }

    func offer(_ serviceID: String) -> ProOffer? { offers.first { $0.serviceID == serviceID } }

    func price(for serviceID: String, size: VehicleSize) -> Double? {
        guard let o = offer(serviceID) else { return nil }
        if let custom = o.sizePrices?[size.rawValue], custom > 0 { return custom }
        let mult = serviceID == "moto" ? 1 : size.multiplier
        return (o.price * mult).rounded()
    }

    func total(for serviceIDs: [String], size: VehicleSize) -> Double {
        serviceIDs.compactMap { price(for: $0, size: size) }.reduce(0, +)
    }

    func duration(for serviceIDs: [String]) -> Int {
        serviceIDs.compactMap { offer($0)?.durationMinutes }.reduce(0, +)
    }

    func distanceKm(from c: CLLocationCoordinate2D) -> Double {
        let a = CLLocation(latitude: latitude, longitude: longitude)
        let b = CLLocation(latitude: c.latitude, longitude: c.longitude)
        return a.distance(from: b) / 1000
    }

    var dac7Complete: Bool { !taxID.isEmpty && birthDate != nil && !fiscalAddress.isEmpty }
    var rcProValid: Bool { (rcProValidUntil ?? .distantPast) > Date() }
}

// MARK: - Clients

struct ClientProfile: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var email: String
    var phone: String
    var city: String
    var address: String
    var vehicles: [Vehicle]
    var joinedAt: Date
    var referralCode: String
    var credit: Double = 0
    var referredBy: String?
    /// 0 none, 1 warning, 2 photos required, 3 suspended.
    var sanctionLevel: Int = 0
    var isBusiness: Bool = false
    var companyName: String = ""
    var siren: String = ""
    var glowPoints: Int?
    var badges: [String]?
    var hasPass: Bool?
    var passSince: Date?
    var defaultParking: ParkingSpot?
    /// Pro who brought this client to Glozz (lower commission on their bookings together).
    var broughtByProID: String?

    var vehicle: String { vehicles.first.map { "\($0.name) · \($0.plate)" } ?? "" }
    var shortName: String {
        let parts = name.split(separator: " ")
        guard let first = parts.first else { return name }
        if parts.count > 1, let initial = parts.last?.first { return "\(first) \(initial)." }
        return String(first)
    }
    var sanctionLabel: String {
        switch sanctionLevel {
        case 1: "Avertissement"
        case 2: "Photos obligatoires"
        case 3: "Suspendu"
        default: "Aucune sanction"
        }
    }
}

// MARK: - Bookings

enum BookingStatus: String, Codable, CaseIterable {
    case pending, accepted, enRoute, arrived, inProgress, awaitingValidation, done, cancelled
    var label: String {
        switch self {
        case .pending: "En attente"
        case .accepted: "Confirmée"
        case .enRoute: "Pro en route"
        case .arrived: "Sur place"
        case .inProgress: "En cours"
        case .awaitingValidation: "À valider"
        case .done: "Terminée"
        case .cancelled: "Annulée"
        }
    }
    var color: Color {
        switch self {
        case .pending: .warning
        case .accepted: .neonCyan
        case .enRoute, .arrived, .inProgress: .neonPink
        case .awaitingValidation: .warning
        case .done: .success
        case .cancelled: .inkMuted
        }
    }
    var isActive: Bool { self != .done && self != .cancelled }
    var started: Bool { self == .inProgress || self == .awaitingValidation || self == .done }
    /// Confirmed by the pro, service not started yet.
    var awaitingService: Bool { self == .accepted || self == .enRoute || self == .arrived }
    /// A booking can only be cancelled before the service starts.
    var cancellable: Bool { self == .pending || awaitingService }
}

enum Recurrence: String, Codable, CaseIterable, Identifiable {
    case none, weekly, biweekly, monthly
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: "Une seule fois"
        case .weekly: "Chaque semaine"
        case .biweekly: "Toutes les 2 semaines"
        case .monthly: "Chaque mois"
        }
    }
    var days: Int {
        switch self {
        case .none: 0
        case .weekly: 7
        case .biweekly: 14
        case .monthly: 28
        }
    }
}

struct BookingItem: Codable, Hashable, Identifiable {
    var id: String { serviceID }
    var serviceID: String
    var name: String
    var price: Double
}

enum SupplementStatus: String, Codable { case proposed, accepted, declined }

struct Supplement: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var level: Int
    var note: String
    var price: Double
    var photo: String?
    var status: SupplementStatus = .proposed
    var date: Date = Date()

    static func defaultPrice(level: Int) -> Double { [15, 30, 50][max(0, min(2, level - 1))] }
    static func label(level: Int) -> String {
        switch level {
        case 1: "Niveau 1 · poils ou salissures légères"
        case 2: "Niveau 2 · voiture très sale"
        default: "Niveau 3 · état exceptionnel"
        }
    }
}

enum ClaimKind: String, Codable, CaseIterable, Identifiable {
    case qualite, dommage
    var id: String { rawValue }
    var label: String {
        switch self {
        case .qualite: "Réclamation qualité"
        case .dommage: "Déclaration de dommage"
        }
    }
    var detail: String {
        switch self {
        case .qualite: "Le résultat ne correspond pas. Le pro peut d'abord proposer une retouche, puis un remboursement limité au prix de la prestation."
        case .dommage: "Un dommage a été causé au véhicule. Il relève de l'assurance RC Pro « biens confiés » du pro."
        }
    }
}

enum ClaimStatus: String, Codable {
    case open, retouche, refunded, transmitted, closed
    var label: String {
        switch self {
        case .open: "Ouverte"
        case .retouche: "Retouche prévue"
        case .refunded: "Remboursée"
        case .transmitted: "Transmise à l'assureur du pro"
        case .closed: "Close"
        }
    }
}

struct Claim: Codable, Hashable {
    var kind: ClaimKind
    var text: String
    var photos: [String]
    var date: Date
    var status: ClaimStatus = .open
    var refund: Double = 0
}

struct Booking: Identifiable, Codable, Hashable {
    let id: String
    var clientID: String
    var proID: String
    var serviceID: String
    var items: [BookingItem]
    var date: Date
    var asap: Bool = false
    var location: LocationChoice = .domicile
    var address: String
    var vehicle: String
    var vehicleSize: VehicleSize = .compacte
    var condition: VehicleCondition = .normal
    var parking: ParkingSpot = .parking
    var clientPhotos: [String] = []
    var beforePhotos: [String] = []
    var afterPhotos: [String] = []
    /// Price of the selected services (vehicle size included).
    var price: Double
    var discount: Double = 0
    var supplements: [Supplement] = []
    var tip: Double = 0
    var status: BookingStatus
    var createdAt: Date
    var enRouteAt: Date?
    var startedAt: Date?
    var finishedAt: Date?
    var validatedAt: Date?
    var autoValidated = false
    var rating: Int?
    var review: String?
    var executionConsent = false
    var withdrawn = false
    var cancellationFee: Double = 0
    var cancelledBy: Sender?
    var noShow = false
    var recurrence: Recurrence = .none
    var claim: Claim?
    var clientReported = false
    var isBusiness = false
    var invoiceNumber: String?
    var arrivedAt: Date?
    /// Glozz Pass discount (taken on Glozz's commission, not on the pro).
    var passDiscount: Double?
    /// Client agreed that the before/after can appear in the pro's Showroom and reels.
    var showroomConsent: Bool?
    /// Private note from the pro about the client (never shown to the client).
    var proPrivateRating: Int?
    var proPrivateNote: String?
    var tipped: Bool?

    var acceptedSupplements: Double { supplements.filter { $0.status == .accepted }.reduce(0) { $0 + $1.price } }
    /// What the client pays for the service (tip excluded).
    var total: Double { max(0, price + acceptedSupplements - discount - (passDiscount ?? 0)) }
    /// Commission base: services + supplements (discounts are paid by Glozz).
    var gross: Double { price + acceptedSupplements }
    var hasPendingSupplement: Bool { supplements.contains { $0.status == .proposed } }
    var autoValidationDate: Date? { finishedAt?.addingTimeInterval(AppStore.validationHours * 3600) }
    var claimDeadline: Date? { (finishedAt ?? date).addingTimeInterval(AppStore.validationHours * 3600) }
    var serviceNames: String { items.map(\.name).joined(separator: " + ") }
}

enum Sender: String, Codable { case client, pro, system }

struct ChatMessage: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var sender: Sender
    var text: String
    var date: Date
}

struct ChatThread: Identifiable, Codable, Hashable {
    var id: String { bookingID }
    var bookingID: String
    var messages: [ChatMessage]
}

struct ClientReport: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var clientID: String
    var proID: String
    var bookingID: String
    var reason: String
    var date: Date
    /// Cancelled by an admin as abusive: no longer counts toward sanctions.
    var cancelled: Bool?
}

/// What the client asked for in steps 1 to 3 of the booking journey.
struct BookingRequest: Hashable {
    var location: LocationChoice = .any
    var asap = true
    var date: Date = Date()
    var serviceIDs: [String] = []
    var vehicleName = ""
    var plate = ""
    var size: VehicleSize = .compacte
    var condition: VehicleCondition = .normal
    var parking: ParkingSpot = .parking
    var photos: [String] = []
    var address = ""
}

// MARK: - Prospection (from the team's spreadsheet)

enum ProspectStatus: String, Codable, CaseIterable, Identifiable {
    case aContacter, sansReponse, aRappeler, interesse, inscrit, pasInteresse, neplusContacter, ferme
    var id: String { rawValue }
    var label: String {
        switch self {
        case .aContacter: "À contacter"
        case .sansReponse: "Contacté, pas de réponse"
        case .aRappeler: "À rappeler"
        case .interesse: "Intéressé"
        case .inscrit: "Inscrit sur Glozz"
        case .pasInteresse: "Pas intéressé"
        case .neplusContacter: "Ne plus contacter"
        case .ferme: "Fermé ou numéro faux"
        }
    }
    var color: Color {
        switch self {
        case .aContacter: .inkMuted
        case .sansReponse: Color(hex: 0xFFE066)
        case .aRappeler: .warning
        case .interesse: .success
        case .inscrit: .neonCyan
        case .pasInteresse, .neplusContacter, .ferme: Color(hex: 0x5B6478)
        }
    }
}

struct Prospect: Identifiable, Codable, Hashable {
    let n: Int
    let name: String
    let city: String?
    let dept: String?
    let phone: String?
    let email: String?
    let instagram: String?
    let activity: String?
    let services: String?
    let region: String?
    let priority: Int
    let website: String?
    let info: String?
    let kind: String
    var id: Int { n }
}

struct ProspectTracking: Codable, Hashable {
    var status: ProspectStatus = .aContacter
    var owner: String = ""
    var note: String = ""
    var contactedAt: Date?
}

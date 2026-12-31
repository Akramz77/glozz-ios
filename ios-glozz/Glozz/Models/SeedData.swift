import Foundation
import CoreLocation

/// Demo data. Pros come from the team's prospect spreadsheet (Paris); ratings, prices and coordinates are illustrative.
enum SeedData {
    static let clientHome = CLLocationCoordinate2D(latitude: 48.8606, longitude: 2.3376)
    static let demoClientID = "c-sofia"
    static let demoProID = "p-glosscar"

    static let services: [ServiceItem] = [
        // Lavage
        .init(id: "lavage-ext", name: "Lavage extérieur", category: .lavage,
              summary: "Carrosserie, jantes et vitres à la main, sans eau ou à la vapeur.",
              includes: ["Carrosserie à la main", "Jantes et pneus", "Vitres extérieures"],
              durationMinutes: 45, basePrice: 35, image: "svc_lavage"),
        .init(id: "lavage-int", name: "Lavage intérieur", category: .lavage,
              summary: "Aspiration, plastiques, vitres intérieures et finition.",
              includes: ["Aspiration", "Plastiques et joints", "Vitres intérieures"],
              durationMinutes: 60, basePrice: 45, image: "svc_interieur"),
        .init(id: "lavage-complet", name: "Lavage complet", category: .lavage,
              summary: "Intérieur et extérieur. La formule la plus demandée.",
              includes: ["Extérieur complet", "Intérieur complet", "Parfum au choix"],
              durationMinutes: 100, basePrice: 69, image: "svc_domicile"),
        .init(id: "aspiration", name: "Aspiration", category: .lavage,
              summary: "Aspiration profonde de l'habitacle et du coffre.",
              includes: ["Habitacle", "Coffre", "Tapis"],
              durationMinutes: 30, basePrice: 25, image: "svc_interieur"),
        .init(id: "sieges", name: "Nettoyage des sièges", category: .lavage,
              summary: "Injection-extraction des sièges en tissu, séchage.",
              includes: ["Injection-extraction", "Détachage", "Séchage"],
              durationMinutes: 75, basePrice: 59, image: "svc_interieur"),
        .init(id: "moquettes", name: "Moquettes et tapis", category: .lavage,
              summary: "Shampoing des moquettes, tapis et coffre.",
              includes: ["Shampoing", "Extraction", "Anti-odeurs"],
              durationMinutes: 45, basePrice: 39, image: "svc_interieur"),
        .init(id: "ozone", name: "Traitement à l'ozone", category: .lavage,
              summary: "Élimine les odeurs de tabac, d'animaux et d'humidité.",
              includes: ["Désinfection", "Anti-odeurs durable"],
              durationMinutes: 40, basePrice: 45, image: "svc_interieur"),
        .init(id: "demoustication", name: "Démoustication", category: .lavage,
              summary: "Retire insectes et moucherons de la face avant.",
              includes: ["Pare-chocs", "Pare-brise", "Rétroviseurs"],
              durationMinutes: 20, basePrice: 19, image: "svc_lavage"),
        .init(id: "decontamination", name: "Décontamination", category: .lavage,
              summary: "Retire goudron, poussières ferreuses et résine de la carrosserie.",
              includes: ["Décontaminant ferreux", "Argile", "Rinçage"],
              durationMinutes: 90, basePrice: 69, image: "svc_detailing"),
        // Detailing
        .init(id: "polish", name: "Polish", category: .detailing,
              summary: "Lustrage machine pour retirer micro-rayures et hologrammes.",
              includes: ["Décontamination", "Polish machine", "Cire de protection"],
              durationMinutes: 180, basePrice: 149, image: "svc_polish", atelierAdvised: true),
        .init(id: "ceramique", name: "Céramique", category: .detailing,
              summary: "Protection céramique longue durée, effet perlant. Le pro précise le produit.",
              includes: ["Préparation et polish", "Couche céramique", "Certificat"],
              durationMinutes: 360, basePrice: 390, image: "svc_ceramique", atelierAdvised: true, productRequired: true),
        .init(id: "phares", name: "Rénovation des phares", category: .detailing,
              summary: "Phares jaunis rendus transparents, par polymérisation ou polissage.",
              includes: ["Ponçage", "Polymérisation ou polissage", "Protection UV"],
              durationMinutes: 60, basePrice: 69, image: "svc_detailing"),
        .init(id: "cuir", name: "Soin du cuir", category: .detailing,
              summary: "Nettoyage et nourrissage des sièges en cuir.",
              includes: ["Nettoyant cuir", "Lait nourrissant", "Protection"],
              durationMinutes: 75, basePrice: 79, image: "svc_interieur"),
        .init(id: "jantes", name: "Jantes", category: .detailing,
              summary: "Décontamination des jantes, passages de roue et dressing pneus.",
              includes: ["Décontamination", "Passages de roue", "Dressing pneus"],
              durationMinutes: 45, basePrice: 45, image: "svc_detailing"),
        .init(id: "antipluie", name: "Anti-pluie", category: .detailing,
              summary: "Traitement hydrophobe du pare-brise et des vitres.",
              includes: ["Pare-brise", "Vitres latérales"],
              durationMinutes: 20, basePrice: 29, image: "svc_lavage"),
        // Autres
        .init(id: "moteur", name: "Nettoyage moteur", category: .autres,
              summary: "Dégraissage du compartiment moteur et protection des plastiques.",
              includes: ["Dégraissage", "Rinçage contrôlé", "Rénovateur plastiques"],
              durationMinutes: 45, basePrice: 59, image: "svc_detailing"),
        .init(id: "moto", name: "Lavage moto", category: .autres,
              summary: "Lavage complet de la moto ou du scooter.",
              includes: ["Carénages", "Jantes", "Chaîne dégraissée"],
              durationMinutes: 40, basePrice: 35, image: "svc_lavage")
    ]

    static func service(_ id: String) -> ServiceItem? { services.first { $0.id == id } }

    private static let products: [String: (String, String)] = [
        "lavage-ext": ("Shampoing sans eau Koch-Chemie", "Lavage sans eau, microfibres neuves à chaque véhicule"),
        "lavage-int": ("Nettoyant multi-surfaces pH neutre", "Aspirateur, pinceaux et vapeur"),
        "lavage-complet": ("Gamme Koch-Chemie", "Sans eau à l'extérieur, vapeur à l'intérieur"),
        "aspiration": ("—", "Aspirateur eau et poussière"),
        "sieges": ("Shampoing textile Meguiar's", "Injection-extraction"),
        "moquettes": ("Shampoing textile Meguiar's", "Injection-extraction"),
        "ozone": ("Générateur d'ozone professionnel", "Traitement 30 min, habitacle fermé"),
        "demoustication": ("Anti-insectes Sonax", "Pulvérisation et microfibre"),
        "decontamination": ("Iron X, barre d'argile", "Décontamination chimique puis mécanique"),
        "polish": ("Pâtes Rupes", "Polisseuse orbitale, 1 ou 2 étapes"),
        "ceramique": ("Gtechniq Crystal Serum Light (5 ans)", "Polish une étape puis 2 couches"),
        "phares": ("Kit polymérisation", "Polymérisation"),
        "cuir": ("Colourlock", "Nettoyage doux et lait nourrissant"),
        "jantes": ("Décontaminant jantes Bilt Hamber", "Pinceaux et brosses dédiées"),
        "antipluie": ("Rain-X Pro", "Application en 2 couches"),
        "moteur": ("Dégraissant moteur Koch-Chemie", "Vapeur basse pression"),
        "moto": ("Shampoing moto Muc-Off", "Lavage doux, chaîne dégraissée")
    ]

    static func offers(_ ids: [String], factor: Double, phares: String = "Polymérisation") -> [ProOffer] {
        ids.compactMap { id in
            guard let s = service(id) else { return nil }
            let p = products[id] ?? ("", "")
            return ProOffer(serviceID: id, price: (s.basePrice * factor).rounded(), durationMinutes: s.durationMinutes,
                            products: p.0, technique: id == "phares" ? phares : p.1)
        }
    }

    static func pros(now: Date) -> [ProProfile] {
        let year: Double = 365 * 86400
        func p(_ id: String, _ name: String, _ manager: String, _ district: String, _ phone: String, _ email: String,
               _ activity: String, _ bio: String, _ mode: InterventionMode, _ lat: Double, _ lon: Double,
               _ rating: Double, _ reviews: Int, google: (Double, Int), _ services: [String], _ factor: Double, _ status: ProStatus,
               _ symbol: String, joinedDaysAgo: Int, sponsored: Bool = false, waterless: Bool = true,
               policy: CancellationPolicy = .moderee, radius: Double = 10, complete: Bool = true) -> ProProfile {
            ProProfile(id: id, name: name, manager: manager, city: "Paris", district: district, phone: phone, email: email,
                       siret: "9\(abs(id.hashValue) % 100_000_000)".padding(toLength: 14, withPad: "0", startingAt: 0),
                       activity: activity, bio: bio, mode: mode, latitude: lat, longitude: lon, rating: rating,
                       reviewCount: reviews, googleRating: google.0, googleReviewCount: google.1,
                       offers: offers(services, factor: factor), status: status, availableNow: true,
                       joinedAt: now.addingTimeInterval(Double(-joinedDaysAgo) * 86400), symbol: symbol,
                       radiusKm: radius, waterless: waterless, policy: policy, sponsored: sponsored,
                       sponsoredSince: sponsored ? now.addingTimeInterval(-20 * 86400) : nil,
                       taxID: complete ? "1 85 07 75 \(100 + joinedDaysAgo) 042 17" : "",
                       birthDate: complete ? now.addingTimeInterval(-Double(28 + joinedDaysAgo % 15) * year) : nil,
                       fiscalAddress: complete ? "Paris \(district)" : "",
                       rcProInsurer: complete ? "Hiscox · RC Pro biens confiés" : "",
                       rcProValidUntil: complete ? now.addingTimeInterval(Double(60 + joinedDaysAgo * 2) * 86400) : nil)
        }
        let all = services.map(\.id)
        return [
            p("p-glosscar", "GlossCar Detailing by DT", "Djibril T.", "15e", "07 59 51 24 12", "contact@glosscardetailing.fr",
              "Lavage à domicile", "Lavage, polissage, lustrage, céramique et nettoyage intérieur, chez vous. Sans eau, matériel professionnel.",
              .domicile, 48.8417, 2.2995, 4.9, 128, google: (4.8, 212), all, 1.0, .active, "sparkles", joinedDaysAgo: 120,
              sponsored: true, radius: 15),
            p("p-valorizcar", "Valorizcar & Co", "Karim B.", "17e", "07 67 51 94 94", "contact@valorizcar-lavageauto.fr",
              "Lavage à domicile", "Lavage vapeur, injection-extraction, polissage et detailing.",
              .domicile, 48.8847, 2.3080, 4.8, 96, google: (4.7, 154),
              ["lavage-ext", "lavage-int", "lavage-complet", "aspiration", "sieges", "moquettes", "ozone", "polish", "cuir"], 1.05, .active, "cloud.fill", joinedDaysAgo: 98),
            p("p-kookii", "Kookii Clean", "Kevin O.", "11e", "06 31 74 04 39", "kookiiclean@gmail.com",
              "Lavage à domicile", "Lavage et detailing à domicile, produits écologiques.",
              .domicile, 48.8590, 2.3790, 4.7, 74, google: (4.9, 61),
              ["lavage-ext", "lavage-int", "lavage-complet", "aspiration", "demoustication", "jantes", "moto"], 0.95, .active, "leaf.fill", joinedDaysAgo: 80,
              policy: .souple),
            p("p-detailingparis", "Detailing Paris", "Mehdi A.", "8e", "06 95 29 52 87", "",
              "Detailing / esthétique", "Céramique, PPF et soin du cuir en atelier climatisé.",
              .atelier, 48.8760, 2.3190, 4.9, 211, google: (4.9, 340),
              ["polish", "ceramique", "phares", "cuir", "jantes", "decontamination", "lavage-complet", "moteur"], 1.2, .active, "diamond.fill", joinedDaysAgo: 150,
              sponsored: true, waterless: false, policy: .stricte),
            p("p-elite", "Elite Detailing", "Julien R.", "16e", "06 51 18 09 81", "",
              "Detailing / esthétique", "Detailing complet et esthétique automobile haut de gamme.",
              .atelier, 48.8640, 2.2770, 4.8, 63, google: (4.6, 98),
              ["polish", "ceramique", "cuir", "sieges", "phares", "antipluie"], 1.15, .active, "crown.fill", joinedDaysAgo: 60,
              waterless: false, policy: .stricte),
            p("p-btj", "BTJ Lavage", "Thomas J.", "12e", "07 53 80 13 20", "contact@btjlavage.fr",
              "Lavage à domicile", "Lavage sans eau à domicile, au bureau ou au parking.",
              .domicile, 48.8400, 2.3950, 4.6, 52, google: (4.5, 77),
              ["lavage-ext", "lavage-int", "lavage-complet", "aspiration", "jantes", "antipluie", "demoustication"], 0.9, .active, "drop.fill", joinedDaysAgo: 45,
              policy: .souple),
            p("p-h2auto", "H2Auto", "Hugo L.", "19e", "07 69 44 86 55", "",
              "Lavage à domicile", "Lavage intérieur et extérieur à domicile.",
              .domicile, 48.8830, 2.3820, 4.7, 41, google: (4.4, 35),
              ["lavage-ext", "lavage-int", "lavage-complet", "sieges", "moquettes", "ozone"], 0.95, .active, "bubbles.and.sparkles.fill", joinedDaysAgo: 38,
              waterless: false),
            p("p-compagnons", "Les Compagnons du Lavage", "Laurent C.", "8e", "01 42 24 42 24", "contact@lescompagnonsdulavage.com",
              "Lavage auto", "Lavage à la main, céramique, detailing et pare-brise.",
              .atelier, 48.8720, 2.3000, 4.8, 187, google: (4.6, 420),
              ["lavage-ext", "lavage-complet", "ceramique", "polish", "jantes", "moteur", "moto"], 1.1, .active, "hands.sparkles.fill", joinedDaysAgo: 140,
              waterless: false),
            p("p-status", "Status Car Detailing", "Samir K.", "13e", "07 68 30 71 18", "",
              "Detailing / esthétique", "Esthétique automobile, du lundi au samedi de 9 h à 19 h.",
              .both, 48.8300, 2.3560, 4.9, 88, google: (5.0, 64),
              ["polish", "ceramique", "phares", "cuir", "lavage-int", "decontamination"], 1.25, .active, "star.fill", joinedDaysAgo: 70),
            p("p-autocleans", "AutoCleans", "Nadia F.", "3e", "06 62 33 87 82", "",
              "Lavage auto", "Lavage sans eau, intérieur, extérieur et premium.",
              .both, 48.8630, 2.3600, 4.6, 39, google: (4.3, 52),
              ["lavage-ext", "lavage-int", "lavage-complet", "aspiration", "jantes", "demoustication", "moto"], 1.0, .active, "car.side.fill", joinedDaysAgo: 30),
            p("p-radicale", "Radicale Detailing", "Yanis M.", "18e", "07 53 53 88 98", "",
              "Detailing / esthétique", "Detailing complet et esthétique.",
              .atelier, 48.8920, 2.3440, 0, 0, google: (4.8, 23), ["polish", "ceramique", "phares"], 1.1, .pending, "bolt.fill", joinedDaysAgo: 2,
              waterless: false),
            p("p-superlavage", "Super Lavage Auto à Sec", "Olivier P.", "14e", "01 88 24 83 57", "",
              "Lavage à domicile", "Lavage intérieur et extérieur à domicile, sans eau.",
              .domicile, 48.8330, 2.3260, 0, 0, google: (4.2, 18), ["lavage-ext", "lavage-int", "lavage-complet"], 0.95, .pending, "wind", joinedDaysAgo: 1),
            p("p-westwash", "Westwash Detailing", "Ryan W.", "20e", "", "",
              "Detailing / esthétique", "Detailing complet, lavage extérieur et nettoyage.",
              .both, 48.8650, 2.3980, 0, 0, google: (0, 0), ["lavage-ext", "polish", "jantes"], 1.0, .pending, "flame.fill", joinedDaysAgo: 0,
              complete: false)
        ]
    }

    static func clients(now: Date) -> [ClientProfile] {
        let data: [(String, String, String, String, String, VehicleSize)] = [
            ("Sofia Martin", "Paris 1er", "12 rue de Rivoli, 75001 Paris", "Peugeot 3008 noire", "GH-482-KT", .suv),
            ("Lucas Bernard", "Paris 15e", "48 rue du Commerce, 75015 Paris", "Tesla Model 3 blanche", "FX-219-LM", .berline),
            ("Inès Dubois", "Paris 11e", "5 avenue Parmentier, 75011 Paris", "Renault Clio grise", "EV-731-QA", .citadine),
            ("Hugo Lefèvre", "Boulogne", "22 rue de Silly, 92100 Boulogne", "BMW Série 1 bleue", "GA-104-RS", .compacte),
            ("Camille Moreau", "Paris 17e", "9 rue Legendre, 75017 Paris", "Audi A3 noire", "FK-655-PZ", .compacte),
            ("Yanis Haddad", "Paris 19e", "31 rue de Crimée, 75019 Paris", "Toyota C-HR blanc", "GD-389-HB", .suv),
            ("Léa Fontaine", "Neuilly", "4 rue de Chézy, 92200 Neuilly", "Mini Cooper rouge", "EZ-902-WC", .citadine),
            ("Mathis Girard", "Paris 12e", "70 avenue Daumesnil, 75012 Paris", "Volkswagen Golf grise", "FN-247-JD", .compacte),
            ("Chloé Roux", "Paris 9e", "18 rue des Martyrs, 75009 Paris", "Fiat 500 blanche", "GB-516-TF", .citadine),
            ("Adam Benali", "Saint-Denis", "3 rue de la République, 93200 Saint-Denis", "Mercedes Classe E", "GJ-774-VX", .berline),
            ("Manon Petit", "Paris 16e", "40 rue de Passy, 75016 Paris", "Range Rover Evoque", "FW-130-NB", .suv),
            ("Nathan Laurent", "Paris 5e", "11 rue Mouffetard, 75005 Paris", "Citroën C3 bleue", "EP-845-GK", .citadine),
            ("Emma Garnier", "Vincennes", "8 rue de Fontenay, 94300 Vincennes", "Peugeot 208 jaune", "GC-063-YL", .citadine),
            ("Rayan Cherif", "Paris 18e", "27 rue Ordener, 75018 Paris", "Toyota Prius", "FT-598-MD", .berline),
            ("Jade Mercier", "Paris 7e", "2 rue Cler, 75007 Paris", "Porsche Macan grise", "GE-321-PP", .suv),
            ("Louis Perrin", "Levallois", "15 rue Voltaire, 92300 Levallois", "Skoda Octavia noire", "FR-776-SL", .berline)
        ]
        return data.enumerated().map { i, d in
            let first = d.0.split(separator: " ").first.map(String.init)?.uppercased().folding(options: .diacriticInsensitive, locale: nil) ?? "CLIENT"
            var c = ClientProfile(id: i == 0 ? demoClientID : "c-\(i)", name: d.0, email: "\(first.lowercased())@exemple.fr",
                                  phone: String(format: "06 %02d %02d %02d %02d", 10 + i, 20 + i * 3 % 70, 30 + i, 40 + i * 2),
                                  city: d.1, address: d.2, vehicles: [Vehicle(name: d.3, plate: d.4, size: d.5)],
                                  joinedAt: now.addingTimeInterval(Double(-(90 - i * 5)) * 86400),
                                  referralCode: "GLOZZ-\(first)")
            if i == 0 {
                c.credit = 5
                c.glowPoints = 680
                c.badges = ["first", "sponsor"]
                c.defaultParking = .parking
                c.vehicles[0].glowScore = 88
                c.vehicles[0].glowUpdatedAt = now.addingTimeInterval(-12 * 86400)
                c.vehicles.append(Vehicle(name: "Fiat 500 blanche", plate: "EM-208-CF", size: .citadine,
                                          glowScore: 64, glowUpdatedAt: now.addingTimeInterval(-9 * 86400)))
            }
            if i == 9 {
                c.isBusiness = true
                c.companyName = "AB Prestige VTC"
                c.siren = "912 384 556"
                c.vehicles.append(Vehicle(name: "Mercedes Classe V", plate: "GK-410-AB", size: .utilitaire))
                c.vehicles.append(Vehicle(name: "Toyota Camry", plate: "GH-902-AB", size: .berline))
            }
            if i == 6 { c.sanctionLevel = 1 }
            if i == 2 || i == 4 { c.broughtByProID = demoProID }
            return c
        }
    }

    static func bookings(now: Date, pros: [ProProfile], clients: [ClientProfile]) -> [Booking] {
        var rng = SeededGenerator(seed: 42)
        let active = pros.filter { $0.status == .active }
        let cal = Calendar.current
        var out: [Booking] = []
        func make(_ id: String, client: ClientProfile, pro: ProProfile, services ids: [String], date: Date, status: BookingStatus,
                  location: LocationChoice = .domicile) -> Booking {
            let v = client.vehicles.first
            let size = v?.size ?? .compacte
            let items = ids.compactMap { sid -> BookingItem? in
                guard let s = service(sid), let price = pro.price(for: sid, size: size) else { return nil }
                return BookingItem(serviceID: sid, name: s.name, price: price)
            }
            let dur = Double(pro.duration(for: ids)) * 60
            var b = Booking(id: id, clientID: client.id, proID: pro.id, serviceID: ids.first ?? "", items: items, date: date,
                            location: pro.mode == .atelier ? .atelier : location, address: client.address,
                            vehicle: client.vehicle, vehicleSize: size, price: items.reduce(0) { $0 + $1.price },
                            status: status, createdAt: date.addingTimeInterval(-86400 * 2))
            b.executionConsent = true
            b.isBusiness = client.isBusiness
            if status.started {
                b.startedAt = date
                b.finishedAt = date.addingTimeInterval(dur)
            }
            if status == .done {
                b.validatedAt = b.finishedAt?.addingTimeInterval(3600 * 3)
                b.invoiceNumber = "GLZ-2026-\(String(format: "%05d", 100 + out.count))"
            }
            return b
        }
        // ~5 weeks of history with growth
        for dayOffset in stride(from: 34, through: 1, by: -1) {
            let perDay = 1 + Int(rng.next() % UInt64(2 + (34 - dayOffset) / 8))
            for _ in 0..<perDay {
                let pro = active[Int(rng.next() % UInt64(active.count))]
                let client = clients[1 + Int(rng.next() % UInt64(clients.count - 1))]
                let sid = pro.serviceIDs[Int(rng.next() % UInt64(pro.serviceIDs.count))]
                let hour = [9, 10, 11, 14, 15, 16, 17][Int(rng.next() % 7)]
                let day = cal.date(byAdding: .day, value: -dayOffset, to: now) ?? now
                let date = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
                let cancelled = rng.next() % 12 == 0
                var b = make("b-h\(out.count)", client: client, pro: pro, services: [sid], date: date, status: cancelled ? .cancelled : .done)
                if !cancelled {
                    b.rating = rng.next() % 4 == 0 ? 4 : 5
                    b.tip = rng.next() % 3 == 0 ? 5 : 0
                    if rng.next() % 3 == 0 { b.beforePhotos = ["demo-before"]; b.afterPhotos = ["demo-after"] }
                } else {
                    b.cancelledBy = .client
                }
                out.append(b)
            }
        }
        func at(_ days: Int, _ hour: Int) -> Date {
            let d = cal.date(byAdding: .day, value: days, to: now) ?? now
            return cal.date(bySettingHour: hour, minute: 0, second: 0, of: d) ?? d
        }
        let sofia = clients[0]
        let gloss = pros.first { $0.id == demoProID }!
        let detailing = pros.first { $0.id == "p-detailingparis" }!

        // Sofia: a past done booking (claim window still open), one awaiting her validation, one upcoming
        var past = make("b-sofia-1", client: sofia, pro: detailing, services: ["polish", "phares"], date: at(-12, 10), status: .done, location: .atelier)
        past.rating = 5
        past.review = "Résultat bluffant, la voiture brille comme neuve."
        past.tip = 10
        out.append(past)

        var toValidate = make("b-sofia-3", client: sofia, pro: gloss, services: ["lavage-int", "ozone"], date: now.addingTimeInterval(-5 * 3600), status: .awaitingValidation)
        toValidate.finishedAt = now.addingTimeInterval(-3 * 3600)
        toValidate.beforePhotos = ["demo-before"]
        toValidate.afterPhotos = ["demo-after"]
        toValidate.supplements = [Supplement(level: 1, note: "Poils d'animaux sur la banquette arrière", price: 15, photo: "demo-before",
                                             status: .accepted, date: now.addingTimeInterval(-5 * 3600))]
        out.append(toValidate)

        var upcoming = make("b-sofia-2", client: sofia, pro: gloss, services: ["lavage-complet"], date: at(2, 14), status: .accepted)
        upcoming.createdAt = at(-1, 18)
        upcoming.recurrence = .monthly
        upcoming.parking = .parking
        out.append(upcoming)

        // Incoming requests for the demo pro
        var r1 = make("b-req-1", client: clients[2], pro: gloss, services: ["lavage-int", "sieges"], date: at(1, 11), status: .pending)
        r1.createdAt = now.addingTimeInterval(-3600)
        r1.condition = .sale
        r1.clientPhotos = ["demo-before"]
        out.append(r1)
        var r2 = make("b-req-2", client: clients[9], pro: gloss, services: ["lavage-complet"], date: at(3, 9), status: .pending)
        r2.createdAt = now.addingTimeInterval(-7200)
        out.append(r2)
        var today = make("b-today", client: clients[4], pro: gloss, services: ["ceramique"], date: at(0, 16), status: .accepted)
        today.createdAt = at(-3, 12)
        out.append(today)
        return out
    }

    static func threads(now: Date) -> [ChatThread] {
        [
            ChatThread(bookingID: "b-sofia-2", messages: [
                .init(sender: .system, text: "Réservation confirmée par GlossCar Detailing by DT.", date: now.addingTimeInterval(-80000)),
                .init(sender: .pro, text: "Bonjour Sofia ! Je serai là à 14 h. Où sera garée la voiture ?", date: now.addingTimeInterval(-79000)),
                .init(sender: .client, text: "Bonjour, sur le parking au sous-sol, place 42.", date: now.addingTimeInterval(-60000)),
                .init(sender: .pro, text: "Parfait, merci. À bientôt !", date: now.addingTimeInterval(-59000))
            ]),
            ChatThread(bookingID: "b-sofia-3", messages: [
                .init(sender: .system, text: "Supplément niveau 1 accepté : +15 €.", date: now.addingTimeInterval(-5 * 3600)),
                .init(sender: .system, text: "Prestation terminée. Validez-la ou signalez un problème sous 48 h.", date: now.addingTimeInterval(-3 * 3600))
            ]),
            ChatThread(bookingID: "b-today", messages: [
                .init(sender: .system, text: "Réservation confirmée.", date: now.addingTimeInterval(-200000)),
                .init(sender: .client, text: "Est-ce que la céramique couvre aussi les jantes ?", date: now.addingTimeInterval(-90000)),
                .init(sender: .pro, text: "Oui, jantes et vitres sont incluses.", date: now.addingTimeInterval(-88000))
            ])
        ]
    }

    static func growth(now: Date) -> GrowthState {
        var g = GrowthState()
        g.posts = [
            ShowroomPost(proID: demoProID, bookingID: "seed-post-1", before: "demo-before", after: "demo-after",
                         caption: "Intérieur de SUV après une semaine de plage. Sable et poils : partis.", status: .approved,
                         date: now.addingTimeInterval(-3 * 86400)),
            ShowroomPost(proID: demoProID, bookingID: "seed-post-2", before: "demo-before", after: "demo-after",
                         caption: "Lavage sans eau dans la rue, 15e. Zéro goutte au sol.", status: .approved,
                         date: now.addingTimeInterval(-8 * 86400)),
            ShowroomPost(proID: "p-detailingparis", bookingID: "b-sofia-1", before: "demo-before", after: "demo-after",
                         caption: "Polish + phares : la 3008 retrouve son noir profond.", status: .approved,
                         date: now.addingTimeInterval(-11 * 86400)),
            ShowroomPost(proID: "p-kookii", bookingID: "seed-post-4", before: "demo-before", after: "demo-after",
                         caption: "Avant / après d'une Clio : sièges extraits, odeurs supprimées.", status: .pending,
                         date: now.addingTimeInterval(-5 * 3600))
        ]
        g.announcements = [
            Announcement(title: "Nouveau : le Scan IA", body: "Photographiez votre voiture, l'IA estime son Glow Score et vous propose la bonne prestation.",
                         audience: .clients, date: now.addingTimeInterval(-2 * 86400)),
            Announcement(title: "Radar de la demande", body: "Voyez où la demande monte ce soir et positionnez-vous en un geste.",
                         audience: .pros, date: now.addingTimeInterval(-86400))
        ]
        g.audit = [
            AuditEntry(actor: "Rayan", action: "Kookii Clean : statut → Actif", date: now.addingTimeInterval(-4 * 86400)),
            AuditEntry(actor: "Rayan", action: "Annonce publiée : Radar de la demande (Pros)", date: now.addingTimeInterval(-86400)),
            AuditEntry(actor: "Admin", action: "Léa Fontaine : sanction → Avertissement", date: now.addingTimeInterval(-6 * 86400))
        ]
        g.zoneSponsors = [
            ZoneSponsor(proID: "p-elite", zone: "p16", level: .elite, since: now.addingTimeInterval(-20 * 86400)),
            ZoneSponsor(proID: demoProID, zone: "p15", level: .boost, since: now.addingTimeInterval(-10 * 86400))
        ]
        return g
    }

    static func reports(now: Date) -> [ClientReport] {
        [ClientReport(clientID: "c-6", proID: "p-btj", bookingID: "b-h3",
                      reason: "Voiture déclarée « normale », intérieur plein de sable et de poils.", date: now.addingTimeInterval(-6 * 86400))]
    }
}

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

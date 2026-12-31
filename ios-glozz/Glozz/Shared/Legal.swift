import SwiftUI

// MARK: - Transparency (ranking, fees, mediator)

struct TransparencyView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section {
                Text("Glozz est une plateforme de mise en relation. Les professionnels sont des indépendants : ils fixent leurs prix, choisissent leurs créneaux et peuvent refuser une mission sans pénalité.")
                    .font(.body(15)).foregroundStyle(Color.ink)
            }
            Section("Classement des professionnels") {
                bullet("1", "Pros « Sponsorisés » d'abord, toujours signalés par la mention Sponsorisé. Ils paient un abonnement de \(store.sponsorshipPrice.euros) par mois.")
                bullet("2", "Puis selon la pertinence : prestations demandées, lieu, zone d'intervention et disponibilité au créneau.")
                bullet("3", "Puis selon la note Glozz (avis vérifiés après prestation) et la distance. La note Google est affichée à part, à titre indicatif.")
                bullet("4", "Refuser une mission ne fait jamais baisser un pro dans le classement.")
            }
            Section("Ce que vous payez") {
                LabeledContent("Prix de la prestation", value: "fixé par le pro")
                LabeledContent("Commission Glozz", value: "\(Int(store.commissionRate * 100)) % (payée par le pro)")
                LabeledContent("Paiement", value: "retenu jusqu'à validation")
                LabeledContent("Versement aux pros", value: "chaque semaine")
            }
            Section("Avis") {
                Text("Seuls les clients ayant terminé une prestation peuvent noter le pro. Les avis ne sont ni achetés ni filtrés ; un avis peut être retiré s'il est injurieux ou sans rapport avec la prestation.")
            }
            Section("Suspension d'un professionnel") {
                Text("Aucune suspension n'est automatique : elle est décidée par un membre de l'équipe, avec un motif écrit. Le pro peut la contester depuis son espace ; la contestation est examinée par une autre personne.")
            }
            Section("Médiation de la consommation") {
                Text("En cas de litige non résolu avec notre service client, vous pouvez saisir gratuitement le médiateur de la consommation :")
                LabeledContent("Médiateur", value: "CM2C")
                Link("cm2c.net", destination: URL(string: "https://www.cm2c.net")!)
                Link("Plateforme européenne de règlement des litiges", destination: URL(string: "https://ec.europa.eu/consumers/odr")!)
            }
            Section("Obligations fiscales") {
                Text("Conformément à la directive DAC7, Glozz transmet chaque année à l'administration fiscale les revenus perçus par les professionnels via l'application, et leur en adresse une copie avant le 31 janvier.")
            }
        }
        .font(.body(15))
        .listRowBackground(Color.card)
        .glozzScreen()
        .navigationTitle("Transparence")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bullet(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(n).font(.display(20)).foregroundStyle(Color.neonCyan).frame(width: 18)
            Text(text).font(.body(15)).foregroundStyle(Color.ink)
        }
    }
}

// MARK: - Terms & cancellation

struct TermsView: View {
    var body: some View {
        List {
            Section("Annulation") {
                Text("Annulation gratuite pendant \(Int(AppStore.freeCancelMinutes)) minutes après la réservation, puis selon la politique choisie par le pro :")
                ForEach(CancellationPolicy.allCases) { p in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.label).font(.body(15, weight: .bold)).foregroundStyle(Color.neonCyan)
                        Text(p.summary).font(.body(14)).foregroundStyle(Color.inkMuted)
                    }
                }
            }
            Section("Droit de rétractation (14 jours)") {
                Text("Les particuliers disposent de 14 jours pour renoncer au contrat, avec remboursement intégral, depuis le bouton « Renoncer au contrat » de la réservation.")
                Text("Si vous demandez que la prestation ait lieu avant la fin de ce délai, vous cochez une case lors du paiement. Une fois la prestation entièrement réalisée, le droit de rétractation ne s'applique plus.")
            }
            Section("Paiement") {
                Text("Le paiement est retenu à la réservation et n'est versé au pro qu'une fois la prestation validée par vous, ou automatiquement 48 h après la fin si vous ne signalez rien.")
            }
            Section("Suppléments") {
                Text("Si l'état du véhicule le justifie, le pro peut proposer un supplément (niveau 1, 2 ou 3) avec photo. Rien n'est facturé sans votre accord, donné avant le début de la prestation.")
            }
            Section("Réclamations et dommages") {
                Text("Vous avez 48 h après la prestation pour signaler un problème. Qualité : retouche d'abord, puis remboursement limité au prix de la prestation. Dommage : pris en charge par l'assurance RC Pro « biens confiés » du pro, vérifiée chaque année par Glozz.")
            }
            Section("Lavage dans la rue") {
                Text("Laver un véhicule à grande eau sur la voie publique est interdit. Si votre voiture est garée dans la rue, seuls les pros qui lavent sans eau vous sont proposés.")
            }
            Section("Coordonnées") {
                Text("Pour votre sécurité, les échanges restent dans la messagerie Glozz : numéros de téléphone et e-mails sont masqués.")
            }
        }
        .font(.body(15))
        .listRowBackground(Color.card)
        .glozzScreen()
        .navigationTitle("CGU et annulation")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Invoices

/// Paper-style invoice issued in the pro's name by Glozz (billing mandate).
struct InvoiceDocument: View {
    let booking: Booking
    let pro: ProProfile?
    let client: ClientProfile?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("GLOZZ").font(.system(size: 26, weight: .black)).italic()
                    Text("Facture émise par Glozz au nom et pour le compte du prestataire").font(.system(size: 8))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("FACTURE").font(.system(size: 18, weight: .heavy))
                    Text("N° \(booking.invoiceNumber ?? "—")").font(.system(size: 10, weight: .semibold))
                    Text("Date : \((booking.validatedAt ?? booking.date).formatted(date: .numeric, time: .omitted))").font(.system(size: 10))
                }
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prestataire").font(.system(size: 9, weight: .bold)).foregroundStyle(.gray)
                    Text(pro?.name ?? "").font(.system(size: 11, weight: .semibold))
                    Text("SIRET \(pro?.siret ?? "")").font(.system(size: 10))
                    Text("Paris \(pro?.district ?? "")").font(.system(size: 10))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Client").font(.system(size: 9, weight: .bold)).foregroundStyle(.gray)
                    if let c = client, c.isBusiness {
                        Text(c.companyName).font(.system(size: 11, weight: .semibold))
                        Text("SIREN \(c.siren)").font(.system(size: 10))
                    } else {
                        Text(client?.name ?? "").font(.system(size: 11, weight: .semibold))
                    }
                    Text(booking.address).font(.system(size: 10)).multilineTextAlignment(.trailing)
                }
            }
            Text("Prestation du \(booking.date.formatted(date: .long, time: .shortened)) · \(booking.vehicle)")
                .font(.system(size: 10))
            VStack(spacing: 0) {
                row("Désignation", "Montant", bold: true)
                ForEach(booking.items) { row($0.name + " (\(booking.vehicleSize.label))", $0.price.euros) }
                ForEach(booking.supplements.filter { $0.status == .accepted }) { row("Supplément niveau \($0.level)", $0.price.euros) }
                if booking.discount > 0 { row("Crédit Glozz / parrainage", "−" + booking.discount.euros) }
                row("TOTAL", booking.total.euros, bold: true)
                if booking.tip > 0 { row("Pourboire (hors facture)", booking.tip.euros) }
            }
            .overlay(Rectangle().stroke(Color.black.opacity(0.2), lineWidth: 0.5))
            Text("TVA non applicable, art. 293 B du CGI.").font(.system(size: 9))
            if booking.isBusiness {
                Text("Facture entre professionnels transmise au format électronique (Factur-X).").font(.system(size: 9))
            }
            Text("Payé par carte via Glozz. Médiateur de la consommation : CM2C, cm2c.net.").font(.system(size: 9)).foregroundStyle(.gray)
        }
        .padding(28)
        .frame(width: 595)
        .foregroundStyle(.black)
        .background(Color.white)
    }

    private func row(_ l: String, _ r: String, bold: Bool = false) -> some View {
        HStack {
            Text(l)
            Spacer()
            Text(r)
        }
        .font(.system(size: 11, weight: bold ? .bold : .regular))
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(bold ? Color.black.opacity(0.05) : .clear)
    }
}

enum PDFExport {
    @MainActor
    static func render<V: View>(_ view: V, name: String) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "\(name).pdf")
        let renderer = ImageRenderer(content: view)
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: CGSize(width: max(size.width, 595), height: max(size.height, 200)))
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            ctx.beginPDFPage(nil)
            draw(ctx)
            ctx.endPDFPage()
            ctx.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}

struct InvoiceView: View {
    @Environment(AppStore.self) private var store
    let bookingID: String
    @State private var pdf: URL?

    var body: some View {
        ScrollView {
            if let b = store.booking(bookingID) {
                let doc = InvoiceDocument(booking: b, pro: store.pro(b.proID), client: store.client(b.clientID))
                VStack(spacing: 16) {
                    doc
                        .scaleEffect(0.6, anchor: .top)
                        .frame(height: 380, alignment: .top)
                        .clipShape(.rect(cornerRadius: 8))
                    if let pdf {
                        ShareLink(item: pdf) {
                            Label("Télécharger la facture (PDF)", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(GradientButtonStyle())
                    }
                }
                .padding(16)
                .task { pdf = PDFExport.render(doc, name: b.invoiceNumber ?? "facture") }
            }
        }
        .glozzScreen()
        .navigationTitle("Facture")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Business accounts: one invoice per month grouping all validated services.
struct MonthlyInvoiceDocument: View {
    let client: ClientProfile
    let bookings: [Booking]
    let month: Date
    let pros: [ProProfile]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("GLOZZ").font(.system(size: 26, weight: .black)).italic()
                Spacer()
                VStack(alignment: .trailing) {
                    Text("RELEVÉ MENSUEL").font(.system(size: 16, weight: .heavy))
                    Text(month.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "fr_FR"))).capitalized)
                        .font(.system(size: 11))
                }
            }
            Text("\(client.companyName) · SIREN \(client.siren)").font(.system(size: 11, weight: .semibold))
            VStack(spacing: 0) {
                ForEach(bookings) { b in
                    HStack {
                        Text(b.date.formatted(date: .numeric, time: .omitted)).frame(width: 70, alignment: .leading)
                        Text("\(b.serviceNames) · \(b.vehicle)").lineLimit(1)
                        Spacer()
                        Text(b.total.euros)
                    }
                    .font(.system(size: 10))
                    .padding(.vertical, 5).padding(.horizontal, 8)
                }
                HStack {
                    Text("TOTAL (\(bookings.count) prestations)").bold()
                    Spacer()
                    Text(bookings.reduce(0) { $0 + $1.total }.euros).bold()
                }
                .font(.system(size: 11))
                .padding(8)
                .background(Color.black.opacity(0.05))
            }
            .overlay(Rectangle().stroke(Color.black.opacity(0.2), lineWidth: 0.5))
            Text("Chaque prestation fait l'objet d'une facture électronique du prestataire (Factur-X), jointe à ce relevé. TVA non applicable, art. 293 B du CGI.")
                .font(.system(size: 9))
        }
        .padding(28)
        .frame(width: 595)
        .foregroundStyle(.black)
        .background(Color.white)
    }
}

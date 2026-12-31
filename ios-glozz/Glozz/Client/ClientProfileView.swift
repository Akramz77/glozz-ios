import SwiftUI

struct ClientProfileView: View {
    @Environment(AppStore.self) private var store
    @State private var showBecomePro = false
    @State private var showAddVehicle = false
    @State private var referralInput = ""
    @State private var referralMessage: String?
    @State private var referralOK = false
    @State private var monthlyPDF: URL?

    var body: some View {
        NavigationStack {
            List {
                if let c = store.currentClient {
                    header(c)
                    if c.sanctionLevel > 0 { sanction(c) }
                    garage(c)
                    Section {
                        NavigationLink { LoyaltyView() } label: {
                            row("sparkles", "Fidélité", "\(store.points(c)) pts")
                        }
                        NavigationLink { PassView() } label: {
                            row("ticket.fill", "Glozz Pass", c.hasPass == true ? "Actif" : "")
                        }
                        NavigationLink { subpage("Parrainage") { referral(c) } } label: {
                            row("gift.fill", "Parrainage", "\(store.referralAmount.euros) offerts")
                        }
                        NavigationLink { subpage("Factures") { invoices(c) } } label: {
                            row("doc.text.fill", "Factures", "")
                        }
                    }
                    .listRowBackground(Color.card)

                    Section {
                        NavigationLink { subpage("Mes informations") { infos(c) } } label: {
                            row("person.fill", "Mes informations", "")
                        }
                        NavigationLink { subpage("Entreprise") { business(c) } } label: {
                            row("building.2.fill", "Compte entreprise", c.isBusiness ? "Actif" : "")
                        }
                        NavigationLink { subpage("Confidentialité") { privacy } } label: {
                            row("lock.fill", "Confidentialité", "")
                        }
                        NavigationLink { subpage("Aide") { help } } label: {
                            row("questionmark.circle.fill", "Aide et conditions", "")
                        }
                    }
                    .listRowBackground(Color.card)
                }

                Section {
                    Button { showBecomePro = true } label: {
                        row("briefcase.fill", "Devenir pro Glozz", "")
                    }
                }
                .listRowBackground(Color.card)

                RoleSwitcherSection()
            }
            .font(.body(15))
            .glozzScreen()
            .navigationTitle("PROFIL")
            .navigationDestination(for: String.self) { InvoiceView(bookingID: $0) }
            .sheet(isPresented: $showBecomePro) { BecomeProView() }
            .sheet(isPresented: $showAddVehicle) { AddVehicleSheet() }
        }
    }

    private func row(_ icon: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.neonCyan)
                .frame(width: 30, height: 30).background(Color.neonCyan.opacity(0.12), in: .rect(cornerRadius: 8))
            Text(title).font(.body(16, weight: .semibold)).foregroundStyle(Color.ink)
            Spacer()
            if !value.isEmpty { Text(value).font(.body(14)).foregroundStyle(Color.inkMuted) }
        }
    }

    private func subpage<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        List { content() }
            .font(.body(15))
            .glozzScreen()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }

    private func infos(_ c: ClientProfile) -> some View {
        Section {
            LabeledContent("Téléphone", value: c.phone)
            LabeledContent("E-mail", value: c.email)
            LabeledContent("Adresse", value: c.address)
            Picker("Stationnement habituel", selection: Binding(
                get: { c.defaultParking ?? .parking },
                set: { v in store.updateCurrentClient { $0.defaultParking = v } })) {
                ForEach(ParkingSpot.allCases) { Text($0.label).tag($0) }
            }
        }
        .listRowBackground(Color.card)
    }

    private var privacy: some View {
        Section {
            Toggle("Analyse IA de mes photos", isOn: Binding(
                get: { store.growth.aiConsent },
                set: { store.growth.aiConsent = $0 }))
                .tint(Color.neonCyan)
        } footer: {
            Text("Sans accord, le scan IA est désactivé. Les photos ne servent qu'au diagnostic.")
        }
        .listRowBackground(Color.card)
    }

    private var help: some View {
        Section {
            NavigationLink("Transparence et classement") { TransparencyView() }
            NavigationLink("CGU, annulation et rétractation") { TermsView() }
        }
        .listRowBackground(Color.card)
    }

    private func sectionHeader(_ t: String) -> some View {
        Text(t.uppercased()).font(.display(20)).foregroundStyle(Color.ink).textCase(nil)
    }

    private func header(_ c: ClientProfile) -> some View {
        Section {
            HStack(spacing: 16) {
                Circle().fill(LinearGradient.signatureDiagonal).frame(width: 64, height: 64)
                    .overlay(Text(String(c.name.prefix(1))).font(.display(32)).foregroundStyle(Color.night))
                    .shadow(color: .neonPink.opacity(0.5), radius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.name).font(.body(20, weight: .bold)).foregroundStyle(Color.ink)
                    Text(c.email).font(.body(14)).foregroundStyle(Color.inkMuted)
                    if c.credit > 0 {
                        Text("\(c.credit.euros) de crédit Glozz").font(.body(13, weight: .bold)).foregroundStyle(Color.neonCyan)
                    }
                }
            }
            .padding(.vertical, 6)
        }
        .listRowBackground(Color.card)
    }

    private func sanction(_ c: ClientProfile) -> some View {
        Section {
            Label(c.sanctionLabel, systemImage: "exclamationmark.triangle.fill")
                .font(.body(15, weight: .bold)).foregroundStyle(c.sanctionLevel >= 3 ? Color.danger : Color.warning)
            Text(c.sanctionLevel >= 3
                 ? "Votre compte est suspendu suite à des signalements répétés. Contactez le support pour contester."
                 : c.sanctionLevel == 2 ? "Des photos de votre véhicule sont demandées à chaque réservation." : "Un pro a signalé un problème lors d'une prestation.")
                .font(.body(13)).foregroundStyle(Color.inkMuted)
        }
        .listRowBackground(Color.card)
    }

    private func garage(_ c: ClientProfile) -> some View {
        Section {
            ForEach(c.vehicles) { v in
                HStack(spacing: 12) {
                    Image(systemName: v.size.icon).font(.system(size: 20)).foregroundStyle(Color.neonCyan).frame(width: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(v.name).font(.body(16, weight: .bold)).foregroundStyle(Color.ink)
                        Text("\(v.plate) · \(v.size.label)").font(.body(13)).foregroundStyle(Color.inkMuted)
                    }
                    Spacer()
                    GlowRing(score: store.glowScore(v), size: 40)
                }
            }
            .onDelete { idx in store.updateCurrentClient { $0.vehicles.remove(atOffsets: idx) } }
            Button { showAddVehicle = true } label: {
                Label("Ajouter un véhicule", systemImage: "plus.circle.fill").foregroundStyle(Color.neonPink)
            }
        } header: { sectionHeader("Mon garage") } footer: {
            Text("La taille du véhicule ajuste le prix affiché par chaque pro.")
        }
        .listRowBackground(Color.card)
    }

    private func referral(_ c: ClientProfile) -> some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Votre code").font(.body(13)).foregroundStyle(Color.inkMuted)
                    Text(c.referralCode).font(.display(28)).foregroundStyle(LinearGradient.signature).neonGlow()
                }
                Spacer()
                ShareLink(item: "Réserve ton lavage auto sur Glozz avec mon code \(c.referralCode) : \(store.referralAmount.euros) offerts sur ta première prestation.") {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.night).frame(width: 42, height: 42)
                        .background(LinearGradient.signatureDiagonal, in: .circle)
                }
                .buttonStyle(.plain)
            }
            LabeledContent("Amis parrainés", value: "\(store.referralCount(for: c))")
            if c.referredBy == nil {
                HStack {
                    TextField("Code d'un ami", text: $referralInput)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    Button("Valider") {
                        let err = store.redeemReferral(referralInput)
                        referralOK = err == nil
                        referralMessage = err ?? "\(store.referralAmount.euros) ajoutés à votre crédit."
                        if err == nil { referralInput = "" }
                    }
                    .disabled(referralInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else {
                LabeledContent("Parrainé avec", value: c.referredBy ?? "")
            }
            if let referralMessage {
                Text(referralMessage).font(.body(13, weight: .semibold)).foregroundStyle(referralOK ? Color.success : Color.danger)
            }
        } header: { sectionHeader("Parrainage") } footer: {
            Text("\(store.referralAmount.euros) pour vous et \(store.referralAmount.euros) pour votre ami, crédités après sa première prestation validée.")
        }
        .listRowBackground(Color.card)
    }

    private func business(_ c: ClientProfile) -> some View {
        Section {
            Toggle("Compte entreprise (flotte)", isOn: Binding(get: { c.isBusiness }, set: { v in store.updateCurrentClient { $0.isBusiness = v } }))
                .tint(.neonPink)
            if c.isBusiness {
                TextField("Raison sociale", text: Binding(get: { c.companyName }, set: { v in store.updateCurrentClient { $0.companyName = v } }))
                TextField("SIREN (9 chiffres)", text: Binding(get: { c.siren }, set: { v in store.updateCurrentClient { $0.siren = String(v.filter(\.isNumber).prefix(9)) } }))
                    .keyboardType(.numberPad)
                let month = store.monthlyBookings(for: c.id)
                LabeledContent("Prestations ce mois", value: "\(month.count) · \(month.reduce(0) { $0 + $1.total }.euros)")
                if let monthlyPDF {
                    ShareLink(item: monthlyPDF) {
                        Label("Relevé mensuel (PDF)", systemImage: "doc.text.fill").foregroundStyle(Color.neonCyan)
                    }
                } else {
                    Button {
                        let doc = MonthlyInvoiceDocument(client: c, bookings: month, month: Date(), pros: store.pros)
                        monthlyPDF = PDFExport.render(doc, name: "glozz-releve-\(Date().formatted(.dateTime.year().month(.twoDigits)))")
                    } label: {
                        Label("Générer le relevé du mois", systemImage: "doc.badge.plus").foregroundStyle(Color.neonCyan)
                    }
                }
            }
        } header: { sectionHeader("Entreprise") } footer: {
            Text("Un seul relevé par mois pour toute la flotte. Les factures entre professionnels sont transmises au format électronique (Factur-X).")
        }
        .listRowBackground(Color.card)
    }

    @ViewBuilder private func invoices(_ c: ClientProfile) -> some View {
        let list = store.bookings(forClient: c.id).filter { $0.invoiceNumber != nil }.sorted { $0.date > $1.date }
        Section {
            if list.isEmpty {
                Text("Vos factures apparaîtront après validation d'une prestation.").foregroundStyle(Color.inkMuted)
            }
            ForEach(list.prefix(12)) { b in
                NavigationLink(value: b.id) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.serviceNames).font(.body(15, weight: .semibold)).lineLimit(1)
                            Text("\(b.invoiceNumber ?? "") · \(b.date.frShort)").font(.body(12)).foregroundStyle(Color.inkMuted)
                        }
                        Spacer()
                        Text(b.total.euros).font(.body(15, weight: .bold))
                    }
                }
            }
        } header: { sectionHeader("Mes factures") }
        .listRowBackground(Color.card)
    }
}

struct AddVehicleSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var plate = ""
    @State private var size: VehicleSize = .compacte

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Modèle (ex. Peugeot 208)", text: $name)
                    TextField("Immatriculation", text: $plate).textInputAutocapitalization(.characters)
                }
                Section("Taille") {
                    Picker("Taille", selection: $size) {
                        ForEach(VehicleSize.allCases) { Label($0.label, systemImage: $0.icon).tag($0) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
            }
            .tint(.neonPink)
            .scrollContentBackground(.hidden)
            .background(NeonBackground())
            .font(.body(16))
            .navigationTitle("Nouveau véhicule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        store.updateCurrentClient { $0.vehicles.append(Vehicle(name: name, plate: plate.uppercased(), size: size)) }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct BecomeProView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var manager = ""
    @State private var siret = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var district = ""
    @State private var activity = "Lavage à domicile"
    @State private var mode: InterventionMode = .domicile
    @State private var waterless = true
    @State private var selected: Set<String> = ["lavage-ext", "lavage-complet"]
    @State private var taxID = ""
    @State private var birthDate = Calendar.current.date(byAdding: .year, value: -30, to: Date()) ?? Date()
    @State private var fiscalAddress = ""
    @State private var insurer = ""
    @State private var rcProUntil = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    @State private var independent = false
    @State private var sent = false

    private let activities = ["Lavage à domicile", "Lavage auto", "Detailing / esthétique", "Vitres teintées / covering"]

    private var valid: Bool {
        !name.isEmpty && !manager.isEmpty && siret.filter(\.isNumber).count == 14 && !phone.isEmpty && !selected.isEmpty
            && !taxID.isEmpty && !fiscalAddress.isEmpty && !insurer.isEmpty && rcProUntil > Date() && independent
    }

    var body: some View {
        NavigationStack {
            Group {
                if sent {
                    VStack(spacing: 16) {
                        Spacer()
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 64)).foregroundStyle(LinearGradient.signatureDiagonal)
                        Text("DOSSIER ENVOYÉ").font(.display(38)).foregroundStyle(Color.ink).neonGlow()
                        Text("L'équipe Glozz vérifie vos justificatifs (Kbis, RC Pro, identité) et active votre compte sous 48 h.")
                            .font(.body(16)).foregroundStyle(Color.inkMuted).multilineTextAlignment(.center)
                        Spacer()
                        Button("Fermer") { dismiss() }.buttonStyle(GradientButtonStyle())
                    }
                    .padding(24)
                } else {
                    form
                }
            }
            .background(NeonBackground())
            .navigationTitle(sent ? "" : "Devenir pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !sent {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Envoyer") {
                            store.applyAsPro(name: name, manager: manager, siret: siret, phone: phone, email: email,
                                             district: district, activity: activity, mode: mode, serviceIDs: Array(selected),
                                             waterless: waterless, taxID: taxID, birthDate: birthDate,
                                             fiscalAddress: fiscalAddress, insurer: insurer, rcProUntil: rcProUntil)
                            withAnimation { sent = true }
                        }
                        .disabled(!valid)
                    }
                }
            }
        }
    }

    private var form: some View {
        Form {
            Section("Entreprise") {
                TextField("Nom commercial", text: $name)
                TextField("Gérant", text: $manager).textContentType(.name)
                TextField("SIRET (14 chiffres)", text: $siret).keyboardType(.numberPad)
                Picker("Activité", selection: $activity) { ForEach(activities, id: \.self) { Text($0) } }
            }
            Section("Contact") {
                TextField("Téléphone", text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
                TextField("E-mail", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                TextField("Arrondissement / ville", text: $district)
            }
            Section {
                Picker("Mode", selection: $mode) { ForEach(InterventionMode.allCases, id: \.self) { Text($0.label) } }
                if mode != .atelier { Toggle("Je lave sans eau", isOn: $waterless) }
            } header: { Text("Intervention") } footer: {
                Text("Le lavage à l'eau est interdit dans la rue : sans lavage sans eau, seules les voitures en parking ou cour privée vous seront proposées.")
            }
            Section("Prestations proposées") {
                ForEach(store.services) { s in
                    Toggle(isOn: Binding(get: { selected.contains(s.id) }, set: { on in
                        if on { selected.insert(s.id) } else { selected.remove(s.id) }
                    })) {
                        VStack(alignment: .leading) {
                            Text(s.name)
                            Text("Prix conseillé \(s.basePrice.euros) · prix libre").font(.caption).foregroundStyle(Color.inkMuted)
                        }
                    }
                }
            }
            Section {
                TextField("Assureur", text: $insurer)
                DatePicker("Valable jusqu'au", selection: $rcProUntil, displayedComponents: .date)
            } header: { Text("Assurance RC Pro") } footer: {
                Text("Obligatoire, avec garantie « biens confiés » couvrant le véhicule du client.")
            }
            Section {
                TextField("Numéro fiscal", text: $taxID)
                DatePicker("Date de naissance", selection: $birthDate, displayedComponents: .date)
                TextField("Adresse fiscale", text: $fiscalAddress)
            } header: { Text("Informations fiscales (DAC7)") } footer: {
                Text("Obligatoires : Glozz transmet chaque année vos revenus perçus via la plateforme à l'administration fiscale.")
            }
            Section {
                Toggle("Je reste indépendant : je fixe mes prix, mes horaires et je peux refuser une mission.", isOn: $independent)
            }
        }
        .tint(.neonPink)
        .scrollContentBackground(.hidden)
        .font(.body(16))
    }
}

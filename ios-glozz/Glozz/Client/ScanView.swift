import SwiftUI

/// AI scan: consent → choose vehicle → 4 guided photos → Glow Score, defects, recommended services → booking.
struct ScanView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var initialVehicleID: String? = nil
    var onBook: (BookingRequest) -> Void = { _ in }
    @State private var vehicleID: String?
    @State private var showCamera = false
    @State private var photos: [String] = []
    @State private var analyzing = false
    @State private var result: AIService.ScanResult?
    @State private var error: String?

    private var vehicle: Vehicle? {
        let list = store.currentClient?.vehicles ?? []
        return list.first { $0.id == vehicleID } ?? list.first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !store.growth.aiConsent {
                        consentCard
                    } else if let v = vehicle {
                        if initialVehicleID == nil && (store.currentClient?.vehicles.count ?? 0) > 1 { vehiclePicker }
                        if let result {
                            resultView(result, v)
                        } else if analyzing {
                            analyzingView
                        } else {
                            intro(v)
                        }
                        if let error {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.body(14, weight: .semibold)).foregroundStyle(Color.danger)
                        }
                    } else {
                        EmptyStateView(icon: "car.fill", title: "Aucun véhicule",
                                       message: "Ajoutez votre voiture dans Profil › Mon garage pour la scanner.")
                    }
                }
                .padding(16)
            }
            .glozzScreen()
            .navigationTitle("SCAN IA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer", systemImage: "xmark") { dismiss() }
                }
            }
            .onAppear { if vehicleID == nil { vehicleID = initialVehicleID } }
            .fullScreenCover(isPresented: $showCamera) {
                GuidedCameraView(title: "Scan de \(vehicle?.name ?? "votre voiture")", angles: CaptureAngles.client) { shots in
                    photos = shots
                    Task { await analyze() }
                }
            }
        }
    }

    // MARK: Steps

    private var consentCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "viewfinder").font(.system(size: 40)).foregroundStyle(Color.neonCyan).neonGlow(.neonCyan)
            HStack(spacing: 6) {
                Text("DIAGNOSTIC").font(.display(30)).foregroundStyle(Color.ink)
                Text("en 30 s").font(.script(30)).foregroundStyle(Color.neonPink)
            }
            Text("Prenez 4 photos de votre voiture. L'IA estime son Glow Score, repère les défauts et propose les prestations adaptées.")
                .font(.body(15)).foregroundStyle(Color.inkMuted)
            VStack(alignment: .leading, spacing: 8) {
                Label("Les photos sont envoyées à un modèle d'IA uniquement pour ce diagnostic.", systemImage: "lock.shield")
                Label("Elles ne sont ni publiées ni revendues.", systemImage: "eye.slash")
                Label("Vous pouvez retirer votre accord à tout moment dans Profil.", systemImage: "arrow.uturn.backward")
            }
            .font(.body(13)).foregroundStyle(Color.ink)
            Button("J'accepte et je scanne") { store.growth.aiConsent = true }
                .buttonStyle(GradientButtonStyle())
        }
        .padding(18)
        .neonCard(radius: 22, strong: true)
    }

    private var vehiclePicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(store.currentClient?.vehicles ?? []) { v in
                    Button {
                        vehicleID = v.id
                        result = nil; photos = []; error = nil
                    } label: { ChipView(label: v.name, selected: v.id == vehicle?.id) }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func intro(_ v: Vehicle) -> some View {
        VStack(spacing: 18) {
            GlowRing(score: store.glowScore(v), size: 170)
                .padding(.top, 10)
            Text("Score estimé sans scan, il baisse avec le temps et la météo.")
                .font(.body(13)).foregroundStyle(Color.inkMuted).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(CaptureAngles.client.enumerated()), id: \.offset) { i, a in
                    HStack(spacing: 10) {
                        Text("\(i + 1)").font(.body(13, weight: .heavy)).foregroundStyle(Color.night)
                            .frame(width: 24, height: 24).background(Color.neonCyan, in: .circle)
                        Text(a).font(.body(15, weight: .semibold)).foregroundStyle(Color.ink)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .neonCard()
            Button {
                error = nil
                showCamera = true
            } label: { Label("Lancer le scan", systemImage: "camera.fill") }
            .buttonStyle(GradientButtonStyle())
        }
    }

    private var analyzingView: some View {
        VStack(spacing: 16) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(photos, id: \.self) { PhotoThumb(name: $0, height: 90).frame(width: 90) } }
            }
            ProgressView().tint(Color.neonCyan).scaleEffect(1.4).padding(.top, 20)
            Text("L'IA analyse votre voiture…").font(.body(16, weight: .semibold)).foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity)
    }

    private func resultView(_ r: AIService.ScanResult, _ v: Vehicle) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 18) {
                GlowRing(score: r.score, size: 130)
                VStack(alignment: .leading, spacing: 6) {
                    Text(GlowRing.label(r.score)).font(.script(30)).foregroundStyle(Color.neonPink)
                    Text(r.summary).font(.body(14)).foregroundStyle(Color.ink)
                }
            }
            .padding(16)
            .neonCard(radius: 22, strong: true)

            if !r.issues.isEmpty {
                SectionTitle(text: "Ce que l'IA a vu")
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(r.issues, id: \.self) { i in
                        Label(i, systemImage: "exclamationmark.circle.fill")
                            .font(.body(14)).foregroundStyle(Color.ink)
                            .symbolRenderingMode(.palette).foregroundStyle(Color.night, Color.neonPink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).neonCard()
            }

            let recos = r.serviceIDs.compactMap { store.service($0) }
            if !recos.isEmpty {
                SectionTitle(text: "Recommandé")
                ForEach(recos) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.name).font(.body(16, weight: .bold)).foregroundStyle(Color.ink)
                            Text(s.summary).font(.body(12)).foregroundStyle(Color.inkMuted).lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.neonCyan)
                    }
                    .padding(14).neonCard()
                }
            }

            Button("Réserver ces prestations") {
                let req = request(from: r, v)
                dismiss()
                onBook(req)
            }
            .buttonStyle(GradientButtonStyle())

            Button("Refaire un scan") { result = nil; photos = []; showCamera = true }
                .font(.body(15, weight: .semibold)).foregroundStyle(Color.neonCyan)
                .frame(maxWidth: .infinity)

            Text("Estimation indicative : le pro confirme l'état sur place avant de commencer.")
                .font(.body(12)).foregroundStyle(Color.inkMuted)
        }
    }

    // MARK: Logic

    private func analyze() async {
        guard let v = vehicle, !photos.isEmpty else { return }
        analyzing = true
        error = nil
        defer { analyzing = false }
        let images = photos.compactMap { PhotoStore.uiImage($0) }
        do {
            let r = try await AIService.analyzeCar(images: images, vehicle: v.name, services: store.services)
            store.applyScan(vehicleID: v.id, score: r.score, summary: r.summary)
            withAnimation(.spring) { result = r }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? "Analyse impossible. Réessayez."
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    private func request(from r: AIService.ScanResult, _ v: Vehicle) -> BookingRequest {
        var req = BookingRequest()
        req.serviceIDs = r.serviceIDs.filter { store.service($0) != nil }
        if req.serviceIDs.isEmpty { req.serviceIDs = ["lavage-complet"] }
        req.vehicleName = v.name
        req.plate = v.plate
        req.size = v.size
        req.condition = VehicleCondition(rawValue: r.condition) ?? .normal
        req.photos = photos
        req.address = store.currentClient?.address ?? ""
        req.parking = store.currentClient?.defaultParking ?? .parking
        req.date = Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: Date().addingTimeInterval(86400)) ?? Date()
        return req
    }
}

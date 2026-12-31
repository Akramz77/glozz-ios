import SwiftUI
import Combine

/// Full-screen incoming request: 30 s to decide, net gain, approximate zone only, slide to accept.
struct IncomingMissionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bookingID: String

    @State private var remaining = 30.0
    @State private var drag: CGFloat = 0
    @State private var accepted = false
    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            NeonBackground()
            if let b = store.booking(bookingID), b.status == .pending || accepted {
                content(b)
            } else {
                VStack(spacing: 16) {
                    EmptyStateView(icon: "clock.badge.xmark", title: "Demande plus disponible", message: "Le client a annulé ou un autre pro a répondu.")
                    Button("Fermer") { dismiss() }.font(.body(16, weight: .bold))
                }
            }
        }
        .onReceive(timer) { _ in
            guard !accepted else { return }
            remaining = max(0, remaining - 0.1)
            if remaining == 0 { dismiss() }
        }
    }

    private func content(_ b: Booking) -> some View {
        let pro = store.currentPro
        let distance = pro.map { p -> Double in
            let zoneCoord = b.clientID == store.currentClientID ? SeedData.clientHome : p.coordinate
            return p.distanceKm(from: zoneCoord)
        } ?? 0
        let zone = store.nearestZone(to: b.clientID == store.currentClientID ? SeedData.clientHome : (pro?.coordinate ?? SeedData.clientHome))
        return VStack(spacing: 18) {
            HStack {
                Text("NOUVELLE").font(.display(34)).foregroundStyle(Color.ink).neonGlow()
                Text("mission").font(.script(34)).foregroundStyle(Color.neonPink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.inkMuted)
                        .frame(width: 40, height: 40).background(Color.card, in: .circle)
                }
                .accessibilityLabel("Plus tard")
            }
            ZStack {
                Circle().stroke(Color.card, lineWidth: 12)
                Circle().trim(from: 0, to: remaining / 30)
                    .stroke(LinearGradient.signatureDiagonal, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: remaining)
                VStack(spacing: 2) {
                    Text("Gain net estimé").font(.body(13, weight: .semibold)).foregroundStyle(Color.inkMuted)
                    PriceTag(amount: store.proNet(of: b), size: 30)
                    Text("\(Int(remaining.rounded(.up))) s").font(.body(14, weight: .bold)).foregroundStyle(Color.ink)
                        .contentTransition(.numericText(countsDown: true))
                }
            }
            .frame(width: 210, height: 210)
            VStack(alignment: .leading, spacing: 10) {
                row("sparkles", b.serviceNames)
                row("car.side", "\(b.vehicleSize.label) · \(b.condition.label)")
                row("mappin.and.ellipse", b.location == .atelier ? "Dans votre atelier" : "Secteur \(zone.name) · ~\(String(format: "%.1f", distance).replacingOccurrences(of: ".", with: ",")) km")
                row("clock", b.asap ? "Au plus vite" : "\(b.date.frDay) à \(b.date.frTime)")
                row("parkingsign", b.parking.label)
                if !b.clientPhotos.isEmpty {
                    row("camera.fill", "\(b.clientPhotos.count) photo\(b.clientPhotos.count > 1 ? "s" : "") du client")
                }
                if store.isReliable(b.clientID) {
                    Label("Client fiable", systemImage: "checkmark.seal.fill").font(.body(13, weight: .bold)).foregroundStyle(Color.success)
                }
                Text("L'adresse exacte s'affiche après acceptation.").font(.body(12)).foregroundStyle(Color.inkMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .neonCard()
            Spacer(minLength: 0)
            slideToAccept(b)
            Button("Refuser (sans effet sur votre classement)") {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                store.refuse(b.id)
                dismiss()
            }
            .font(.body(14, weight: .semibold)).foregroundStyle(Color.inkMuted)
        }
        .padding(20)
    }

    private func row(_ icon: String, _ text: String) -> some View {
        Label {
            Text(text).font(.body(15, weight: .semibold)).foregroundStyle(Color.ink)
        } icon: {
            Image(systemName: icon).foregroundStyle(Color.neonCyan)
        }
    }

    private func slideToAccept(_ b: Booking) -> some View {
        GeometryReader { g in
            let knob: CGFloat = 58
            let maxX = g.size.width - knob - 8
            ZStack(alignment: .leading) {
                Capsule().fill(Color.card)
                    .overlay(Capsule().strokeBorder(LinearGradient.signatureDiagonal.opacity(0.6), lineWidth: 1))
                Capsule().fill(LinearGradient.signature.opacity(0.35)).frame(width: drag + knob + 8)
                Text(accepted ? "ACCEPTÉE" : "GLISSER POUR ACCEPTER")
                    .font(.display(20)).foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity)
                    .opacity(accepted ? 1 : 1 - Double(drag / max(1, maxX)))
                Circle().fill(LinearGradient.signatureDiagonal)
                    .frame(width: knob, height: knob)
                    .overlay(Image(systemName: accepted ? "checkmark" : "chevron.right.2").font(.system(size: 20, weight: .heavy)).foregroundStyle(Color.night))
                    .shadow(color: .neonPink.opacity(0.6), radius: 12)
                    .offset(x: 4 + drag)
                    .gesture(DragGesture()
                        .onChanged { v in if !accepted { drag = min(maxX, max(0, v.translation.width)) } }
                        .onEnded { _ in
                            if drag > maxX * 0.85 {
                                accepted = true
                                drag = maxX
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                                store.accept(b.id)
                                Task {
                                    try? await Task.sleep(for: .milliseconds(700))
                                    dismiss()
                                }
                            } else {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { drag = 0 }
                            }
                        })
            }
        }
        .frame(height: 66)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Accepter la mission")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            accepted = true
            store.accept(b.id)
            dismiss()
        }
    }
}

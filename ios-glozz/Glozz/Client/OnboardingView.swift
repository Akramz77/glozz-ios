import SwiftUI

/// First launch: 3 pages with Glozzy, then parking choice. Shown until `growth.onboardingDone`.
struct OnboardingView: View {
    @Environment(AppStore.self) private var store
    @State private var page = 0
    @State private var parking: ParkingSpot = .parking
    @State private var float = false

    private struct Page { let kicker: String; let title: String; let script: String; let text: String; let icon: String }
    private let pages: [Page] = [
        .init(kicker: "BIENVENUE", title: "VOTRE VOITURE", script: "brille", text: "Un pro du lavage vient à vous, dans la rue, au parking ou à l'atelier. Sans eau quand c'est la rue.", icon: ""),
        .init(kicker: "SCAN IA", title: "LE GLOW", script: "Score", text: "4 photos, 30 secondes : l'IA note l'éclat de votre voiture et propose les bonnes prestations.", icon: "viewfinder"),
        .init(kicker: "CONFIANCE", title: "PAYÉ QUAND", script: "c'est validé", text: "Votre paiement est retenu, pas débité. Il n'est versé au pro qu'après vos photos avant/après et votre validation.", icon: "lock.shield.fill")
    ]

    var body: some View {
        ZStack {
            NeonBackground()
            VStack(spacing: 0) {
                HStack {
                    GlozzWordmark(size: 22)
                    Spacer()
                    if page < pages.count {
                        Button("Passer") { withAnimation { page = pages.count } }
                            .font(.body(15, weight: .semibold)).foregroundStyle(Color.inkMuted)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8)

                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in pageView(pages[i], index: i).tag(i) }
                    parkingPage.tag(pages.count)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(0...pages.count, id: \.self) { i in
                        Capsule().fill(i == page ? AnyShapeStyle(LinearGradient.signature) : AnyShapeStyle(Color.white.opacity(0.2)))
                            .frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .animation(.spring, value: page)
                .padding(.bottom, 18)

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    if page < pages.count { withAnimation { page += 1 } } else { finish() }
                } label: { Text(page < pages.count ? "Suivant" : "C'est parti") }
                .buttonStyle(GradientButtonStyle())
                .padding(.horizontal, 20)

                Button("Je suis un pro du lavage") {
                    store.growth.onboardingDone = true
                    store.role = .pro
                }
                .font(.body(14, weight: .semibold)).foregroundStyle(Color.neonCyan)
                .padding(.vertical, 14)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            parking = store.currentClient?.defaultParking ?? .parking
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { float = true }
        }
    }

    private func pageView(_ p: Page, index: Int) -> some View {
        VStack(spacing: 18) {
            Spacer()
            if index == 0 {
                Image("glozzy").resizable().scaledToFit().frame(height: 250)
                    .offset(y: float ? -8 : 8)
                    .shadow(color: .neonCyan.opacity(0.45), radius: 30)
            } else {
                Image(systemName: p.icon).font(.system(size: 86, weight: .light))
                    .foregroundStyle(LinearGradient.signatureDiagonal)
                    .frame(height: 200)
                    .shadow(color: .neonPink.opacity(0.5), radius: 24)
            }
            Text(p.kicker).font(.body(12, weight: .heavy)).foregroundStyle(Color.neonCyan).tracking(3)
            VStack(spacing: -6) {
                Text(p.title).font(.display(44)).foregroundStyle(Color.ink).neonGlow(.neonCyan)
                Text(p.script).font(.script(44)).foregroundStyle(Color.neonPink)
            }
            .multilineTextAlignment(.center)
            Text(p.text).font(.body(16)).foregroundStyle(Color.inkMuted).multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            Spacer()
        }
    }

    private var parkingPage: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("OÙ DORT").font(.display(40)).foregroundStyle(Color.ink)
            Text("votre voiture ?").font(.script(38)).foregroundStyle(Color.neonPink).padding(.top, -14)
            Text("On l'utilise pour proposer le bon lavage (sans eau dans la rue).").font(.body(15))
                .foregroundStyle(Color.inkMuted).multilineTextAlignment(.center).padding(.horizontal, 30)
            VStack(spacing: 10) {
                ForEach(ParkingSpot.allCases) { p in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        parking = p
                    } label: {
                        HStack {
                            Image(systemName: icon(p)).frame(width: 30).foregroundStyle(parking == p ? Color.night : Color.neonCyan)
                            Text(p.label).font(.body(17, weight: .bold))
                            Spacer()
                            if parking == p { Image(systemName: "checkmark.circle.fill") }
                        }
                        .foregroundStyle(parking == p ? Color.night : Color.ink)
                        .padding(16)
                        .background {
                            if parking == p { RoundedRectangle(cornerRadius: 16).fill(LinearGradient.signature) }
                            else { RoundedRectangle(cornerRadius: 16).fill(Color.card) }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            Spacer()
        }
    }

    private func icon(_ p: ParkingSpot) -> String {
        switch p {
        case .rue: "road.lanes"
        case .parking: "parkingsign.circle"
        case .prive: "house"
        }
    }

    private func finish() {
        store.updateCurrentClient { $0.defaultParking = parking }
        store.growth.onboardingDone = true
    }
}

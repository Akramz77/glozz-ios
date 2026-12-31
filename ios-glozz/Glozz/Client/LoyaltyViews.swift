import SwiftUI

/// Glow points, tier ladder, badges and earning rules.
struct LoyaltyView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let pts = store.points(store.currentClient)
        let tier = GlowTier.tier(for: pts)
        let owned = Set(store.currentClient?.badges ?? [])
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(spacing: 6) {
                    Image(systemName: tier.icon).font(.system(size: 54)).foregroundStyle(LinearGradient.signatureDiagonal)
                        .shadow(color: .neonPink.opacity(0.6), radius: 16)
                    Text("\(pts)").font(.display(64)).foregroundStyle(Color.ink).neonGlow(.neonCyan)
                    Text("points Glow").font(.script(28)).foregroundStyle(Color.neonPink).padding(.top, -14)
                    Text("Niveau \(tier.label)").font(.body(15, weight: .bold)).foregroundStyle(Color.ink)
                    Text(tier.perk).font(.body(13)).foregroundStyle(Color.inkMuted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .neonCard(radius: 24, strong: true)

                SectionTitle(text: "Niveaux")
                VStack(spacing: 0) {
                    ForEach(GlowTier.allCases) { t in
                        HStack(spacing: 12) {
                            Image(systemName: t.icon).frame(width: 28)
                                .foregroundStyle(pts >= t.threshold ? Color.neonCyan : Color.inkMuted)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(t.label) · \(t.threshold) pts").font(.body(15, weight: .bold)).foregroundStyle(Color.ink)
                                Text(t.perk).font(.body(12)).foregroundStyle(Color.inkMuted)
                            }
                            Spacer()
                            if t == tier { Text("ACTUEL").font(.body(10, weight: .heavy)).foregroundStyle(Color.neonPink) }
                        }
                        .padding(.vertical, 10)
                        if t != GlowTier.allCases.last { Divider().overlay(Color.white.opacity(0.08)) }
                    }
                }
                .padding(.horizontal, 14).neonCard()

                SectionTitle(text: "Badges", trailing: "\(owned.count)/\(GlowBadge.all.count)")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(GlowBadge.all) { b in
                        let has = owned.contains(b.id)
                        VStack(spacing: 6) {
                            Image(systemName: b.icon).font(.system(size: 26))
                                .foregroundStyle(has ? AnyShapeStyle(LinearGradient.signatureDiagonal) : AnyShapeStyle(Color.inkMuted.opacity(0.4)))
                                .frame(width: 58, height: 58)
                                .background(Color.cardHigh, in: .circle)
                            Text(b.title).font(.body(12, weight: .bold)).foregroundStyle(has ? Color.ink : Color.inkMuted)
                                .multilineTextAlignment(.center).lineLimit(2)
                            Text(b.detail).font(.body(10)).foregroundStyle(Color.inkMuted).multilineTextAlignment(.center).lineLimit(3)
                        }
                        .frame(maxWidth: .infinity)
                        .opacity(has ? 1 : 0.7)
                    }
                }

                SectionTitle(text: "Gagner des points")
                VStack(alignment: .leading, spacing: 10) {
                    rule("Prestation validée", GlowPointsRule.booking)
                    rule("Avis laissé", GlowPointsRule.review)
                    rule("Avant/après partagé", GlowPointsRule.reel)
                    rule("Ami parrainé", GlowPointsRule.referral)
                }
                .padding(14).neonCard()
                Text("Les points n'ont pas de valeur monétaire et ne sont pas échangeables contre de l'argent.")
                    .font(.body(12)).foregroundStyle(Color.inkMuted)
            }
            .padding(16)
        }
        .glozzScreen()
        .navigationTitle("FIDÉLITÉ")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rule(_ t: String, _ n: Int) -> some View {
        HStack {
            Text(t).font(.body(15)).foregroundStyle(Color.ink)
            Spacer()
            Text("+\(n) pts").font(.body(15, weight: .heavy)).foregroundStyle(Color.neonCyan)
        }
    }
}

/// Glozz Pass: monthly subscription, discount on every booking (financed by Glozz, not the pro).
struct PassView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmCancel = false

    var body: some View {
        let has = store.currentClient?.hasPass == true
        let rate = Int(store.growth.passDiscountRate * 100)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text("GLOZZ").font(.display(40)).foregroundStyle(Color.ink).neonGlow(.neonCyan)
                        Text("Pass").font(.script(42)).foregroundStyle(Color.neonPink)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        PriceTag(amount: store.growth.passPrice, size: 26)
                        Text("/ mois, sans engagement").font(.body(14)).foregroundStyle(Color.inkMuted)
                    }
                    if has, let since = store.currentClient?.passSince {
                        Label("Actif depuis le \(since.frDay)", systemImage: "checkmark.seal.fill")
                            .font(.body(14, weight: .bold)).foregroundStyle(Color.success)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .neonCard(radius: 24, strong: true)

                VStack(alignment: .leading, spacing: 14) {
                    perk("percent", "-\(rate) % sur chaque prestation", "Appliqué automatiquement, le pro reçoit son prix complet.")
                    perk("sparkles", "Cumulable avec vos points Glow", "Vos points et badges continuent de monter.")
                    perk("xmark.circle", "Résiliable en un geste", "Ici même, sans frais.")
                }
                .padding(16).neonCard()

                if has {
                    Button("Résilier le Pass", role: .destructive) { confirmCancel = true }
                        .font(.body(16, weight: .bold)).frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Color.card, in: .capsule)
                } else {
                    Button("Activer le Pass") {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        store.subscribePass()
                    }
                    .buttonStyle(GradientButtonStyle())
                }
                Text("Version de démonstration : aucun paiement n'est encore prélevé.")
                    .font(.body(12)).foregroundStyle(Color.inkMuted)
            }
            .padding(16)
        }
        .glozzScreen()
        .navigationTitle("PASS")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Résilier le Pass ?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Résilier", role: .destructive) { store.cancelPass() }
        } message: { Text("La remise ne s'appliquera plus aux prochaines réservations.") }
    }

    private func perk(_ icon: String, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.night).frame(width: 32, height: 32)
                .background(LinearGradient.signatureDiagonal, in: .rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.body(15, weight: .bold)).foregroundStyle(Color.ink)
                Text(d).font(.body(13)).foregroundStyle(Color.inkMuted)
            }
        }
    }
}

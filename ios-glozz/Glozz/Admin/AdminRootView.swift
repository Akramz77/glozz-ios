import SwiftUI
import Charts

struct AdminRootView: View {
    var body: some View {
        TabView {
            Tab("Tableau", systemImage: "chart.bar.xaxis") { AdminDashboardView() }
            Tab("Pros", systemImage: "wrench.and.screwdriver") { AdminProsView() }
            Tab("Clients", systemImage: "person.2") { AdminClientsView() }
            Tab("Réservations", systemImage: "calendar") { AdminBookingsView() }
            Tab("Prospection", systemImage: "phone.arrow.up.right") { ProspectionView() }
        }
    }
}

struct AdminSpaceMenu: ToolbarContent {
    @Environment(AppStore.self) private var store
    @Binding var confirmReset: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Section("Changer d'espace") {
                    ForEach(AppRole.allCases) { role in
                        Button(role.label, systemImage: role.icon) { store.role = role }
                    }
                }
                Button("Réinitialiser la démo", systemImage: "arrow.counterclockwise", role: .destructive) { confirmReset = true }
            } label: {
                Image(systemName: "person.crop.circle.badge.checkmark")
            }
            .accessibilityLabel("Espaces")
        }
    }
}

struct AdminDashboardView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmReset = false

    var body: some View {
        let month = store.doneBookings.filter { $0.date >= store.startOfMonth }
        let volume = month.reduce(0) { $0 + $1.gross }
        let commission = month.reduce(0) { $0 + store.commission(of: $1) }
        let finished = store.bookings.filter { !$0.status.isActive }
        let successRate = finished.isEmpty ? 0 : Double(finished.filter { $0.status == .done }.count) / Double(finished.count)
        let basket = store.doneBookings.isEmpty ? 0 : store.doneBookings.reduce(0) { $0 + $1.gross } / Double(store.doneBookings.count)
        let weeks = store.weeklyCounts(weeks: 5)

        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        GlozzWordmark(size: 26)
                        Text("ADMIN").font(.display(56)).foregroundStyle(Color.ink).neonGlow()
                        Text("Tableau de bord de la plateforme").font(.body(16, weight: .medium)).foregroundStyle(Color.inkMuted)
                    }

                    HStack(spacing: 10) {
                        MetricTile(icon: "person.2", value: "\(store.clients.count)", label: "clients")
                        MetricTile(icon: "briefcase", value: "\(store.activePros.count)", label: "pros actifs")
                        MetricTile(icon: "eurosign.circle", value: commission.rounded().euros, label: "commission ce mois")
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("RÉSERVATIONS PAR SEMAINE").font(.display(22)).foregroundStyle(Color.ink)
                        Chart(weeks, id: \.label) { w in
                            BarMark(x: .value("Semaine", w.label), y: .value("Réservations", w.count))
                                .foregroundStyle(LinearGradient(colors: [.neonPink, .neonCyan], startPoint: .bottom, endPoint: .top))
                                .clipShape(.rect(cornerRadius: 6))
                                .annotation(position: .top) {
                                    Text("\(w.count)").font(.body(12, weight: .bold)).foregroundStyle(Color.inkMuted)
                                }
                        }
                        .chartYAxis { AxisMarks { _ in AxisGridLine().foregroundStyle(Color.white.opacity(0.08)); AxisValueLabel() } }
                        .frame(height: 190)
                    }
                    .padding(16)
                    .neonCard()

                    HStack(spacing: 10) {
                        MetricTile(icon: "chart.line.uptrend.xyaxis", value: volume.rounded().euros, label: "volume d'affaires")
                        MetricTile(icon: "checkmark.seal", value: "\(Int(successRate * 100)) %", label: "missions réussies")
                        MetricTile(icon: "cart", value: basket.rounded().euros, label: "panier moyen")
                    }

                    AdminManagementSection()

                    pendingSection
                }
                .padding(16)
            }
            .glozzScreen()
            .toolbar { AdminSpaceMenu(confirmReset: $confirmReset) }
            .confirmationDialog("Réinitialiser toutes les données de démo ?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Réinitialiser", role: .destructive) { store.resetDemo() }
            }
            .navigationDestination(for: ProProfile.self) { AdminProDetailView(proID: $0.id) }
            .navigationDestination(for: String.self) { BookingDetailView(bookingID: $0, perspective: .admin) }
        }
    }

    private var pendingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Pros en attente de validation", trailing: "\(store.pendingPros.count)")
            if store.pendingPros.isEmpty {
                Label("Tous les dossiers sont traités.", systemImage: "checkmark.circle")
                    .font(.body(15)).foregroundStyle(Color.inkMuted)
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading).neonCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(store.pendingPros) { pro in
                        HStack(spacing: 12) {
                            NavigationLink(value: pro) {
                                HStack(spacing: 12) {
                                    ProAvatar(pro: pro, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pro.name).font(.body(16, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
                                        Text("\(pro.city) \(pro.district) · \(pro.activity)").font(.body(13)).foregroundStyle(Color.inkMuted).lineLimit(1)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Button("Valider") {
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                                withAnimation(.snappy) { store.setProStatus(pro.id, .active) }
                            }
                            .font(.body(15, weight: .heavy))
                            .foregroundStyle(Color.night)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .background(LinearGradient.signature, in: .capsule)
                        }
                        .padding(12)
                        if pro.id != store.pendingPros.last?.id {
                            Divider().overlay(Color.white.opacity(0.06))
                        }
                    }
                }
                .neonCard()
            }
        }
    }

}

struct MetricTile: View {
    let icon: String
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(Color.neonCyan)
            Text(value).font(.display(28, relativeTo: .title)).foregroundStyle(Color.ink).minimumScaleFactor(0.6).lineLimit(1)
                .shadow(color: .neonCyan.opacity(0.4), radius: 8)
            Text(label).font(.body(13)).foregroundStyle(Color.inkMuted).lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .neonCard(radius: 16)
    }
}

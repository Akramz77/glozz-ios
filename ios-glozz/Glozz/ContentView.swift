import SwiftUI

struct ContentView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch store.role {
            case .client: ClientRootView()
            case .pro: ProRootView()
            case .admin: AdminRootView()
            }
        }
        .id(store.role)
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.3), value: store.role)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                store.runAutoValidation()
                store.refreshAvailability()
            }
        }
        .task {
            await WeatherService.refresh(store)
            if store.growth.notificationsAsked { Notifications.scheduleGlowReminders(store) }
        }
    }
}

/// Shared section to switch between the three spaces (demo: no authentication).
struct RoleSwitcherSection: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Section {
            ForEach(AppRole.allCases) { role in
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    store.role = role
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: role.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.neonCyan)
                            .frame(width: 34, height: 34)
                            .background(Color.neonCyan.opacity(0.12), in: .rect(cornerRadius: 9))
                        Text(role.label).font(.body(17, weight: .semibold)).foregroundStyle(Color.ink)
                        Spacer()
                        if store.role == role {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.neonPink)
                        }
                    }
                }
                .listRowBackground(Color.card)
            }
        } header: {
            Text("Changer d'espace").font(.body(13, weight: .semibold))
        } footer: {
            Text("Version de démonstration : les trois espaces sont accessibles depuis ce téléphone.")
                .font(.body(13))
        }
    }
}

#Preview {
    ContentView().environment(AppStore())
}

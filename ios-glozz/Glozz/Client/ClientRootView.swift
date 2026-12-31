import SwiftUI

enum ClientTab: Hashable { case home, explore, bookings, profile }

struct ClientRootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab: ClientTab = .home

    var body: some View {
        TabView(selection: $tab) {
            Tab("Accueil", systemImage: "sparkles", value: ClientTab.home) {
                HomeView()
            }
            Tab("Réserver", systemImage: "magnifyingglass", value: ClientTab.explore) {
                CatalogueView()
            }
            Tab("Agenda", systemImage: "calendar", value: ClientTab.bookings) {
                ClientBookingsView()
            }
            Tab("Profil", systemImage: "person.crop.circle", value: ClientTab.profile) {
                ClientProfileView()
            }
        }
        .environment(\.clientTab, $tab)
        .fullScreenCover(isPresented: Binding(get: { !store.growth.onboardingDone },
                                              set: { if !$0 { store.growth.onboardingDone = true } })) {
            OnboardingView()
        }
    }
}

private struct ClientTabKey: EnvironmentKey {
    static let defaultValue: Binding<ClientTab>? = nil
}

extension EnvironmentValues {
    var clientTab: Binding<ClientTab>? {
        get { self[ClientTabKey.self] }
        set { self[ClientTabKey.self] = newValue }
    }
}

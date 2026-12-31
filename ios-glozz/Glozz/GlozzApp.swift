import SwiftUI

@main
struct GlozzApp: App {
    @State private var store = AppStore()

    init() {
        GlozzFont.register()
        GlozzFont.configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(.neonCyan)
        }
    }
}

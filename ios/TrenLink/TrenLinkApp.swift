import SwiftUI

@main
struct TrenLinkApp: App {
    @State private var store = TrenLinkStore()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(store)
                .tint(RenfeTheme.renfePurple)
                .task {
                    await store.ensureLiveActivityStarted()
                    await store.refreshOpenData()
                }
        }
    }
}

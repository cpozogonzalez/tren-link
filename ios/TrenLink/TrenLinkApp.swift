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
                    await store.feedback.requestNotificationPermission()
                    await store.refreshOpenData()
                }
        }
    }
}

import SwiftUI

@main
struct TrenLinkApp: App {
    @State private var store = TrenLinkStore()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(store)
                .tint(EnRutaStyle.purple)
                .task {
                    let allowed = await store.notifications.requestPermission()
                    if allowed {
                        store.enRuta.onSyncLiveActivity?()
                    }
                }
        }
    }
}

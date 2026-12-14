import SwiftUI

@main
struct TrenLinkApp: App {
    @State private var store = TrenLinkStore()

    var body: some Scene {
        WindowGroup {
            EnRutaRootView()
                .environment(store)
                .tint(EnRutaStyle.purple)
                .task {
                    _ = await store.notifications.requestPermission()
                    store.liveActivity.refreshAuthorizationStatus()
                    store.enRuta.onSyncLiveActivity?()
                }
        }
    }
}

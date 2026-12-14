import SwiftUI
import TrenLinkCore

struct MainTabView: View {
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            EnRutaRootView()
                .tabItem {
                    Label("En ruta", systemImage: "train.side.front.car")
                }
                .tag(0)

            CercaniasRootView()
                .tabItem {
                    Label("Cercanías", systemImage: "tram.fill")
                }
                .tag(1)
        }
        .tint(selectedTab == 0 ? EnRutaStyle.purple : CercaniasStyle.red)
    }
}

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var viewModel: CharmKeyAppViewModel

    var body: some View {
        TabView {
            ScreenshotStudioView()
                .tabItem {
                    Label("截屏识图", systemImage: "camera.viewfinder")
                }

            BackTapSetupView()
                .tabItem {
                    Label("轻点背面", systemImage: "hand.tap")
                }

            CrushProfilesView()
                .tabItem {
                    Label("心动档案", systemImage: "heart.circle")
                }

            SettingsView()
                .tabItem {
                    Label("服务设置", systemImage: "slider.horizontal.3")
                }
        }
        .tint(Color(red: 0.96, green: 0.34, blue: 0.54))
    }
}

import SwiftUI

@main
struct CharmKeyApp: App {
    @StateObject private var viewModel = CharmKeyAppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .onOpenURL { _ in
                    viewModel.reloadFromAppGroup()
                }
        }
    }
}

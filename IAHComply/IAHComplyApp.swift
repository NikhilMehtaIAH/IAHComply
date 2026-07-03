import SwiftUI

@main
struct IAHComplyApp: App {
    @StateObject var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    _ = MicrosoftAuthService.handleOpenURL(url)
                }
        }
    }
}

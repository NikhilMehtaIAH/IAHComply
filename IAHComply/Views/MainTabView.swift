import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }

            MyNotesView()
                .tabItem {
                    Label("My Notes", systemImage: "bookmark.fill")
                }
        }
        .tint(Color(hex: "2564AA"))
    }
}

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ChatStore
    @State private var selectedTab: Int = 0

    var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                ChatView(selectedTab: $selectedTab)
                    .tabItem {
                        Label("Trò chuyện", systemImage: "bubble.left.and.bubble.right.fill")
                    }
                    .tag(0)

                SettingsView()
                    .tabItem {
                        Label("Cài đặt", systemImage: "gearshape.fill")
                    }
                    .tag(1)
            }

            if store.showFloatingBubble {
                FloatingChatBubbleOverlay()
            }
        }
    }
}

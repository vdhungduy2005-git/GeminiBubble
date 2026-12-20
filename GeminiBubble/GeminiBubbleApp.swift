import SwiftUI

@main
struct GeminiBubbleApp: App {
    @StateObject private var store = ChatStore()
    @StateObject private var voice = VoiceManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(voice)
        }
    }
}

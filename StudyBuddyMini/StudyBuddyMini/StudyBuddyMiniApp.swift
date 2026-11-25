import SwiftUI
import SwiftData

@main
struct StudyBuddyMiniApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Subscription.self, Category.self])
    }
}

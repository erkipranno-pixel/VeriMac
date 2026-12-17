import SwiftUI

@main
struct VeriMacPhoneApp: App {
    @State private var library = Library()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(library)
        }
    }
}

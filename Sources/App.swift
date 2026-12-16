import SwiftUI

@main
struct TVBoxApp: App {

    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
    }
}
import SwiftUI

@main
struct HACKFIEApp: App {

    @StateObject private var auth = AuthService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth)
                .preferredColorScheme(.dark)
                .task {
                    await auth.restoreSession()
                }
        }
    }
}
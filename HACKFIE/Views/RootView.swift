import SwiftUI

struct RootView: View {

    @EnvironmentObject var auth: AuthService

    var body: some View {
        Group {
            if auth.userID != nil {
                MainTabView()
            } else {
                AuthView()
            }
        }
        .animation(
            .easeInOut(duration: 0.25),
            value: auth.userID
        )
    }
}
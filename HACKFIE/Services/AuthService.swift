import Foundation
import Combine
import Supabase

@MainActor
final class AuthService: ObservableObject {

    @Published var userID: UUID?
    @Published var isLoading = false
    @Published var errorMessage = ""

    private let client = SupabaseConfig.client

    func restoreSession() async {
        do {
            let session = try await client.auth.session
            userID = session.user.id
        } catch {
            userID = nil
        }
    }

    func signUp(
        email: String,
        password: String,
        username: String,
        fullName: String
    ) async {
        isLoading = true
        errorMessage = ""
        defer { isLoading = false }

        let cleanUsername = username
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard cleanUsername.count >= 3 else {
            errorMessage = "Username must contain at least 3 characters."
            return
        }

        do {
            let result = try await client.auth.signUp(
                email: email,
                password: password,
                data: [
                    "username": .string(cleanUsername),
                    "full_name": .string(fullName)
                ]
            )

            if let session = result.session {
                userID = session.user.id
            } else {
                errorMessage =
                    "Account created. Confirm your email, then sign in."
            }

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signIn(email: String, password: String) async {
        isLoading = true
        errorMessage = ""
        defer { isLoading = false }

        do {
            let result = try await client.auth.signIn(
                email: email,
                password: password
            )

            userID = result.user.id

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        do {
            try await client.auth.signOut()
            userID = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
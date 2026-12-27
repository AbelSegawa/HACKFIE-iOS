import Foundation
import Combine
import Supabase

@MainActor
final class ChatService: ObservableObject {

    @Published var profiles: [Profile] = []
    @Published var chats: [ChatSummary] = []
    @Published var messages: [Message] = []
    @Published var errorMessage = ""

    private let client = SupabaseConfig.client

    func searchUsers(
        _ text: String,
        excluding userID: UUID
    ) async {
        let term = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !term.isEmpty else {
            profiles = []
            return
        }

        do {
            profiles = try await client
                .from("profiles")
                .select()
                .neq("id", value: userID.uuidString)
                .ilike("username", pattern: "%\(term)%")
                .limit(30)
                .execute()
                .value

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadChats() async {
        do {
            chats = try await client
                .rpc("list_my_chats")
                .execute()
                .value

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startChat(with otherUserID: UUID) async -> UUID? {
        do {
            let id: UUID = try await client
                .rpc(
                    "start_direct_chat",
                    params: ["other_user_id": otherUserID]
                )
                .execute()
                .value

            return id

        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func loadMessages(conversationID: UUID) async {
        do {
            messages = try await client
                .from("messages")
                .select()
                .eq(
                    "conversation_id",
                    value: conversationID.uuidString
                )
                .order("created_at", ascending: true)
                .limit(200)
                .execute()
                .value

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func sendMessage(
        conversationID: UUID,
        senderID: UUID,
        body: String
    ) async {
        let clean = body.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !clean.isEmpty else { return }

        do {
            let message = NewMessage(
                conversation_id: conversationID,
                sender_id: senderID,
                body: clean
            )

            try await client
                .from("messages")
                .insert(message)
                .execute()

            await loadMessages(conversationID: conversationID)

        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
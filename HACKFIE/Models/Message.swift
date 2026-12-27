import Foundation

struct Message: Codable, Identifiable {
    let id: UUID
    let conversation_id: UUID
    let sender_id: UUID
    let body: String
    let created_at: Date
}

struct NewMessage: Encodable {
    let conversation_id: UUID
    let sender_id: UUID
    let body: String
}

struct ChatSummary: Decodable, Identifiable {
    let conversation_id: UUID
    let other_user_id: UUID
    let username: String
    let full_name: String?
    let last_message: String?
    let last_message_at: Date?

    var id: UUID { conversation_id }
}
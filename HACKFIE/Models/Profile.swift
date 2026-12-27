import Foundation

struct Profile: Codable, Identifiable {
    let id: UUID
    var username: String
    var full_name: String?
    var bio: String?
    var avatar_url: String?
    var created_at: Date?
}
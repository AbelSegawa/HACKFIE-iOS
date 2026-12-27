import Foundation
import Supabase

enum SupabaseConfig {
    static let projectURL = URL(
        string: "https://abxgtgvktzlgfejdadtj.supabase.co"
    )!

    static let publishableKey =
        "sb_publishable_Aal7_U4FlMeF0eAfwx3qsw_-bg6nPeU"

    static let client = SupabaseClient(
        supabaseURL: projectURL,
        supabaseKey: publishableKey
    )
}
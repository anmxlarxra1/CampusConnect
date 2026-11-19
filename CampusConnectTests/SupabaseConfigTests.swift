import Testing
import Foundation
@testable import CampusConnect

struct SupabaseConfigTests {
    /// Builds an unsigned JWT-shaped string with the given role (signature irrelevant here).
    private func fakeJWT(role: String) -> String {
        func b64(_ s: String) -> String {
            Data(s.utf8).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        return "\(b64(#"{"alg":"HS256"}"#)).\(b64(#"{"role":"\#(role)","ref":"abc"}"#)).sig"
    }

    @Test func rejectsSecretKeys() {
        #expect(SupabaseConfig.looksLikeSecretKey("sb_secret_abc123"))
        #expect(SupabaseConfig.looksLikeSecretKey(fakeJWT(role: "service_role")))
    }

    @Test func acceptsPublicKeys() {
        #expect(!SupabaseConfig.looksLikeSecretKey("sb_publishable_abc123"))
        #expect(!SupabaseConfig.looksLikeSecretKey(fakeJWT(role: "anon")))
    }

    @Test func mapsPostgresTriggerMessages() {
        let body = #"{"code":"P0001","message":"Sorry, this event is full."}"#.data(using: .utf8)!
        #expect(SupabaseClient.mapError(status: 400, data: body) == .server("Sorry, this event is full."))
    }
}

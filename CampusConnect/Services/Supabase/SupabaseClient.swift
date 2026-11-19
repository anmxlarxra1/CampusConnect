import Foundation

/// A small, dependency-free HTTP client for the three Supabase APIs we use:
///
///   • Auth (GoTrue)   → /auth/v1/...     sign up, sign in, refresh tokens
///   • Database (REST) → /rest/v1/<table> PostgREST turns tables into REST endpoints
///   • Storage         → /storage/v1/...  image uploads
///
/// It is an `actor` because it holds mutable state (the current session) that
/// several async tasks may read/refresh at once; the actor serialises access.
actor SupabaseClient {
    struct Session: Codable, Sendable {
        var accessToken: String
        var refreshToken: String
        var expiresAt: Date
        var user: AuthUser
    }

    let config: SupabaseConfig
    private(set) var session: Session?
    private let urlSession: URLSession
    private static let keychainKey = "supabase.session"

    init(config: SupabaseConfig, urlSession: URLSession = .shared) {
        self.config = config
        self.urlSession = urlSession
        if let data = KeychainStore.load(Self.keychainKey) {
            self.session = try? JSONDecoder().decode(Session.self, from: data)
        }
    }

    // MARK: Session management

    func setSession(_ newSession: Session?) {
        session = newSession
        if let newSession, let data = try? JSONEncoder().encode(newSession) {
            KeychainStore.save(data, for: Self.keychainKey)
        } else {
            KeychainStore.delete(Self.keychainKey)
        }
    }

    /// Returns an access token that is valid for at least another minute,
    /// refreshing it with the refresh token if needed.
    func validAccessToken() async throws -> String {
        guard let current = session else { throw AppError.notAuthenticated }
        if current.expiresAt.timeIntervalSinceNow > 60 { return current.accessToken }
        let refreshed = try await refreshSession(refreshToken: current.refreshToken)
        return refreshed.accessToken
    }

    @discardableResult
    func refreshSession(refreshToken: String) async throws -> Session {
        do {
            let response: TokenResponse = try await send(
                "POST", path: "/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
                body: ["refresh_token": refreshToken], authenticated: false
            )
            guard let newSession = response.session else { throw AppError.notAuthenticated }
            setSession(newSession)
            return newSession
        } catch let error as AppError where error != .network {
            setSession(nil)  // refresh token revoked/expired → force sign in
            throw AppError.notAuthenticated
        }
    }

    // MARK: Generic request

    /// Sends a request and decodes the JSON response into `T`.
    func send<T: Decodable>(
        _ method: String,
        path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable)? = nil,
        headers: [String: String] = [:],
        authenticated: Bool = true
    ) async throws -> T {
        let data = try await sendRaw(method, path: path, query: query, body: body, headers: headers, authenticated: authenticated)
        do {
            return try JSONCoding.decoder.decode(T.self, from: data)
        } catch {
            #if DEBUG
            print("⚠️ Decoding \(T.self) failed:", error, String(data: data, encoding: .utf8) ?? "")
            #endif
            throw error
        }
    }

    /// Sends a request and returns the raw response body.
    @discardableResult
    func sendRaw(
        _ method: String,
        path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable)? = nil,
        rawBody: Data? = nil,
        headers: [String: String] = [:],
        authenticated: Bool = true
    ) async throws -> Data {
        var components = URLComponents(url: config.url.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }

        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.timeoutInterval = 20
        // The anon key identifies the project. It is safe to ship in an app:
        // Row Level Security decides what each user may actually read/write.
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        // The user's JWT tells Postgres *who* is calling → auth.uid() in RLS policies.
        // Unauthenticated calls (sign in / sign up) send only `apikey`: newer
        // `sb_publishable_…` keys are not JWTs and are rejected as a Bearer token.
        if authenticated {
            request.setValue("Bearer \(try await validAccessToken())", forHTTPHeaderField: "Authorization")
        }
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }

        if let rawBody {
            request.httpBody = rawBody
        } else if let body {
            request.httpBody = try JSONCoding.encoder.encode(body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw AppError.network
        }

        guard let http = response as? HTTPURLResponse else { throw AppError.network }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.mapError(status: http.statusCode, data: data)
        }
        return data
    }

    // MARK: Error mapping

    private struct ErrorBody: Decodable {
        let msg: String?
        let message: String?
        let errorDescription: String?
        let error: String?
        let errorCode: String?
        let code: String?
    }

    static func mapError(status: Int, data: Data) -> AppError {
        let body = try? JSONCoding.decoder.decode(ErrorBody.self, from: data)
        let message = body?.msg ?? body?.message ?? body?.errorDescription ?? body?.error ?? "Server error (\(status))."
        let code = body?.errorCode ?? body?.code ?? ""
        let lowered = message.lowercased()

        if code == "invalid_credentials" || lowered.contains("invalid login credentials") { return .invalidCredentials }
        if code == "user_already_exists" || lowered.contains("already registered") { return .emailAlreadyRegistered }
        if code == "email_not_confirmed" || lowered.contains("email not confirmed") { return .emailConfirmationRequired }
        if status == 401 || lowered.contains("jwt expired") { return .notAuthenticated }
        if status == 404 { return .notFound }
        return .server(message)
    }
}

/// Response from /auth/v1/token and /auth/v1/signup.
struct TokenResponse: Decodable {
    struct User: Decodable { let id: UUID; let email: String? }

    let accessToken: String?
    let refreshToken: String?
    let expiresIn: Double?
    let user: User?
    // When email confirmation is ON, /signup returns the user object itself at the top level.
    let id: UUID?
    let email: String?

    var session: SupabaseClient.Session? {
        guard let accessToken, let refreshToken, let user else { return nil }
        return .init(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAt: Date().addingTimeInterval(expiresIn ?? 3600),
            user: AuthUser(id: user.id, email: user.email ?? "")
        )
    }
}

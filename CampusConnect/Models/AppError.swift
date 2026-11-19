import Foundation

/// One error type for the whole app, with human-friendly messages.
/// Services translate low-level failures (HTTP codes, decoding errors) into
/// these cases, so Views never have to understand networking details.
enum AppError: LocalizedError, Equatable {
    case invalidCredentials
    case emailAlreadyRegistered
    case emailConfirmationRequired
    case notAuthenticated
    case notFound
    case network
    case invalidImage
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: return "Incorrect email or password."
        case .emailAlreadyRegistered: return "An account with this email already exists. Try signing in."
        case .emailConfirmationRequired: return "Account created! Check your inbox to confirm your email, then sign in."
        case .notAuthenticated: return "Your session has expired. Please sign in again."
        case .notFound: return "We couldn't find that."
        case .network: return "You appear to be offline. Check your connection and try again."
        case .invalidImage: return "That image couldn't be processed. Try another one."
        case .server(let message): return message
        }
    }

    /// Converts any thrown error into a message suitable for the UI.
    static func message(for error: Error) -> String {
        if let appError = error as? AppError { return appError.errorDescription ?? "Something went wrong." }
        if error is URLError { return AppError.network.errorDescription! }
        if error is DecodingError { return "We received unexpected data from the server." }
        return error.localizedDescription
    }
}

/// Signed-in user identity (from the auth system, separate from the profile).
struct AuthUser: Codable, Hashable, Sendable {
    let id: UUID
    let email: String
}

struct SignUpRequest: Sendable {
    let email: String
    let password: String
    let fullName: String
    let department: String
    let academicYear: Int
}

enum LoadState: Equatable {
    case idle, loading, loaded, failed(String)
}

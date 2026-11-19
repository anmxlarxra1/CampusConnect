import Foundation
import Observation

/// Holds the sign-in / registration form state and validates it.
/// The View binds its text fields to these properties and calls `submit()`.
@MainActor
@Observable
final class AuthViewModel {
    enum Mode: String, CaseIterable { case signIn = "Sign In", register = "Create Account" }

    var mode: Mode = .signIn
    var email = ""
    var password = ""
    var fullName = ""
    var department = Department.all[0]
    var academicYear = 1

    private(set) var isLoading = false
    var errorMessage: String?
    var infoMessage: String?
    /// Inline validation messages, shown only after the user taps the button once.
    private(set) var fieldErrors: [Field: String] = [:]

    enum Field { case email, password, fullName }

    private let session: AppSession

    init(session: AppSession) {
        self.session = session
    }

    func validate() -> Bool {
        var errors: [Field: String] = [:]
        errors[.email] = Validators.email(email)
        if mode == .register {
            errors[.password] = Validators.password(password)
            errors[.fullName] = Validators.fullName(fullName)
        } else if password.isEmpty {
            errors[.password] = "Password is required."
        }
        fieldErrors = errors
        return errors.isEmpty
    }

    func submit() async {
        errorMessage = nil
        infoMessage = nil
        guard validate() else { return }

        isLoading = true
        defer { isLoading = false }
        do {
            switch mode {
            case .signIn:
                try await session.signIn(email: email, password: password)
            case .register:
                try await session.signUp(SignUpRequest(
                    email: email.trimmed, password: password, fullName: fullName.trimmed,
                    department: department, academicYear: academicYear
                ))
            }
        } catch AppError.emailConfirmationRequired {
            infoMessage = AppError.emailConfirmationRequired.errorDescription
            mode = .signIn
        } catch {
            errorMessage = AppError.message(for: error)
        }
    }

    func fillDemoAccount() {
        mode = .signIn
        email = DemoSeed.demoEmail
        password = DemoSeed.demoPassword
        fieldErrors = [:]
    }

    func switchMode(to newMode: Mode) {
        mode = newMode
        fieldErrors = [:]
        errorMessage = nil
    }
}

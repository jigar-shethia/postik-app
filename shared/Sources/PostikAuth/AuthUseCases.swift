import Foundation
import PostikDomain

/// Validates an E.164 phone number and requests an OTP verification SMS via `AuthRepository`.
public struct SendOtpUseCase: UseCase {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute(_ input: PhoneNumber) async -> AppResult<Int> {
        guard input.isValidE164 else {
            return .failure(.validation(message: "Please enter a valid mobile number."))
        }
        return await repository.sendOtp(phone: input)
    }
}

/// Input bundle for `VerifyOtpUseCase` combining phone number and 6-digit OTP code.
public struct VerifyOtpInput: Sendable, Equatable {
    public let phone: PhoneNumber
    public let otp: OtpCode

    public init(phone: PhoneNumber, otp: OtpCode) {
        self.phone = phone
        self.otp = otp
    }
}

/// Validates phone + 6-digit OTP and verifies them with the backend, persisting returned tokens.
public struct VerifyOtpUseCase: UseCase {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute(_ input: VerifyOtpInput) async -> AppResult<OtpVerificationOutcome> {
        guard input.phone.isValidE164 else {
            return .failure(.validation(message: "Invalid phone number."))
        }
        guard input.otp.isValid else {
            return .failure(.validation(message: "Please enter the 6-digit verification code."))
        }
        return await repository.verifyOtp(phone: input.phone, otp: input.otp)
    }
}

/// Input bundle for `RegisterUserUseCase` containing profile name and optional email.
public struct RegisterUserInput: Sendable, Equatable {
    public let name: String
    public let email: String?

    public init(name: String, email: String? = nil) {
        self.name = name
        self.email = email
    }
}

/// Sanitizes and validates profile fields (name 2–100 chars, optional email) before registering a new user.
public struct RegisterUserUseCase: UseCase {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute(_ input: RegisterUserInput) async -> AppResult<User> {
        let trimmedName = input.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedName.count >= 2 && trimmedName.count <= 100 else {
            return .failure(.validation(message: "Name must be between 2 and 100 characters."))
        }

        let trimmedEmail = input.email?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedEmail = (trimmedEmail?.isEmpty == true) ? nil : trimmedEmail
        if let email = normalizedEmail, !Self.isValidEmail(email) {
            return .failure(.validation(message: "Please enter a valid email address."))
        }

        return await repository.registerUser(name: trimmedName, email: normalizedEmail)
    }

    private static func isValidEmail(_ email: String) -> Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains(".") else {
            return false
        }
        return !parts[1].hasPrefix(".") && !parts[1].hasSuffix(".")
    }
}

/// Exchanges the stored refresh token for a fresh access/refresh token pair.
public struct RefreshTokenUseCase: UseCase {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute(_ input: Void = ()) async -> AppResult<AuthSession> {
        await repository.refreshSession()
    }
}

/// Fetches the currently authenticated user's profile from `/auth/me`.
public struct GetCurrentUserUseCase: UseCase {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute(_ input: Void = ()) async -> AppResult<User> {
        await repository.getCurrentUser()
    }
}

/// Checks whether valid access and refresh tokens are currently stored locally.
public struct IsUserLoggedInUseCase: Sendable {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute() async -> Bool {
        await repository.isUserLoggedIn()
    }
}

/// Clears all locally persisted authentication and registration tokens on sign-out.
public struct LogoutUseCase: Sendable {
    private let repository: any AuthRepository

    public init(repository: any AuthRepository) {
        self.repository = repository
    }

    public func execute() async {
        await repository.logout()
    }
}

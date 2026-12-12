import Foundation
import PostikDomain

/// Pair of active JWT credentials issued for an authenticated session.
public struct AuthSession: Sendable, Equatable, Codable {
    public let accessToken: String
    public let refreshToken: String

    public init(accessToken: String, refreshToken: String) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
    }
}

/// Result of verifying an OTP code: either logs an existing user in or starts registration for a new user.
public enum OtpVerificationOutcome: Sendable, Equatable {
    case existingUser(AuthSession)
    case newUser(registrationToken: String)
}

/// Type-safe navigation destinations shared across iOS and Android authentication flows.
public enum AppRoute: Sendable, Equatable, Codable, Hashable {
    case splash
    case login
    case otpVerification(phone: String, retryInSeconds: Int)
    case register
    case home
}

/// Domain repository contract coordinating remote authentication calls and local secure token persistence.
public protocol AuthRepository: Sendable {
    func sendOtp(phone: PhoneNumber) async -> AppResult<Int>
    func verifyOtp(phone: PhoneNumber, otp: OtpCode) async -> AppResult<OtpVerificationOutcome>
    func registerUser(name: String, email: String?) async -> AppResult<User>
    func refreshSession() async -> AppResult<AuthSession>
    func getCurrentUser() async -> AppResult<User>
    func isUserLoggedIn() async -> Bool
    func logout() async
}

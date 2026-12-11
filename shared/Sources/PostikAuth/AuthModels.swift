import Foundation
import PostikDomain

public struct AuthSession: Sendable, Equatable, Codable {
    public let accessToken: String
    public let refreshToken: String

    public init(accessToken: String, refreshToken: String) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
    }
}

public enum OtpVerificationOutcome: Sendable, Equatable {
    case existingUser(AuthSession)
    case newUser(registrationToken: String)
}

public enum AppRoute: Sendable, Equatable, Codable, Hashable {
    case splash
    case login
    case otpVerification(phone: String, retryInSeconds: Int)
    case register
    case home
}

public protocol AuthRepository: Sendable {
    func sendOtp(phone: PhoneNumber) async -> AppResult<Int>
    func verifyOtp(phone: PhoneNumber, otp: OtpCode) async -> AppResult<OtpVerificationOutcome>
    func registerUser(name: String, email: String?) async -> AppResult<User>
    func refreshSession() async -> AppResult<AuthSession>
    func getCurrentUser() async -> AppResult<User>
    func isUserLoggedIn() async -> Bool
    func logout() async
}

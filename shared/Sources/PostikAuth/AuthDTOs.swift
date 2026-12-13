import Foundation
import PostikDomain

/// JSON request payload sent to `POST /auth/otp/send`.
public struct SendOtpRequestDto: Sendable, Codable, Equatable {
    public let phone: String

    public init(phone: String) {
        self.phone = phone
    }
}

/// JSON response returned by `POST /auth/otp/send` with resend cooldown seconds.
public struct SendOtpResponseDto: Sendable, Codable, Equatable {
    public let message: String
    public let retryInSeconds: Int

    public init(message: String, retryInSeconds: Int) {
        self.message = message
        self.retryInSeconds = retryInSeconds
    }
}

/// JSON request payload sent to `POST /auth/otp/verify`.
public struct VerifyOtpRequestDto: Sendable, Codable, Equatable {
    public let phone: String
    public let otp: String

    public init(phone: String, otp: String) {
        self.phone = phone
        self.otp = otp
    }
}

/// JSON response from `POST /auth/otp/verify`, branching between existing login tokens and new-user registration token.
public struct VerifyOtpResponseDto: Sendable, Codable, Equatable {
    public let isNewUser: Bool
    public let registrationToken: String?
    public let accessToken: String?
    public let refreshToken: String?
    public let tokenType: String?

    public init(
        isNewUser: Bool,
        registrationToken: String? = nil,
        accessToken: String? = nil,
        refreshToken: String? = nil,
        tokenType: String? = "bearer"
    ) {
        self.isNewUser = isNewUser
        self.registrationToken = registrationToken
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.tokenType = tokenType
    }
}

/// JSON request payload sent to `POST /auth/register` to create a new user profile.
public struct RegisterRequestDto: Sendable, Codable, Equatable {
    public let name: String
    public let email: String?

    public init(name: String, email: String?) {
        self.name = name
        self.email = email
    }
}

/// JSON request payload sent to `POST /auth/refresh` to rotate tokens.
public struct TokenRefreshRequestDto: Sendable, Codable, Equatable {
    public let refreshToken: String

    public init(refreshToken: String) {
        self.refreshToken = refreshToken
    }
}

/// JSON response returned by `POST /auth/refresh` containing rotated access and refresh tokens.
public struct TokenRefreshResponseDto: Sendable, Codable, Equatable {
    public let accessToken: String
    public let refreshToken: String
    public let tokenType: String

    public init(accessToken: String, refreshToken: String, tokenType: String = "bearer") {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.tokenType = tokenType
    }
}

/// Wire DTO representing a user profile returned by the FastAPI backend.
public struct UserDto: Sendable, Codable, Equatable {
    public let id: String
    public let phone: String
    public let name: String
    public let email: String?
    public let isActive: Bool?
    public let createdAt: String

    public func toDomain() -> User {
        User(
            id: id,
            phone: phone,
            name: name,
            email: email,
            isActive: isActive ?? true,
            createdAt: createdAt
        )
    }
}

/// Full authentication response returned by `POST /auth/register` (tokens + created user).
public struct AuthResponseDto: Sendable, Codable, Equatable {
    public let accessToken: String
    public let refreshToken: String
    public let tokenType: String
    public let user: UserDto
}

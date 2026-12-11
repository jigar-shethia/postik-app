import Foundation
import PostikDomain

public struct SendOtpRequestDto: Sendable, Codable, Equatable {
    public let phone: String

    public init(phone: String) {
        self.phone = phone
    }
}

public struct SendOtpResponseDto: Sendable, Codable, Equatable {
    public let message: String
    public let retryInSeconds: Int

    public init(message: String, retryInSeconds: Int) {
        self.message = message
        self.retryInSeconds = retryInSeconds
    }
}

public struct VerifyOtpRequestDto: Sendable, Codable, Equatable {
    public let phone: String
    public let otp: String

    public init(phone: String, otp: String) {
        self.phone = phone
        self.otp = otp
    }
}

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

public struct RegisterRequestDto: Sendable, Codable, Equatable {
    public let name: String
    public let email: String?

    public init(name: String, email: String?) {
        self.name = name
        self.email = email
    }
}

public struct TokenRefreshRequestDto: Sendable, Codable, Equatable {
    public let refreshToken: String

    public init(refreshToken: String) {
        self.refreshToken = refreshToken
    }
}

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

public struct AuthResponseDto: Sendable, Codable, Equatable {
    public let accessToken: String
    public let refreshToken: String
    public let tokenType: String
    public let user: UserDto
}

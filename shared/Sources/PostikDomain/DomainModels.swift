import Foundation

/// Immutable domain model representing an authenticated Postik user.
public struct User: Sendable, Equatable, Codable, Identifiable {
    public let id: String
    public let phone: String
    public let name: String
    public let email: String?
    public let isActive: Bool
    public let createdAt: String

    public init(
        id: String,
        phone: String,
        name: String,
        email: String? = nil,
        isActive: Bool = true,
        createdAt: String
    ) {
        self.id = id
        self.phone = phone
        self.name = name
        self.email = email
        self.isActive = isActive
        self.createdAt = createdAt
    }
}

/// Immutable value object representing a phone number with country dialing code.
/// Enforces international E.164 format (`^\+[1-9]\d{7,14}$`).
public struct PhoneNumber: Sendable, Equatable, Codable {
    public let countryCode: String
    public let nationalNumber: String

    public init(countryCode: String, nationalNumber: String) {
        let trimmedCode = countryCode.trimmingCharacters(in: .whitespacesAndNewlines)
        self.countryCode = trimmedCode.hasPrefix("+") ? trimmedCode : "+\(trimmedCode)"
        self.nationalNumber = nationalNumber.filter(\.isNumber)
    }

    public var e164Formatted: String {
        "\(countryCode)\(nationalNumber)"
    }

    /// Validates against the backend E.164 regex `^\+[1-9]\d{7,14}$`.
    public var isValidE164: Bool {
        let formatted = e164Formatted
        guard formatted.hasPrefix("+") else { return false }
        let digits = formatted.dropFirst()
        guard let first = digits.first, first != "0" else { return false }
        return digits.count >= 8 && digits.count <= 15 && digits.allSatisfy(\.isNumber)
    }

    public var isValidBasic: Bool {
        isValidE164
    }
}

/// Immutable value object for 6-digit OTP verification codes.
public struct OtpCode: Sendable, Equatable, Codable {
    public let value: String

    public init(_ rawValue: String) {
        self.value = String(rawValue.filter(\.isNumber).prefix(6))
    }

    public var isValid: Bool {
        value.count == 6 && value.allSatisfy(\.isNumber)
    }
}

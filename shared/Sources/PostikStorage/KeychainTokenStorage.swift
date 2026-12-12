#if canImport(Security)
import Foundation
import Security

/// Apple Keychain-backed secure token storage for iOS and macOS.
public actor KeychainTokenStorage: SecureTokenStorage {
    private let service: String

    private enum Keys {
        static let accessToken = "postik.auth.access_token"
        static let refreshToken = "postik.auth.refresh_token"
        static let registrationToken = "postik.auth.registration_token"
    }

    public init(service: String = "com.postik.app.auth") {
        self.service = service
    }

    public func saveTokens(accessToken: String, refreshToken: String) async throws {
        try setString(accessToken, forKey: Keys.accessToken)
        try setString(refreshToken, forKey: Keys.refreshToken)
        deleteValue(forKey: Keys.registrationToken)
    }

    public func getAccessToken() async -> String? {
        getString(forKey: Keys.accessToken)
    }

    public func getRefreshToken() async -> String? {
        getString(forKey: Keys.refreshToken)
    }

    public func saveRegistrationToken(_ token: String) async throws {
        try setString(token, forKey: Keys.registrationToken)
    }

    public func getRegistrationToken() async -> String? {
        getString(forKey: Keys.registrationToken)
    }

    public func clearAllTokens() async throws {
        deleteValue(forKey: Keys.accessToken)
        deleteValue(forKey: Keys.refreshToken)
        deleteValue(forKey: Keys.registrationToken)
    }

    private func setString(_ value: String, forKey key: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)

        var insertQuery = query
        insertQuery[kSecValueData as String] = data
        insertQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(insertQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainStorageError.unhandledStatus(status)
        }
    }

    private func getString(forKey key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }
        return value
    }

    private func deleteValue(forKey key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// Errors returned when Apple Keychain operations fail.
public enum KeychainStorageError: Error, Sendable {
    case unhandledStatus(OSStatus)
}
#endif

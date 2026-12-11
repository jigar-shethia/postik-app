import Foundation

/// Synchronous platform storage delegate used to bridge Android Encrypted/Keystore storage into Swift.
public protocol TokenStorageBackend: Sendable {
    func saveTokens(accessToken: String, refreshToken: String)
    func getAccessToken() -> String?
    func getRefreshToken() -> String?
    func saveRegistrationToken(_ token: String)
    func getRegistrationToken() -> String?
    func clearAllTokens()
}

/// Actor wrapper around a synchronous `TokenStorageBackend`.
public actor BridgedTokenStorage: SecureTokenStorage {
    private let backend: any TokenStorageBackend

    public init(backend: any TokenStorageBackend) {
        self.backend = backend
    }

    public func saveTokens(accessToken: String, refreshToken: String) async throws {
        backend.saveTokens(accessToken: accessToken, refreshToken: refreshToken)
    }

    public func getAccessToken() async -> String? {
        backend.getAccessToken()
    }

    public func getRefreshToken() async -> String? {
        backend.getRefreshToken()
    }

    public func saveRegistrationToken(_ token: String) async throws {
        backend.saveRegistrationToken(token)
    }

    public func getRegistrationToken() async -> String? {
        backend.getRegistrationToken()
    }

    public func clearAllTokens() async throws {
        backend.clearAllTokens()
    }
}

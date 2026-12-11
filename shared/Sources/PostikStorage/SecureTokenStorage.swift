/// Cross-platform contract for persisting authentication and registration tokens.
public protocol SecureTokenStorage: Sendable {
    func saveTokens(accessToken: String, refreshToken: String) async throws
    func getAccessToken() async -> String?
    func getRefreshToken() async -> String?
    func saveRegistrationToken(_ token: String) async throws
    func getRegistrationToken() async -> String?
    func clearAllTokens() async throws
}

/// Thread-safe in-memory token store used as the base implementation and for unit tests.
public actor InMemoryTokenStorage: SecureTokenStorage {
    private var accessToken: String?
    private var refreshToken: String?
    private var registrationToken: String?

    public init() {}

    public func saveTokens(accessToken: String, refreshToken: String) async throws {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.registrationToken = nil
    }

    public func getAccessToken() async -> String? {
        accessToken
    }

    public func getRefreshToken() async -> String? {
        refreshToken
    }

    public func saveRegistrationToken(_ token: String) async throws {
        self.registrationToken = token
    }

    public func getRegistrationToken() async -> String? {
        registrationToken
    }

    public func clearAllTokens() async throws {
        accessToken = nil
        refreshToken = nil
        registrationToken = nil
    }
}

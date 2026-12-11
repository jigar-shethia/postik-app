import Foundation
import PostikDomain
import PostikStorage

/// Broadcaster for global session expiry events when token refresh fails.
public actor SessionEventBus {
    private var continuations: [UUID: AsyncStream<Void>.Continuation] = [:]

    public init() {}

    public func sessionExpiredStream() -> AsyncStream<Void> {
        let id = UUID()
        return AsyncStream { continuation in
            continuation.onTermination = { [weak self] _ in
                Task {
                    await self?.removeContinuation(id: id)
                }
            }
            continuations[id] = continuation
        }
    }

    public func emitSessionExpired() {
        for continuation in continuations.values {
            continuation.yield(())
        }
    }

    private func removeContinuation(id: UUID) {
        continuations.removeValue(forKey: id)
    }
}

/// Actor-based HTTP client decorator that injects Bearer tokens, performs single-flight 401 refresh rotation,
/// and clears storage + emits a global session-expired event when refresh fails.
public actor AuthenticatedHTTPClient: HTTPClient {
    private struct RefreshPayload: Encodable, Sendable {
        let refreshToken: String
    }

    private struct RefreshTokensResponse: Decodable, Sendable {
        let accessToken: String
        let refreshToken: String
    }

    private let baseClient: any HTTPClient
    private let tokenStorage: any SecureTokenStorage
    private let refreshPath: String
    private let sessionEventBus: SessionEventBus

    private var inFlightRefreshTask: Task<AppResult<String>, Never>?

    public init(
        baseClient: any HTTPClient,
        tokenStorage: any SecureTokenStorage,
        refreshPath: String = "/auth/refresh",
        sessionEventBus: SessionEventBus = SessionEventBus()
    ) {
        self.baseClient = baseClient
        self.tokenStorage = tokenStorage
        self.refreshPath = refreshPath
        self.sessionEventBus = sessionEventBus
    }

    public func sessionExpiredStream() async -> AsyncStream<Void> {
        await sessionEventBus.sessionExpiredStream()
    }

    public func send(_ request: APIRequest) async -> AppResult<HTTPResponse> {
        let authorizedRequest: APIRequest
        switch request.authRequirement {
        case .none:
            authorizedRequest = request
        case .registrationToken:
            guard let regToken = await tokenStorage.getRegistrationToken(), !regToken.isEmpty else {
                return .failure(.unauthorized(message: "Registration session missing or expired."))
            }
            authorizedRequest = request.withBearerToken(regToken)
        case .accessToken:
            guard let accessToken = await tokenStorage.getAccessToken(), !accessToken.isEmpty else {
                return .failure(.unauthorized(message: "Session expired. Please log in again."))
            }
            authorizedRequest = request.withBearerToken(accessToken)
        }

        let initialResult = await baseClient.send(authorizedRequest)

        guard case .failure(.unauthorized) = initialResult,
              request.authRequirement == .accessToken else {
            return initialResult
        }

        // Single-flight refresh token rotation on 401 Unauthorized
        let refreshResult = await refreshAccessTokenSingleFlight()
        switch refreshResult {
        case .success(let newAccessToken):
            return await baseClient.send(request.withBearerToken(newAccessToken))
        case .failure(let error):
            return .failure(error)
        }
    }

    private func refreshAccessTokenSingleFlight() async -> AppResult<String> {
        if let existingTask = inFlightRefreshTask {
            return await existingTask.value
        }

        let task = Task<AppResult<String>, Never> {
            await performRefresh()
        }
        inFlightRefreshTask = task
        let result = await task.value
        inFlightRefreshTask = nil
        return result
    }

    private func performRefresh() async -> AppResult<String> {
        guard let refreshToken = await tokenStorage.getRefreshToken(), !refreshToken.isEmpty else {
            try? await tokenStorage.clearAllTokens()
            await sessionEventBus.emitSessionExpired()
            return .failure(.unauthorized(message: "Session expired. Please log in again."))
        }

        let response: AppResult<RefreshTokensResponse> = await baseClient.sendJSON(
            path: refreshPath,
            method: .post,
            payload: RefreshPayload(refreshToken: refreshToken),
            authRequirement: .none,
            as: RefreshTokensResponse.self
        )

        switch response {
        case .success(let tokens):
            do {
                try await tokenStorage.saveTokens(
                    accessToken: tokens.accessToken,
                    refreshToken: tokens.refreshToken
                )
                return .success(tokens.accessToken)
            } catch {
                return .failure(.unknown(message: "Failed to persist refreshed session."))
            }
        case .failure(let error):
            try? await tokenStorage.clearAllTokens()
            await sessionEventBus.emitSessionExpired()
            return .failure(error)
        }
    }
}

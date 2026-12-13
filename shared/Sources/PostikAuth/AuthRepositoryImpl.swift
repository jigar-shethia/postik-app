import Foundation
import PostikDomain
import PostikStorage

/// Coordinates `AuthRemoteDataSource` network requests and `SecureTokenStorage` persistence, mapping DTOs to domain models.
public final class AuthRepositoryImpl: AuthRepository {
    private let remoteDataSource: any AuthRemoteDataSource
    private let tokenStorage: any SecureTokenStorage

    public init(
        remoteDataSource: any AuthRemoteDataSource,
        tokenStorage: any SecureTokenStorage
    ) {
        self.remoteDataSource = remoteDataSource
        self.tokenStorage = tokenStorage
    }

    public func sendOtp(phone: PhoneNumber) async -> AppResult<Int> {
        let result = await remoteDataSource.sendOtp(phone: phone.e164Formatted)
        switch result {
        case .success(let response):
            return .success(response.retryInSeconds)
        case .failure(let error):
            return .failure(error)
        }
    }

    public func verifyOtp(phone: PhoneNumber, otp: OtpCode) async -> AppResult<OtpVerificationOutcome> {
        let result = await remoteDataSource.verifyOtp(phone: phone.e164Formatted, otp: otp.value)
        switch result {
        case .success(let response):
            if response.isNewUser {
                guard let registrationToken = response.registrationToken, !registrationToken.isEmpty else {
                    return .failure(.unknown(message: "Missing registration token from server."))
                }
                do {
                    try await tokenStorage.saveRegistrationToken(registrationToken)
                    return .success(.newUser(registrationToken: registrationToken))
                } catch {
                    return .failure(.unknown(message: "Failed to persist registration token."))
                }
            } else {
                guard let accessToken = response.accessToken,
                      let refreshToken = response.refreshToken,
                      !accessToken.isEmpty,
                      !refreshToken.isEmpty else {
                    return .failure(.unknown(message: "Missing authentication tokens from server."))
                }
                do {
                    try await tokenStorage.saveTokens(accessToken: accessToken, refreshToken: refreshToken)
                    return .success(.existingUser(AuthSession(accessToken: accessToken, refreshToken: refreshToken)))
                } catch {
                    return .failure(.unknown(message: "Failed to persist session tokens."))
                }
            }
        case .failure(let error):
            return .failure(error)
        }
    }

    public func registerUser(name: String, email: String?) async -> AppResult<User> {
        let result = await remoteDataSource.register(name: name, email: email)
        switch result {
        case .success(let response):
            do {
                try await tokenStorage.saveTokens(
                    accessToken: response.accessToken,
                    refreshToken: response.refreshToken
                )
                return .success(response.user.toDomain())
            } catch {
                return .failure(.unknown(message: "Failed to persist registered session tokens."))
            }
        case .failure(let error):
            return .failure(error)
        }
    }

    public func refreshSession() async -> AppResult<AuthSession> {
        guard let storedRefresh = await tokenStorage.getRefreshToken(), !storedRefresh.isEmpty else {
            return .failure(.unauthorized(message: "No refresh token available."))
        }

        let result = await remoteDataSource.refreshTokens(refreshToken: storedRefresh)
        switch result {
        case .success(let response):
            do {
                try await tokenStorage.saveTokens(
                    accessToken: response.accessToken,
                    refreshToken: response.refreshToken
                )
                return .success(AuthSession(accessToken: response.accessToken, refreshToken: response.refreshToken))
            } catch {
                return .failure(.unknown(message: "Failed to persist refreshed tokens."))
            }
        case .failure(let error):
            if case .unauthorized = error {
                try? await tokenStorage.clearAllTokens()
            }
            return .failure(error)
        }
    }

    public func getCurrentUser() async -> AppResult<User> {
        let result = await remoteDataSource.getCurrentUser()
        switch result {
        case .success(let dto):
            return .success(dto.toDomain())
        case .failure(let error):
            return .failure(error)
        }
    }

    public func isUserLoggedIn() async -> Bool {
        guard let access = await tokenStorage.getAccessToken(), !access.isEmpty,
              let refresh = await tokenStorage.getRefreshToken(), !refresh.isEmpty else {
            return false
        }
        return true
    }

    public func logout() async {
        try? await tokenStorage.clearAllTokens()
    }
}

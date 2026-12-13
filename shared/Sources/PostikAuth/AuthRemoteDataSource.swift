import Foundation
import PostikDomain
import PostikNetwork

/// Remote data-source contract defining all HTTP calls to `/api/v1/auth/*` endpoints.
public protocol AuthRemoteDataSource: Sendable {
    func sendOtp(phone: String) async -> AppResult<SendOtpResponseDto>
    func verifyOtp(phone: String, otp: String) async -> AppResult<VerifyOtpResponseDto>
    func register(name: String, email: String?) async -> AppResult<AuthResponseDto>
    func refreshTokens(refreshToken: String) async -> AppResult<TokenRefreshResponseDto>
    func getCurrentUser() async -> AppResult<UserDto>
}

/// Default `HTTPClient`-backed implementation of `AuthRemoteDataSource`.
public final class DefaultAuthRemoteDataSource: AuthRemoteDataSource {
    private let httpClient: any HTTPClient
    private let deviceId: String?

    public init(httpClient: any HTTPClient, deviceId: String? = nil) {
        self.httpClient = httpClient
        self.deviceId = deviceId
    }

    public func sendOtp(phone: String) async -> AppResult<SendOtpResponseDto> {
        await httpClient.sendJSON(
            path: AuthFeatureConstants.Endpoints.sendOtp,
            method: .post,
            payload: SendOtpRequestDto(phone: phone),
            authRequirement: .none,
            as: SendOtpResponseDto.self
        )
    }

    public func verifyOtp(phone: String, otp: String) async -> AppResult<VerifyOtpResponseDto> {
        await httpClient.sendJSON(
            path: AuthFeatureConstants.Endpoints.verifyOtp,
            method: .post,
            payload: VerifyOtpRequestDto(phone: phone, otp: otp),
            headers: deviceHeaders(),
            authRequirement: .none,
            as: VerifyOtpResponseDto.self
        )
    }

    public func register(name: String, email: String?) async -> AppResult<AuthResponseDto> {
        await httpClient.sendJSON(
            path: AuthFeatureConstants.Endpoints.register,
            method: .post,
            payload: RegisterRequestDto(name: name, email: email),
            headers: deviceHeaders(),
            authRequirement: .registrationToken,
            as: AuthResponseDto.self
        )
    }

    public func refreshTokens(refreshToken: String) async -> AppResult<TokenRefreshResponseDto> {
        await httpClient.sendJSON(
            path: AuthFeatureConstants.Endpoints.refresh,
            method: .post,
            payload: TokenRefreshRequestDto(refreshToken: refreshToken),
            authRequirement: .none,
            as: TokenRefreshResponseDto.self
        )
    }

    public func getCurrentUser() async -> AppResult<UserDto> {
        await httpClient.sendDecodable(
            APIRequest(
                path: AuthFeatureConstants.Endpoints.currentUser,
                method: .get,
                authRequirement: .accessToken
            ),
            as: UserDto.self
        )
    }

    private func deviceHeaders() -> [String: String] {
        guard let deviceId, !deviceId.isEmpty else { return [:] }
        return ["X-Device-Id": deviceId]
    }
}

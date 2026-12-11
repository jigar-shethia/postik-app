@_exported import PostikDomain
@_exported import PostikDesignSystem
@_exported import PostikStorage
@_exported import PostikNetwork
@_exported import PostikAuth

import Foundation

/// Shared entry point verifying Swift 6.3 compilation and runtime wiring on iOS and Android.
public struct Greeting: Sendable {
    public init() {}

    public func message() -> String {
        #if os(Android)
        return "Hello from Postik (Swift 6.3 on Android)"
        #elseif os(iOS)
        return "Hello from Postik (Swift 6.3 on iOS)"
        #else
        return "Hello from Postik (Swift 6.3)"
        #endif
    }

    public func runtimeSummary() -> String {
        "Swift 6.3 Shared Core • Primary \(PostikColors.primary.hex) • Timeout \(Int(NetworkConstants.defaultTimeoutSeconds))s"
    }
}

/// Composition root wiring networking, secure token storage, repositories, use cases, and auth stores.
public final class PostikContainer: Sendable {
    public let tokenStorage: any SecureTokenStorage
    public let authenticatedHTTPClient: AuthenticatedHTTPClient
    public let authRepository: any AuthRepository

    public let sendOtpUseCase: SendOtpUseCase
    public let verifyOtpUseCase: VerifyOtpUseCase
    public let registerUserUseCase: RegisterUserUseCase
    public let refreshTokenUseCase: RefreshTokenUseCase
    public let getCurrentUserUseCase: GetCurrentUserUseCase
    public let isUserLoggedInUseCase: IsUserLoggedInUseCase
    public let logoutUseCase: LogoutUseCase

    public init(
        baseURLString: String,
        tokenStorage: any SecureTokenStorage,
        deviceId: String? = nil,
        enableDebugLogging: Bool = false
    ) {
        self.tokenStorage = tokenStorage

        let rawClient = URLSessionHTTPClient(
            baseURLString: baseURLString,
            timeoutSeconds: NetworkConstants.defaultTimeoutSeconds,
            enableDebugLogging: enableDebugLogging
        )
        let authenticatedClient = AuthenticatedHTTPClient(
            baseClient: rawClient,
            tokenStorage: tokenStorage,
            refreshPath: AuthFeatureConstants.Endpoints.refresh
        )
        self.authenticatedHTTPClient = authenticatedClient

        let remoteDataSource = DefaultAuthRemoteDataSource(
            httpClient: authenticatedClient,
            deviceId: deviceId
        )
        let repository = AuthRepositoryImpl(
            remoteDataSource: remoteDataSource,
            tokenStorage: tokenStorage
        )
        self.authRepository = repository

        self.sendOtpUseCase = SendOtpUseCase(repository: repository)
        self.verifyOtpUseCase = VerifyOtpUseCase(repository: repository)
        self.registerUserUseCase = RegisterUserUseCase(repository: repository)
        self.refreshTokenUseCase = RefreshTokenUseCase(repository: repository)
        self.getCurrentUserUseCase = GetCurrentUserUseCase(repository: repository)
        self.isUserLoggedInUseCase = IsUserLoggedInUseCase(repository: repository)
        self.logoutUseCase = LogoutUseCase(repository: repository)
    }

    public func sessionExpiredStream() async -> AsyncStream<Void> {
        await authenticatedHTTPClient.sessionExpiredStream()
    }

    public func determineInitialRoute() async -> AppRoute {
        await isUserLoggedInUseCase.execute() ? .home : .login
    }

    public func makeLoginStore() -> LoginStore {
        LoginStore(sendOtpUseCase: sendOtpUseCase)
    }

    public func makeOtpStore(phone: String, retryInSeconds: Int) -> OtpStore {
        OtpStore(
            phone: phone,
            retryInSeconds: retryInSeconds,
            sendOtpUseCase: sendOtpUseCase,
            verifyOtpUseCase: verifyOtpUseCase
        )
    }

    public func makeRegisterStore() -> RegisterStore {
        RegisterStore(registerUserUseCase: registerUserUseCase)
    }
}

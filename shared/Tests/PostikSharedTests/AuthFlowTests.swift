import Foundation
import Testing
@testable import PostikShared

actor MockHTTPClient: HTTPClient {
    private var handlers: [@Sendable (APIRequest) async -> AppResult<HTTPResponse>] = []
    private(set) var recordedRequests: [APIRequest] = []

    func enqueue(_ handler: @escaping @Sendable (APIRequest) async -> AppResult<HTTPResponse>) {
        handlers.append(handler)
    }

    func send(_ request: APIRequest) async -> AppResult<HTTPResponse> {
        recordedRequests.append(request)
        if !handlers.isEmpty {
            let next = handlers.removeFirst()
            return await next(request)
        }
        return .failure(.unknown(message: "No mock response queued for \(request.path)"))
    }

    func requests() -> [APIRequest] {
        recordedRequests
    }
}

final class InMemoryBackend: TokenStorageBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var access: String?
    private var refresh: String?
    private var registration: String?

    func saveTokens(accessToken: String, refreshToken: String) {
        lock.withLock {
            access = accessToken
            refresh = refreshToken
            registration = nil
        }
    }

    func getAccessToken() -> String? { lock.withLock { access } }
    func getRefreshToken() -> String? { lock.withLock { refresh } }
    func saveRegistrationToken(_ token: String) { lock.withLock { registration = token } }
    func getRegistrationToken() -> String? { lock.withLock { registration } }
    func clearAllTokens() {
        lock.withLock {
            access = nil
            refresh = nil
            registration = nil
        }
    }
}

@Test("BackendErrorParser handles FastAPI dict, string, and 422 validation errors")
func backendErrorParsing() {
    let cooldownJSON = Data(#"{"detail":{"code":"COOLDOWN_ACTIVE","message":"Wait before retry","retry_in_seconds":42}}"#.utf8)
    let rateLimited = BackendErrorParser.parse(statusCode: 429, data: cooldownJSON)
    #expect(rateLimited == .rateLimited(retryInSeconds: 42, message: "Wait before retry"))

    let invalidOtpJSON = Data(#"{"detail":{"code":"INVALID_OTP","message":"Incorrect code"}}"#.utf8)
    let badRequest = BackendErrorParser.parse(statusCode: 400, data: invalidOtpJSON)
    #expect(badRequest == .network(.http(statusCode: 400, code: "INVALID_OTP", message: "Incorrect code")))

    let validationJSON = Data(#"{"detail":[{"loc":["body","phone"],"msg":"String should match pattern"}]}"#.utf8)
    let validationError = BackendErrorParser.parse(statusCode: 422, data: validationJSON)
    #expect(validationError == .validation(message: "String should match pattern"))
}

@Test("AuthRepository persists access & refresh tokens for existing user and registration token for new user")
func authRepositoryVerifyAndPersist() async throws {
    let storage = InMemoryTokenStorage()
    let mockHTTP = MockHTTPClient()
    let remote = DefaultAuthRemoteDataSource(httpClient: mockHTTP, deviceId: "iPhone16")
    let repo = AuthRepositoryImpl(remoteDataSource: remote, tokenStorage: storage)

    await mockHTTP.enqueue { _ in
        let json = #"{"is_new_user":false,"access_token":"acc-1","refresh_token":"ref-1","token_type":"bearer"}"#
        return .success(HTTPResponse(statusCode: 200, data: Data(json.utf8)))
    }

    let phone = PhoneNumber(countryCode: "+1", nationalNumber: "4155552671")
    let existingResult = await repo.verifyOtp(phone: phone, otp: OtpCode("123456"))
    #expect(existingResult.value == .existingUser(AuthSession(accessToken: "acc-1", refreshToken: "ref-1")))
    #expect(await storage.getAccessToken() == "acc-1")
    #expect(await storage.getRefreshToken() == "ref-1")
    #expect(await repo.isUserLoggedIn() == true)

    await mockHTTP.enqueue { _ in
        let json = #"{"is_new_user":true,"registration_token":"reg-xyz"}"#
        return .success(HTTPResponse(statusCode: 200, data: Data(json.utf8)))
    }

    let newResult = await repo.verifyOtp(phone: phone, otp: OtpCode("654321"))
    #expect(newResult.value == .newUser(registrationToken: "reg-xyz"))
    #expect(await storage.getRegistrationToken() == "reg-xyz")
}

@Test("AuthenticatedHTTPClient performs single-flight 401 token refresh and retries")
func authenticatedClientSingleFlightRefresh() async throws {
    let storage = InMemoryTokenStorage()
    try await storage.saveTokens(accessToken: "expired-access", refreshToken: "valid-refresh")

    let mockHTTP = MockHTTPClient()
    let authClient = AuthenticatedHTTPClient(baseClient: mockHTTP, tokenStorage: storage)

    await mockHTTP.enqueue { req in
        #expect(req.headers["Authorization"] == "Bearer expired-access")
        return .failure(.unauthorized(message: "Expired"))
    }
    await mockHTTP.enqueue { req in
        #expect(req.headers["Authorization"] == "Bearer expired-access")
        return .failure(.unauthorized(message: "Expired"))
    }
    await mockHTTP.enqueue { req in
        #expect(req.path == "/auth/refresh")
        let json = #"{"access_token":"fresh-access","refresh_token":"fresh-refresh","token_type":"bearer"}"#
        return .success(HTTPResponse(statusCode: 200, data: Data(json.utf8)))
    }
    await mockHTTP.enqueue { req in
        #expect(req.headers["Authorization"] == "Bearer fresh-access")
        return .success(HTTPResponse(statusCode: 200, data: Data(#"{"ok":true}"#.utf8)))
    }
    await mockHTTP.enqueue { req in
        #expect(req.headers["Authorization"] == "Bearer fresh-access")
        return .success(HTTPResponse(statusCode: 200, data: Data(#"{"ok":true}"#.utf8)))
    }

    async let r1 = authClient.send(APIRequest(path: "/auth/me", method: .get, authRequirement: .accessToken))
    async let r2 = authClient.send(APIRequest(path: "/auth/me", method: .get, authRequirement: .accessToken))

    let results = await [r1, r2]
    #expect(results[0].value?.statusCode == 200)
    #expect(results[1].value?.statusCode == 200)
    #expect(await storage.getAccessToken() == "fresh-access")
    #expect(await storage.getRefreshToken() == "fresh-refresh")

    let refreshCount = await mockHTTP.requests().filter { $0.path == "/auth/refresh" }.count
    #expect(refreshCount == 1)
}

@Test("AuthenticatedHTTPClient clears storage and emits sessionExpired when refresh fails")
func authenticatedClientRefreshFailureEmitsSessionExpired() async throws {
    let storage = InMemoryTokenStorage()
    try await storage.saveTokens(accessToken: "expired", refreshToken: "revoked")

    let mockHTTP = MockHTTPClient()
    let authClient = AuthenticatedHTTPClient(baseClient: mockHTTP, tokenStorage: storage)
    let stream = await authClient.sessionExpiredStream()

    await mockHTTP.enqueue { _ in .failure(.unauthorized(message: "Expired")) }
    await mockHTTP.enqueue { _ in .failure(.unauthorized(message: "Token revoked")) }

    let result = await authClient.send(APIRequest(path: "/auth/me", method: .get, authRequirement: .accessToken))
    #expect(result.error == .unauthorized(message: "Token revoked"))
    #expect(await storage.getAccessToken() == nil)
    #expect(await storage.getRefreshToken() == nil)

    var iterator = stream.makeAsyncIterator()
    let expiredEvent: Void? = await iterator.next()
    #expect(expiredEvent != nil)
}

@Test("LoginStore validates phone and navigates to OTP on success")
func loginStoreFlow() async {
    let storage = InMemoryTokenStorage()
    let mockHTTP = MockHTTPClient()
    let repo = AuthRepositoryImpl(remoteDataSource: DefaultAuthRemoteDataSource(httpClient: mockHTTP), tokenStorage: storage)
    let store = LoginStore(sendOtpUseCase: SendOtpUseCase(repository: repo))

    _ = await store.dispatch(.countrySelected("+1"))
    let invalidAttempt = await store.dispatch(.continueClicked)
    #expect(invalidAttempt.effects == [.showError("Please enter a valid mobile number.")])

    let typed = await store.dispatch(.phoneChanged("4155552671"))
    #expect(typed.state.isContinueEnabled == true)

    await mockHTTP.enqueue { _ in
        let json = #"{"message":"OTP sent","retry_in_seconds":60}"#
        return .success(HTTPResponse(statusCode: 200, data: Data(json.utf8)))
    }

    let success = await store.dispatch(.continueClicked)
    #expect(success.state.isLoading == false)
    #expect(success.effects == [.navigateToOtp(phone: "+14155552671", retryInSeconds: 60)])
}

@Test("OtpStore auto-submits on 6th digit, handles backspace, ticks timer, and branches")
func otpStoreFlowAndBranching() async {
    let storage = InMemoryTokenStorage()
    let mockHTTP = MockHTTPClient()
    let repo = AuthRepositoryImpl(remoteDataSource: DefaultAuthRemoteDataSource(httpClient: mockHTTP), tokenStorage: storage)
    let store = OtpStore(
        phone: "+14155552671",
        retryInSeconds: 2,
        sendOtpUseCase: SendOtpUseCase(repository: repo),
        verifyOtpUseCase: VerifyOtpUseCase(repository: repo)
    )

    _ = await store.dispatch(.digitPressed("1"))
    _ = await store.dispatch(.digitPressed("2"))
    let afterBackspace = await store.dispatch(.backspacePressed)
    #expect(afterBackspace.state.otpCode == "1")
    #expect(afterBackspace.state.activeIndex == 1)

    let ticked1 = await store.tickTimer()
    #expect(ticked1.remainingSeconds == 1)
    #expect(ticked1.isResendEnabled == false)
    let ticked2 = await store.tickTimer()
    #expect(ticked2.remainingSeconds == 0)
    #expect(ticked2.isResendEnabled == true)

    await mockHTTP.enqueue { _ in
        let json = #"{"is_new_user":true,"registration_token":"reg-123"}"#
        return .success(HTTPResponse(statusCode: 200, data: Data(json.utf8)))
    }

    _ = await store.dispatch(.digitPressed("2"))
    _ = await store.dispatch(.digitPressed("3"))
    _ = await store.dispatch(.digitPressed("4"))
    _ = await store.dispatch(.digitPressed("5"))
    let verified = await store.dispatch(.digitPressed("6"))
    #expect(verified.effects == [.navigateToRegister])
}

@Test("RegisterStore validates input and emits navigateToHome on registration success")
func registerStoreFlow() async throws {
    let storage = InMemoryTokenStorage()
    try await storage.saveRegistrationToken("reg-token")
    let mockHTTP = MockHTTPClient()
    let authClient = AuthenticatedHTTPClient(baseClient: mockHTTP, tokenStorage: storage)
    let repo = AuthRepositoryImpl(remoteDataSource: DefaultAuthRemoteDataSource(httpClient: authClient), tokenStorage: storage)
    let store = RegisterStore(registerUserUseCase: RegisterUserUseCase(repository: repo))

    let nameState = await store.dispatch(.nameChanged("Jane Doe"))
    #expect(nameState.state.isSubmitEnabled == true)

    await mockHTTP.enqueue { req in
        #expect(req.headers["Authorization"] == "Bearer reg-token")
        let json = #"{"access_token":"final-acc","refresh_token":"final-ref","token_type":"bearer","user":{"id":"u-1","phone":"+14155552671","name":"Jane Doe","email":null,"is_active":true,"created_at":"2026-12-09T00:00:00Z"}}"#
        return .success(HTTPResponse(statusCode: 201, data: Data(json.utf8)))
    }

    let submitted = await store.dispatch(.submitClicked)
    #expect(submitted.effects.count == 1)
    if case .navigateToHome(let user) = submitted.effects.first {
        #expect(user.name == "Jane Doe")
    } else {
        Issue.record("Expected navigateToHome effect")
    }
    #expect(await storage.getAccessToken() == "final-acc")
    #expect(await storage.getRegistrationToken() == nil)
}

@Test("JNI JSON event decoding matches Kotlin PostikSwiftBridge payloads")
func jniEventJsonDecodingCompatibility() throws {
    let decoder = JSONDecoder()
    let loginEvent = try decoder.decode(LoginEvent.self, from: Data(#"{"phoneChanged":{"_0":"4155552671"}}"#.utf8))
    #expect(loginEvent == .phoneChanged("4155552671"))

    let continueEvent = try decoder.decode(LoginEvent.self, from: Data(#"{"continueClicked":{}}"#.utf8))
    #expect(continueEvent == .continueClicked)

    let otpDigitEvent = try decoder.decode(OtpEvent.self, from: Data(#"{"digitPressed":{"_0":"7"}}"#.utf8))
    #expect(otpDigitEvent == .digitPressed("7"))

    let registerSubmit = try decoder.decode(RegisterEvent.self, from: Data(#"{"submitClicked":{}}"#.utf8))
    #expect(registerSubmit == .submitClicked)
}

@Test("BridgedTokenStorage delegates synchronously to backend")
func bridgedStorageDelegation() async throws {
    let backend = InMemoryBackend()
    let bridged = BridgedTokenStorage(backend: backend)
    try await bridged.saveRegistrationToken("reg-1")
    #expect(await bridged.getRegistrationToken() == "reg-1")

    try await bridged.saveTokens(accessToken: "a1", refreshToken: "r1")
    #expect(await bridged.getAccessToken() == "a1")
    #expect(await bridged.getRefreshToken() == "r1")
    #expect(await bridged.getRegistrationToken() == nil)
}

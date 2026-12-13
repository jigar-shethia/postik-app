import Foundation
import PostikShared

#if os(Android)
import CPostikJNI
import Dispatch

/// Bridges Swift `TokenStorageBackend` calls back into Android's `PostikStorageCallback` over JNI.
private struct AndroidTokenStorageBackend: TokenStorageBackend {
    func saveTokens(accessToken: String, refreshToken: String) {
        accessToken.withCString { accessPtr in
            refreshToken.withCString { refreshPtr in
                postik_jni_storage_save_tokens(accessPtr, refreshPtr)
            }
        }
    }

    func getAccessToken() -> String? {
        guard let cStr = postik_jni_storage_get_access_token() else { return nil }
        defer { postik_jni_free_cstr(cStr) }
        return String(cString: cStr)
    }

    func getRefreshToken() -> String? {
        guard let cStr = postik_jni_storage_get_refresh_token() else { return nil }
        defer { postik_jni_free_cstr(cStr) }
        return String(cString: cStr)
    }

    func saveRegistrationToken(_ token: String) {
        token.withCString { ptr in
            postik_jni_storage_save_registration_token(ptr)
        }
    }

    func getRegistrationToken() -> String? {
        guard let cStr = postik_jni_storage_get_registration_token() else { return nil }
        defer { postik_jni_free_cstr(cStr) }
        return String(cString: cStr)
    }

    func clearAllTokens() {
        postik_jni_storage_clear_all()
    }
}

/// Thread-safe holder used by `runBlocking` to pass async Task results across `DispatchSemaphore`.
private final class Box<T>: @unchecked Sendable {
    var value: T?
}

/// Bridges Swift `async` store/use-case calls onto synchronous JNI calls (invoked by Kotlin on `Dispatchers.IO`).
private func runBlocking<T: Sendable>(_ operation: @escaping @Sendable () async -> T) -> T {
    let semaphore = DispatchSemaphore(value: 0)
    let box = Box<T>()
    Task.detached {
        box.value = await operation()
        semaphore.signal()
    }
    semaphore.wait()
    return box.value!
}

/// Holds the active `PostikContainer` and UDF stores (`LoginStore`, `OtpStore` sessions, `RegisterStore`) for Android JNI calls.
private actor BridgeSessionRegistry {
    static let shared = BridgeSessionRegistry()

    private var container: PostikContainer?
    private var loginStore: LoginStore?
    private var otpStores: [String: OtpStore] = [:]
    private var registerStore: RegisterStore?
    private var sessionObserverTask: Task<Void, Never>?

    func initialize(baseURLString: String, deviceId: String?, enableDebugLogging: Bool) async {
        sessionObserverTask?.cancel()
        otpStores.removeAll()

        let storage = BridgedTokenStorage(backend: AndroidTokenStorageBackend())
        let created = PostikContainer(
            baseURLString: baseURLString,
            tokenStorage: storage,
            deviceId: deviceId,
            enableDebugLogging: enableDebugLogging
        )
        self.container = created
        self.loginStore = created.makeLoginStore()
        self.registerStore = created.makeRegisterStore()

        let stream = await created.sessionExpiredStream()
        sessionObserverTask = Task {
            for await _ in stream {
                postik_jni_notify_session_expired()
            }
        }
    }

    func requireContainer() -> PostikContainer {
        if let container { return container }
        let storage = BridgedTokenStorage(backend: AndroidTokenStorageBackend())
        let fallback = PostikContainer(
            baseURLString: NetworkConstants.Environment.androidEmulatorLocal.baseURLString,
            tokenStorage: storage
        )
        self.container = fallback
        return fallback
    }

    func resetLoginStore() -> LoginStore {
        let store = requireContainer().makeLoginStore()
        loginStore = store
        return store
    }

    func currentLoginStore() -> LoginStore {
        if let loginStore { return loginStore }
        return resetLoginStore()
    }

    func createOtpStore(phone: String, retryInSeconds: Int) -> (sessionId: String, store: OtpStore) {
        let id = UUID().uuidString
        let store = requireContainer().makeOtpStore(phone: phone, retryInSeconds: retryInSeconds)
        otpStores[id] = store
        return (id, store)
    }

    func otpStore(for id: String) -> OtpStore? {
        otpStores[id]
    }

    func disposeOtpStore(id: String) {
        otpStores.removeValue(forKey: id)
    }

    func resetRegisterStore() -> RegisterStore {
        let store = requireContainer().makeRegisterStore()
        registerStore = store
        return store
    }

    func currentRegisterStore() -> RegisterStore {
        if let registerStore { return registerStore }
        return resetRegisterStore()
    }
}

/// JSON response returned to Android when starting an OTP verification session.
private struct OtpStartResponse: Codable, Sendable {
    let sessionId: String
    let state: OtpState
}

/// JSON response returned to Android when fetching the current user profile.
private struct UserFetchResponse: Codable, Sendable {
    let user: User?
    let errorMessage: String?
}

private func readJavaString(env: UnsafeMutablePointer<JNIEnv?>, jStr: jstring?) -> String? {
    guard let jStr, let cStr = postik_jni_get_string_utf(env, jStr) else { return nil }
    defer { postik_jni_release_string_utf(env, jStr, cStr) }
    return String(cString: cStr)
}

private func makeJavaString(env: UnsafeMutablePointer<JNIEnv?>, _ value: String) -> jstring? {
    value.withCString { cStr in
        postik_jni_new_string_utf(env, cStr)
    }
}

private func encodeJSON<T: Encodable>(_ value: T) -> String {
    let encoder = JSONEncoder()
    guard let data = try? encoder.encode(value),
          let str = String(data: data, encoding: .utf8) else {
        return "{}"
    }
    return str
}

// MARK: - JNI Exports

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeGreeting")
public func postikNativeGreeting(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    makeJavaString(env: env, Greeting().message())
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeRuntimeSummary")
public func postikNativeRuntimeSummary(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    makeJavaString(env: env, Greeting().runtimeSummary())
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativePrimaryColorArgb")
public func postikNativePrimaryColorArgb(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jlong {
    jlong(PostikColors.primary.argb)
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeDesignTokensJson")
public func postikNativeDesignTokensJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    makeJavaString(env: env, encodeJSON(PostikDesignTokensSnapshot.current))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeInitialize")
public func postikNativeInitialize(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jBaseUrl: jstring?,
    jDeviceId: jstring?,
    callback: jobject?,
    debugLogging: jboolean
) {
    postik_jni_register_callback(env, callback)
    let baseUrl = readJavaString(env: env, jStr: jBaseUrl) ?? NetworkConstants.Environment.androidEmulatorLocal.baseURLString
    let deviceId = readJavaString(env: env, jStr: jDeviceId)
    let isDebug = debugLogging != 0

    runBlocking {
        await BridgeSessionRegistry.shared.initialize(
            baseURLString: baseUrl,
            deviceId: deviceId,
            enableDebugLogging: isDebug
        )
    }
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeDetermineInitialRoute")
public func postikNativeDetermineInitialRoute(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    let route = runBlocking {
        let container = await BridgeSessionRegistry.shared.requireContainer()
        return await container.determineInitialRoute()
    }
    let routeName = (route == .home) ? "home" : "login"
    return makeJavaString(env: env, routeName)
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeLogout")
public func postikNativeLogout(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) {
    runBlocking {
        let container = await BridgeSessionRegistry.shared.requireContainer()
        await container.logoutUseCase.execute()
    }
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeGetCurrentUserJson")
public func postikNativeGetCurrentUserJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    let payload: UserFetchResponse = runBlocking {
        let container = await BridgeSessionRegistry.shared.requireContainer()
        let result = await container.getCurrentUserUseCase.execute()
        switch result {
        case .success(let user):
            return UserFetchResponse(user: user, errorMessage: nil)
        case .failure(let error):
            return UserFetchResponse(user: nil, errorMessage: error.localizedDescription)
        }
    }
    return makeJavaString(env: env, encodeJSON(payload))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeLoginResetJson")
public func postikNativeLoginResetJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    let state = runBlocking {
        let store = await BridgeSessionRegistry.shared.resetLoginStore()
        return await store.state
    }
    return makeJavaString(env: env, encodeJSON(StoreTransition<LoginState, LoginEffect>(state: state)))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeLoginDispatchJson")
public func postikNativeLoginDispatchJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jEventJson: jstring?
) -> jstring? {
    guard let eventJson = readJavaString(env: env, jStr: jEventJson),
          let eventData = eventJson.data(using: .utf8),
          let event = try? JSONDecoder().decode(LoginEvent.self, from: eventData) else {
        return makeJavaString(env: env, "{}")
    }

    let transition = runBlocking {
        let store = await BridgeSessionRegistry.shared.currentLoginStore()
        return await store.dispatch(event)
    }
    return makeJavaString(env: env, encodeJSON(transition))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeOtpStartJson")
public func postikNativeOtpStartJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jPhone: jstring?,
    retryInSeconds: jint
) -> jstring? {
    let phone = readJavaString(env: env, jStr: jPhone) ?? ""
    let response = runBlocking {
        let created = await BridgeSessionRegistry.shared.createOtpStore(
            phone: phone,
            retryInSeconds: Int(retryInSeconds)
        )
        let state = await created.store.state
        return OtpStartResponse(sessionId: created.sessionId, state: state)
    }
    return makeJavaString(env: env, encodeJSON(response))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeOtpDispatchJson")
public func postikNativeOtpDispatchJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jSessionId: jstring?,
    jEventJson: jstring?
) -> jstring? {
    guard let sessionId = readJavaString(env: env, jStr: jSessionId),
          let eventJson = readJavaString(env: env, jStr: jEventJson),
          let eventData = eventJson.data(using: .utf8),
          let event = try? JSONDecoder().decode(OtpEvent.self, from: eventData) else {
        return makeJavaString(env: env, "{}")
    }

    let transition = runBlocking { () -> StoreTransition<OtpState, OtpEffect>? in
        guard let store = await BridgeSessionRegistry.shared.otpStore(for: sessionId) else {
            return nil
        }
        return await store.dispatch(event)
    }
    guard let transition else { return makeJavaString(env: env, "{}") }
    return makeJavaString(env: env, encodeJSON(transition))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeOtpTickJson")
public func postikNativeOtpTickJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jSessionId: jstring?
) -> jstring? {
    guard let sessionId = readJavaString(env: env, jStr: jSessionId) else {
        return makeJavaString(env: env, "{}")
    }
    let state = runBlocking { () -> OtpState? in
        guard let store = await BridgeSessionRegistry.shared.otpStore(for: sessionId) else {
            return nil
        }
        return await store.tickTimer()
    }
    guard let state else { return makeJavaString(env: env, "{}") }
    return makeJavaString(env: env, encodeJSON(state))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeOtpDispose")
public func postikNativeOtpDispose(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jSessionId: jstring?
) {
    guard let sessionId = readJavaString(env: env, jStr: jSessionId) else { return }
    runBlocking {
        await BridgeSessionRegistry.shared.disposeOtpStore(id: sessionId)
    }
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeRegisterResetJson")
public func postikNativeRegisterResetJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass
) -> jstring? {
    let state = runBlocking {
        let store = await BridgeSessionRegistry.shared.resetRegisterStore()
        return await store.state
    }
    return makeJavaString(env: env, encodeJSON(StoreTransition<RegisterState, RegisterEffect>(state: state)))
}

@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_nativeRegisterDispatchJson")
public func postikNativeRegisterDispatchJson(
    env: UnsafeMutablePointer<JNIEnv?>,
    clazz: jclass,
    jEventJson: jstring?
) -> jstring? {
    guard let eventJson = readJavaString(env: env, jStr: jEventJson),
          let eventData = eventJson.data(using: .utf8),
          let event = try? JSONDecoder().decode(RegisterEvent.self, from: eventData) else {
        return makeJavaString(env: env, "{}")
    }

    let transition = runBlocking {
        let store = await BridgeSessionRegistry.shared.currentRegisterStore()
        return await store.dispatch(event)
    }
    return makeJavaString(env: env, encodeJSON(transition))
}
#endif

import Combine
import Foundation
import PostikShared
import UIKit

/// Root navigation and dependency coordinator for iOS.
/// Owns `PostikContainer`, resolves initial startup routing, manages the `NavigationStack` path,
/// and resets back to Login whenever `sessionExpiredStream()` emits.
@MainActor
final class AppCoordinator: ObservableObject {
    let container: PostikContainer
    @Published var currentRoute: AppRoute = .splash
    @Published var path: [AppRoute] = []
    @Published var sessionAlertMessage: String?

    private var sessionObserverTask: Task<Void, Never>?

    init(container: PostikContainer? = nil) {
        if let container {
            self.container = container
        } else {
            let deviceId = UIDevice.current.model
            let baseURL = Self.resolveBaseURL()
            self.container = PostikContainer(
                baseURLString: baseURL,
                tokenStorage: KeychainTokenStorage(),
                deviceId: deviceId,
                enableDebugLogging: true
            )
        }
    }

    private static func resolveBaseURL() -> String {
        #if targetEnvironment(simulator)
        return NetworkConstants.Environment.iosSimulatorLocal.baseURLString
        #else
        if let configured = Bundle.main.object(forInfoDictionaryKey: "POSTIK_API_BASE_URL") as? String,
           !configured.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !configured.hasPrefix("$(") {
            return configured
        }
        print("[Postik] Running on physical iOS device without POSTIK_API_BASE_URL set in Info.plist; defaulting to localhost which points to the device itself. Set POSTIK_API_BASE_URL to http://<YOUR_MAC_LAN_IP>:8000/api/v1.")
        return NetworkConstants.Environment.iosSimulatorLocal.baseURLString
        #endif
    }

    func start() async {
        if sessionObserverTask == nil {
            let stream = await container.sessionExpiredStream()
            sessionObserverTask = Task { [weak self] in
                for await _ in stream {
                    await MainActor.run {
                        self?.handleSessionExpired()
                    }
                }
            }
        }
        let initial = await container.determineInitialRoute()
        path = []
        currentRoute = initial
    }

    func navigateToOtp(phone: String, retryInSeconds: Int) {
        path.append(.otpVerification(phone: phone, retryInSeconds: retryInSeconds))
    }

    func navigateToRegister() {
        path.append(.register)
    }

    func navigateToHome() {
        path = []
        currentRoute = .home
    }

    func navigateBackToLogin() {
        path = []
        currentRoute = .login
    }

    func logout() async {
        await container.logoutUseCase.execute()
        path = []
        currentRoute = .login
    }

    private func handleSessionExpired() {
        sessionAlertMessage = "Your session expired. Please sign in again."
        path = []
        currentRoute = .login
    }
}

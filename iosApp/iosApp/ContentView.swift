import SwiftUI
import PostikShared

/// Root SwiftUI shell switching between Splash, Auth (`NavigationStack`), and Home screens
/// based on `AppCoordinator.currentRoute`.
struct ContentView: View {
    @StateObject private var coordinator = AppCoordinator()

    var body: some View {
        Group {
            switch coordinator.currentRoute {
            case .splash:
                ZStack {
                    Color(postik: PostikColors.background).ignoresSafeArea()
                    VStack(spacing: 16) {
                        HeroBadge()
                        ProgressView()
                            .tint(Color(postik: PostikColors.primary))
                    }
                }
            case .login, .otpVerification, .register:
                NavigationStack(path: $coordinator.path) {
                    LoginScreen()
                        .navigationDestination(for: AppRoute.self) { route in
                            switch route {
                            case .otpVerification(let phone, let retryInSeconds):
                                OtpVerificationScreen(phone: phone, retryInSeconds: retryInSeconds)
                            case .register:
                                RegisterScreen()
                            default:
                                EmptyView()
                            }
                        }
                }
            case .home:
                HomeScreen()
            }
        }
        .environmentObject(coordinator)
        .task {
            await coordinator.start()
        }
        .alert(
            "Session Expired",
            isPresented: Binding(
                get: { coordinator.sessionAlertMessage != nil },
                set: { if !$0 { coordinator.sessionAlertMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                coordinator.sessionAlertMessage = nil
            }
        } message: {
            Text(coordinator.sessionAlertMessage ?? "")
        }
    }
}

#Preview {
    ContentView()
}

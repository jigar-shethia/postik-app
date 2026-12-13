import SwiftUI
import PostikShared

/// Phone-first Login screen (`3.0 Screen — Login`).
/// Sends phone input events to the shared Swift `LoginStore` and navigates to OTP on success.
struct LoginScreen: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    @State private var store: LoginStore?
    @State private var uiState = LoginState()

    var body: some View {
        ZStack {
            Color(postik: PostikColors.background)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer(minLength: 24)

                HeroBadge()

                VStack(spacing: 8) {
                    Text("Welcome to Postik")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Color(postik: PostikColors.textPrimary))

                    Text("Enter your phone number to continue")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(postik: PostikColors.textSecondary))
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 10) {
                    PhoneInputField(
                        phoneNumber: Binding(
                            get: { uiState.phone },
                            set: { newValue in
                                Task { await dispatch(.phoneChanged(newValue)) }
                            }
                        ),
                        selectedCountryCode: Binding(
                            get: { uiState.countryCode },
                            set: { newCode in
                                Task { await dispatch(.countrySelected(newCode)) }
                            }
                        ),
                        isEnabled: !uiState.isLoading,
                        isError: uiState.errorMessage != nil,
                        onSubmit: {
                            Task { await dispatch(.continueClicked) }
                        }
                    )

                    if let error = uiState.errorMessage {
                        Text(error)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color(postik: PostikColors.error))
                    }
                }
                .padding(.top, 4)

                AppButton(
                    title: "Continue →",
                    isEnabled: uiState.isContinueEnabled,
                    isLoading: uiState.isLoading
                ) {
                    Task { await dispatch(.continueClicked) }
                }

                Spacer()

                Text("By continuing, you agree to our Terms of Service & Privacy Policy")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(postik: PostikColors.textSecondary))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .task {
            if store == nil {
                let created = coordinator.container.makeLoginStore()
                store = created
                uiState = await created.state
            }
        }
    }

    private func dispatch(_ event: LoginEvent) async {
        guard let store else { return }
        let transition = await store.dispatch(event)
        uiState = transition.state
        for effect in transition.effects {
            switch effect {
            case .navigateToOtp(let phone, let retryInSeconds):
                coordinator.navigateToOtp(phone: phone, retryInSeconds: retryInSeconds)
            case .showError:
                break
            }
        }
    }
}

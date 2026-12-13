import SwiftUI
import PostikShared

/// 6-digit OTP verification screen (`3.0b Screen — OTP Verification`).
/// Drives the 1-second resend cooldown timer, custom numeric keypad, and auto-submit via `OtpStore`.
struct OtpVerificationScreen: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    let phone: String
    let retryInSeconds: Int

    @State private var store: OtpStore?
    @State private var uiState: OtpState

    init(phone: String, retryInSeconds: Int) {
        self.phone = phone
        self.retryInSeconds = retryInSeconds
        _uiState = State(initialValue: OtpState(phone: phone, remainingSeconds: retryInSeconds))
    }

    var body: some View {
        ZStack {
            Color(postik: PostikColors.background)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Button {
                        Task { await dispatch(.editNumberClicked) }
                    } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(postik: PostikColors.textPrimary))
                            .frame(width: 40, height: 40)
                            .background(
                                Circle()
                                    .fill(Color(postik: PostikColors.surface))
                                    .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
                            )
                    }
                    Spacer()
                    Text("Verification")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color(postik: PostikColors.textPrimary))
                    Spacer()
                    Color.clear.frame(width: 40, height: 40)
                }

                HeroBadge(systemImage: "lock", size: 84)
                    .padding(.top, 4)

                VStack(spacing: 6) {
                    Text("Enter Verification Code")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color(postik: PostikColors.textPrimary))

                    Text("We have sent a 6-digit code to\n\(uiState.phone)")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(postik: PostikColors.textSecondary))
                        .multilineTextAlignment(.center)

                    Button("Edit number") {
                        Task { await dispatch(.editNumberClicked) }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(postik: PostikColors.primary))
                    .padding(.top, 2)
                }

                PinCodeInput(
                    digits: uiState.digits,
                    activeIndex: uiState.activeIndex,
                    isError: uiState.errorMessage != nil
                )
                .padding(.top, 6)

                if let error = uiState.errorMessage {
                    Text(error)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(postik: PostikColors.error))
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 4) {
                    Text("Didn't receive the code?")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(postik: PostikColors.textSecondary))

                    if uiState.isResendEnabled {
                        Button("Resend code") {
                            Task { await dispatch(.resendClicked) }
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(postik: PostikColors.primary))
                    } else {
                        Text(String(format: "Resend in 00:%02d", uiState.remainingSeconds))
                            .font(.system(size: 12))
                            .foregroundStyle(Color(postik: PostikColors.textSecondary))
                    }
                }

                AppButton(
                    title: "Verify & Continue →",
                    isEnabled: uiState.isComplete,
                    isLoading: uiState.isLoading
                ) {
                    Task { await dispatch(.verifyClicked) }
                }

                Spacer(minLength: 4)

                KeypadGrid(
                    onDigitClick: { digit in
                        Task { await dispatch(.digitPressed(digit)) }
                    },
                    onBackspaceClick: {
                        Task { await dispatch(.backspacePressed) }
                    }
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .navigationBarBackButtonHidden(true)
        .task {
            if store == nil {
                let created = coordinator.container.makeOtpStore(
                    phone: phone,
                    retryInSeconds: retryInSeconds
                )
                store = created
                uiState = await created.state
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if let store {
                    uiState = await store.tickTimer()
                }
            }
        }
    }

    private func dispatch(_ event: OtpEvent) async {
        guard let store else { return }
        let transition = await store.dispatch(event)
        uiState = transition.state
        for effect in transition.effects {
            switch effect {
            case .navigateToHome:
                coordinator.navigateToHome()
            case .navigateToRegister:
                coordinator.navigateToRegister()
            case .navigateBackToLogin:
                dismiss()
            case .showError:
                break
            }
        }
    }
}

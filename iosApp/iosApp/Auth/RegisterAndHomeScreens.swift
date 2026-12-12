import SwiftUI
import PostikShared

/// New-user profile onboarding screen reached when OTP verification returns `isNewUser = true`.
/// Validates full name and optional email via `RegisterStore` before transitioning to Home.
struct RegisterScreen: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    @State private var store: RegisterStore?
    @State private var uiState = RegisterState()

    var body: some View {
        ZStack {
            Color(postik: PostikColors.background)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                Text("Complete Your Profile")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color(postik: PostikColors.textPrimary))

                Text("Tell us your name so riders know who to deliver to.")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(postik: PostikColors.textSecondary))

                VStack(spacing: 14) {
                    TextField(
                        "",
                        text: Binding(
                            get: { uiState.name },
                            set: { val in Task { await dispatch(.nameChanged(val)) } }
                        ),
                        prompt: Text("Full name").foregroundColor(Color(postik: PostikColors.textPlaceholder))
                    )
                    .textContentType(.name)
                    .padding(.horizontal, 16)
                    .frame(height: PostikMetrics.inputHeight)
                    .background(RoundedRectangle(cornerRadius: PostikMetrics.radiusMedium).fill(Color(postik: PostikColors.surface)))
                    .overlay(RoundedRectangle(cornerRadius: PostikMetrics.radiusMedium).stroke(Color(postik: PostikColors.surfaceBorder), lineWidth: 1))
                    .foregroundStyle(Color(postik: PostikColors.textPrimary))

                    TextField(
                        "",
                        text: Binding(
                            get: { uiState.email },
                            set: { val in Task { await dispatch(.emailChanged(val)) } }
                        ),
                        prompt: Text("Email (optional)").foregroundColor(Color(postik: PostikColors.textPlaceholder))
                    )
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .textContentType(.emailAddress)
                    .padding(.horizontal, 16)
                    .frame(height: PostikMetrics.inputHeight)
                    .background(RoundedRectangle(cornerRadius: PostikMetrics.radiusMedium).fill(Color(postik: PostikColors.surface)))
                    .overlay(RoundedRectangle(cornerRadius: PostikMetrics.radiusMedium).stroke(Color(postik: PostikColors.surfaceBorder), lineWidth: 1))
                    .foregroundStyle(Color(postik: PostikColors.textPrimary))
                }

                if let error = uiState.errorMessage {
                    Text(error)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(postik: PostikColors.error))
                }

                AppButton(
                    title: "Complete Setup →",
                    isEnabled: uiState.isSubmitEnabled,
                    isLoading: uiState.isLoading
                ) {
                    Task { await dispatch(.submitClicked) }
                }

                Spacer()
            }
            .padding(24)
        }
        .navigationBarBackButtonHidden(true)
        .task {
            if store == nil {
                let created = coordinator.container.makeRegisterStore()
                store = created
                uiState = await created.state
            }
        }
    }

    private func dispatch(_ event: RegisterEvent) async {
        guard let store else { return }
        let transition = await store.dispatch(event)
        uiState = transition.state
        for effect in transition.effects {
            switch effect {
            case .navigateToHome:
                coordinator.navigateToHome()
            case .showError:
                break
            }
        }
    }
}

/// Authenticated landing screen that fetches the active user profile via `GetCurrentUserUseCase`
/// (exercising Bearer auth and automatic `401` token refresh) and provides Sign Out.
struct HomeScreen: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    @State private var user: User?
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            Color(postik: PostikColors.background)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                HeroBadge(systemImage: "checkmark.circle.fill", size: 88, tintColor: Color(postik: PostikColors.success))

                if let user {
                    Text("Welcome, \(user.name)")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Color(postik: PostikColors.textPrimary))

                    Text(user.phone)
                        .font(.system(size: 15))
                        .foregroundStyle(Color(postik: PostikColors.textSecondary))
                } else if let errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 14))
                        .foregroundStyle(Color(postik: PostikColors.error))
                } else {
                    ProgressView()
                        .tint(Color(postik: PostikColors.primary))
                }

                AppButton(title: "Sign Out") {
                    Task { await coordinator.logout() }
                }
                .padding(.top, 24)
            }
            .padding(24)
        }
        .task {
            let result = await coordinator.container.getCurrentUserUseCase.execute()
            switch result {
            case .success(let loaded):
                user = loaded
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }
}

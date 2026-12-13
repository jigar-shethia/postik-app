import Foundation
import PostikDomain

/// Result of dispatching an event to a store: the updated immutable state plus any one-off side effects.
public struct StoreTransition<State: Sendable & Codable & Equatable, Effect: Sendable & Codable & Equatable>: Sendable, Codable, Equatable {
    public let state: State
    public let effects: [Effect]

    public init(state: State, effects: [Effect] = []) {
        self.state = state
        self.effects = effects
    }
}

// MARK: - Login Store

/// Immutable UI state for the Login screen (phone entry, selected country code, loading, and errors).
public struct LoginState: Sendable, Codable, Equatable {
    public var phone: String
    public var countryCode: String
    public var isLoading: Bool
    public var errorMessage: String?

    public var isContinueEnabled: Bool {
        !isLoading && PhoneNumber(countryCode: countryCode, nationalNumber: phone).isValidE164
    }

    public var e164Phone: String {
        PhoneNumber(countryCode: countryCode, nationalNumber: phone).e164Formatted
    }

    public init(
        phone: String = "",
        countryCode: String = "+1",
        isLoading: Bool = false,
        errorMessage: String? = nil
    ) {
        self.phone = phone
        self.countryCode = countryCode
        self.isLoading = isLoading
        self.errorMessage = errorMessage
    }
}

/// User intents sent from the Login UI to `LoginStore`.
public enum LoginEvent: Sendable, Codable, Equatable {
    case phoneChanged(String)
    case countrySelected(String)
    case continueClicked
    case dismissError
}

/// One-off navigation or alert effects emitted by `LoginStore`.
public enum LoginEffect: Sendable, Codable, Equatable {
    case navigateToOtp(phone: String, retryInSeconds: Int)
    case showError(String)
}

/// Actor managing Login screen validation, OTP dispatch via `SendOtpUseCase`, and navigation effects.
public actor LoginStore {
    private let sendOtpUseCase: SendOtpUseCase
    public private(set) var state: LoginState

    public init(sendOtpUseCase: SendOtpUseCase, initialState: LoginState = LoginState()) {
        self.sendOtpUseCase = sendOtpUseCase
        self.state = initialState
    }

    public func dispatch(_ event: LoginEvent) async -> StoreTransition<LoginState, LoginEffect> {
        switch event {
        case .phoneChanged(let rawPhone):
            state.phone = String(rawPhone.filter(\.isNumber).prefix(15))
            state.errorMessage = nil
            return StoreTransition(state: state)

        case .countrySelected(let code):
            state.countryCode = code.hasPrefix("+") ? code : "+\(code)"
            state.errorMessage = nil
            return StoreTransition(state: state)

        case .dismissError:
            state.errorMessage = nil
            return StoreTransition(state: state)

        case .continueClicked:
            guard !state.isLoading else {
                return StoreTransition(state: state)
            }
            let phoneNumber = PhoneNumber(countryCode: state.countryCode, nationalNumber: state.phone)
            guard phoneNumber.isValidE164 else {
                let message = "Please enter a valid mobile number."
                state.errorMessage = message
                return StoreTransition(state: state, effects: [.showError(message)])
            }

            state.isLoading = true
            state.errorMessage = nil

            let result = await sendOtpUseCase.execute(phoneNumber)
            state.isLoading = false

            switch result {
            case .success(let retryInSeconds):
                return StoreTransition(
                    state: state,
                    effects: [.navigateToOtp(phone: phoneNumber.e164Formatted, retryInSeconds: retryInSeconds)]
                )
            case .failure(let error):
                if case .rateLimited(let retryInSeconds, _) = error {
                    return StoreTransition(
                        state: state,
                        effects: [.navigateToOtp(phone: phoneNumber.e164Formatted, retryInSeconds: retryInSeconds)]
                    )
                }
                let message = error.localizedDescription
                state.errorMessage = message
                return StoreTransition(state: state, effects: [.showError(message)])
            }
        }
    }
}

// MARK: - OTP Verification Store

/// Immutable UI state for the OTP Verification screen (6-digit boxes, cooldown timer, loading, and errors).
public struct OtpState: Sendable, Codable, Equatable {
    public let phone: String
    public var digits: [String]
    public var remainingSeconds: Int
    public var isLoading: Bool
    public var errorMessage: String?

    public var activeIndex: Int {
        min(digits.firstIndex(where: { $0.isEmpty }) ?? AuthFeatureConstants.otpLength, AuthFeatureConstants.otpLength)
    }

    public var otpCode: String {
        digits.joined()
    }

    public var isComplete: Bool {
        otpCode.count == AuthFeatureConstants.otpLength
    }

    public var isResendEnabled: Bool {
        remainingSeconds <= 0 && !isLoading
    }

    public init(
        phone: String,
        digits: [String] = Array(repeating: "", count: AuthFeatureConstants.otpLength),
        remainingSeconds: Int = AuthFeatureConstants.defaultResendCooldownSeconds,
        isLoading: Bool = false,
        errorMessage: String? = nil
    ) {
        self.phone = phone
        self.digits = digits
        self.remainingSeconds = max(0, remainingSeconds)
        self.isLoading = isLoading
        self.errorMessage = errorMessage
    }
}

/// User intents sent from the OTP keypad and verification UI to `OtpStore`.
public enum OtpEvent: Sendable, Codable, Equatable {
    case digitPressed(String)
    case backspacePressed
    case otpPasted(String)
    case verifyClicked
    case resendClicked
    case editNumberClicked
    case dismissError
}

/// One-off navigation or alert effects emitted by `OtpStore` (routes existing users Home, new users to Register).
public enum OtpEffect: Sendable, Codable, Equatable {
    case navigateToHome
    case navigateToRegister
    case navigateBackToLogin
    case showError(String)
}

/// Actor managing 6-digit OTP entry, automatic submit on the 6th digit, resend cooldown, and OTP verification.
public actor OtpStore {
    private let sendOtpUseCase: SendOtpUseCase
    private let verifyOtpUseCase: VerifyOtpUseCase
    public private(set) var state: OtpState

    public init(
        phone: String,
        retryInSeconds: Int = AuthFeatureConstants.defaultResendCooldownSeconds,
        sendOtpUseCase: SendOtpUseCase,
        verifyOtpUseCase: VerifyOtpUseCase
    ) {
        self.sendOtpUseCase = sendOtpUseCase
        self.verifyOtpUseCase = verifyOtpUseCase
        self.state = OtpState(phone: phone, remainingSeconds: retryInSeconds)
    }

    public func tickTimer() -> OtpState {
        if state.remainingSeconds > 0 {
            state.remainingSeconds -= 1
        }
        return state
    }

    public func dispatch(_ event: OtpEvent) async -> StoreTransition<OtpState, OtpEffect> {
        switch event {
        case .digitPressed(let raw):
            guard !state.isLoading else { return StoreTransition(state: state) }
            let digitsOnly = raw.filter(\.isNumber)
            guard let char = digitsOnly.first else { return StoreTransition(state: state) }

            state.errorMessage = nil
            if let emptyIndex = state.digits.firstIndex(where: { $0.isEmpty }) {
                state.digits[emptyIndex] = String(char)
            }

            if state.isComplete {
                return await submitOtp()
            }
            return StoreTransition(state: state)

        case .backspacePressed:
            guard !state.isLoading else { return StoreTransition(state: state) }
            state.errorMessage = nil
            if let lastFilledIndex = state.digits.lastIndex(where: { !$0.isEmpty }) {
                state.digits[lastFilledIndex] = ""
            }
            return StoreTransition(state: state)

        case .otpPasted(let raw):
            guard !state.isLoading else { return StoreTransition(state: state) }
            let filtered = Array(raw.filter(\.isNumber).prefix(AuthFeatureConstants.otpLength))
            guard !filtered.isEmpty else { return StoreTransition(state: state) }
            state.errorMessage = nil
            var updated = Array(repeating: "", count: AuthFeatureConstants.otpLength)
            for (idx, ch) in filtered.enumerated() {
                updated[idx] = String(ch)
            }
            state.digits = updated
            if state.isComplete {
                return await submitOtp()
            }
            return StoreTransition(state: state)

        case .verifyClicked:
            guard !state.isLoading else { return StoreTransition(state: state) }
            return await submitOtp()

        case .resendClicked:
            guard state.isResendEnabled else { return StoreTransition(state: state) }
            state.isLoading = true
            state.errorMessage = nil

            let phoneNumber = PhoneNumber(countryCode: "", nationalNumber: "")
            let parsedPhone = parseE164Phone(state.phone) ?? phoneNumber
            let result = await sendOtpUseCase.execute(parsedPhone)
            state.isLoading = false

            switch result {
            case .success(let cooldown):
                state.remainingSeconds = cooldown
                state.digits = Array(repeating: "", count: AuthFeatureConstants.otpLength)
                return StoreTransition(state: state)
            case .failure(let error):
                if case .rateLimited(let retryInSeconds, let msg) = error {
                    state.remainingSeconds = retryInSeconds
                    state.errorMessage = msg
                    return StoreTransition(state: state, effects: [.showError(msg)])
                }
                let msg = error.localizedDescription
                state.errorMessage = msg
                return StoreTransition(state: state, effects: [.showError(msg)])
            }

        case .editNumberClicked:
            return StoreTransition(state: state, effects: [.navigateBackToLogin])

        case .dismissError:
            state.errorMessage = nil
            return StoreTransition(state: state)
        }
    }

    private func submitOtp() async -> StoreTransition<OtpState, OtpEffect> {
        let code = OtpCode(state.otpCode)
        guard code.isValid else {
            let msg = "Please enter the 6-digit verification code."
            state.errorMessage = msg
            return StoreTransition(state: state, effects: [.showError(msg)])
        }

        guard let phoneNumber = parseE164Phone(state.phone) else {
            let msg = "Invalid phone number."
            state.errorMessage = msg
            return StoreTransition(state: state, effects: [.showError(msg)])
        }

        state.isLoading = true
        state.errorMessage = nil

        let result = await verifyOtpUseCase.execute(VerifyOtpInput(phone: phoneNumber, otp: code))
        state.isLoading = false

        switch result {
        case .success(let outcome):
            switch outcome {
            case .existingUser:
                return StoreTransition(state: state, effects: [.navigateToHome])
            case .newUser:
                return StoreTransition(state: state, effects: [.navigateToRegister])
            }
        case .failure(let error):
            let msg = error.localizedDescription
            state.errorMessage = msg
            state.digits = Array(repeating: "", count: AuthFeatureConstants.otpLength)
            return StoreTransition(state: state, effects: [.showError(msg)])
        }
    }

    private func parseE164Phone(_ raw: String) -> PhoneNumber? {
        let digits = raw.filter(\.isNumber)
        guard digits.count >= 8 else { return nil }
        return PhoneNumber(countryCode: "+", nationalNumber: digits)
    }
}

// MARK: - Registration Store

/// Immutable UI state for the New-User Registration screen (name, optional email, loading, and errors).
public struct RegisterState: Sendable, Codable, Equatable {
    public var name: String
    public var email: String
    public var isLoading: Bool
    public var errorMessage: String?

    public var isSubmitEnabled: Bool {
        !isLoading && name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    public init(
        name: String = "",
        email: String = "",
        isLoading: Bool = false,
        errorMessage: String? = nil
    ) {
        self.name = name
        self.email = email
        self.isLoading = isLoading
        self.errorMessage = errorMessage
    }
}

/// User intents sent from the Registration screen to `RegisterStore`.
public enum RegisterEvent: Sendable, Codable, Equatable {
    case nameChanged(String)
    case emailChanged(String)
    case submitClicked
    case dismissError
}

/// One-off navigation or alert effects emitted by `RegisterStore`.
public enum RegisterEffect: Sendable, Codable, Equatable {
    case navigateToHome(User)
    case showError(String)
}

/// Actor managing new-user profile validation and account creation via `RegisterUserUseCase`.
public actor RegisterStore {
    private let registerUserUseCase: RegisterUserUseCase
    public private(set) var state: RegisterState

    public init(registerUserUseCase: RegisterUserUseCase, initialState: RegisterState = RegisterState()) {
        self.registerUserUseCase = registerUserUseCase
        self.state = initialState
    }

    public func dispatch(_ event: RegisterEvent) async -> StoreTransition<RegisterState, RegisterEffect> {
        switch event {
        case .nameChanged(let name):
            state.name = name
            state.errorMessage = nil
            return StoreTransition(state: state)

        case .emailChanged(let email):
            state.email = email
            state.errorMessage = nil
            return StoreTransition(state: state)

        case .dismissError:
            state.errorMessage = nil
            return StoreTransition(state: state)

        case .submitClicked:
            guard !state.isLoading else { return StoreTransition(state: state) }
            state.isLoading = true
            state.errorMessage = nil

            let emailValue = state.email.trimmingCharacters(in: .whitespacesAndNewlines)
            let result = await registerUserUseCase.execute(
                RegisterUserInput(
                    name: state.name,
                    email: emailValue.isEmpty ? nil : emailValue
                )
            )
            state.isLoading = false

            switch result {
            case .success(let user):
                return StoreTransition(state: state, effects: [.navigateToHome(user)])
            case .failure(let error):
                let msg = error.localizedDescription
                state.errorMessage = msg
                return StoreTransition(state: state, effects: [.showError(msg)])
            }
        }
    }
}

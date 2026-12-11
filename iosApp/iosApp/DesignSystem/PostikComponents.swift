import SwiftUI
import PostikShared

extension Color {
    init(postik token: PostikColorToken) {
        self.init(
            .sRGB,
            red: token.red,
            green: token.green,
            blue: token.blue,
            opacity: token.alpha
        )
    }
}

/// Circular soft mint hero badge with subtle drop shadow.
struct HeroBadge: View {
    var systemImage: String = "bicycle"
    var size: CGFloat = PostikMetrics.heroBadgeSize
    var tintColor: Color = Color(postik: PostikColors.primary)
    var fillColor: Color = Color(postik: PostikColors.primaryGlow)

    var body: some View {
        ZStack {
            Circle()
                .fill(fillColor)
                .frame(width: size, height: size)
                .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 6)

            Image(systemName: systemImage)
                .font(.system(size: size * 0.28, weight: .medium))
                .foregroundStyle(tintColor)
        }
        .accessibilityHidden(true)
    }
}

/// Pill-shaped forest green CTA button with soft shadow, loading spinner, and disabled opacity.
struct AppButton: View {
    let title: String
    var isEnabled: Bool = true
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button {
            if isEnabled && !isLoading {
                action()
            }
        } label: {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(Color(postik: PostikColors.onPrimary))
                } else {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(postik: PostikColors.onPrimary))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: PostikMetrics.buttonHeight)
            .background(
                Capsule()
                    .fill(
                        Color(postik: PostikColors.primary)
                            .opacity((isEnabled && !isLoading) ? 1.0 : 0.45)
                    )
                    .shadow(
                        color: Color(postik: PostikColors.primary).opacity((isEnabled && !isLoading) ? 0.25 : 0.0),
                        radius: 10,
                        x: 0,
                        y: 5
                    )
            )
        }
        .disabled(!isEnabled || isLoading)
    }
}

/// Elevated white rounded card for country code selector (`+1 ▼`), divider, and numeric mobile input.
struct PhoneInputField: View {
    @Binding var phoneNumber: String
    @Binding var selectedCountryCode: String
    var placeholder: String = "Enter mobile number"
    var isEnabled: Bool = true
    var isError: Bool = false
    var onSubmit: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(CountryDialCode.supported) { option in
                    Button(option.label) {
                        selectedCountryCode = option.code
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedCountryCode)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(postik: PostikColors.textPrimary))
                    Text("▼")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(postik: PostikColors.textPrimary))
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
            }
            .disabled(!isEnabled)

            Rectangle()
                .fill(Color(postik: PostikColors.surfaceBorder))
                .frame(width: 1, height: 26)

            TextField(
                "",
                text: Binding(
                    get: { phoneNumber },
                    set: { phoneNumber = String($0.filter(\.isNumber).prefix(15)) }
                ),
                prompt: Text(placeholder)
                    .foregroundColor(Color(postik: PostikColors.textPlaceholder))
            )
            .keyboardType(.numberPad)
            .textContentType(.telephoneNumber)
            .font(.system(size: 16))
            .foregroundStyle(Color(postik: PostikColors.textPrimary))
            .tint(Color(postik: PostikColors.primary))
            .disabled(!isEnabled)
            .onSubmit(onSubmit)
        }
        .padding(.horizontal, 16)
        .frame(height: PostikMetrics.inputHeight)
        .background(
            RoundedRectangle(cornerRadius: PostikMetrics.radiusMedium)
                .fill(Color(postik: PostikColors.surface))
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PostikMetrics.radiusMedium)
                .stroke(
                    isError ? Color(postik: PostikColors.error) : Color(postik: PostikColors.surfaceBorder).opacity(0.6),
                    lineWidth: isError ? 1.5 : 0.8
                )
        )
    }
}

/// 6-digit OTP box matrix: white elevated boxes for filled/active digits, muted gray for upcoming boxes.
struct PinCodeInput: View {
    let digits: [String]
    let activeIndex: Int
    var isError: Bool = false

    @State private var cursorVisible = true

    var body: some View {
        HStack(spacing: PostikMetrics.pinBoxSpacing) {
            ForEach(0..<PostikMetrics.pinLength, id: \.self) { index in
                let digit = index < digits.count ? digits[index] : ""
                let isFocused = index == activeIndex && activeIndex < PostikMetrics.pinLength
                let isFilled = !digit.isEmpty

                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(
                            Color(postik: (isFilled || isFocused) ? PostikColors.surface : PostikColors.surfaceMuted)
                        )
                        .frame(width: PostikMetrics.pinBoxWidth, height: PostikMetrics.pinBoxHeight)
                        .shadow(
                            color: Color.black.opacity((isFilled || isFocused) ? 0.06 : 0.0),
                            radius: 6,
                            x: 0,
                            y: 2
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(borderColor(isFilled: isFilled, isFocused: isFocused), lineWidth: isFocused ? 1.8 : 0)
                        )

                    if isFilled {
                        Text(digit)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Color(postik: PostikColors.textPrimary))
                    } else if isFocused {
                        Rectangle()
                            .fill(Color(postik: PostikColors.textPrimary))
                            .frame(width: 1.5, height: 22)
                            .opacity(cursorVisible ? 1 : 0)
                    }
                }
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(550))
                cursorVisible.toggle()
            }
        }
    }

    private func borderColor(isFilled: Bool, isFocused: Bool) -> Color {
        if isError {
            return Color(postik: PostikColors.error)
        }
        if isFocused {
            return Color(postik: PostikColors.primary)
        }
        return .clear
    }
}

/// Elevated white rounded key cards (`1–9`, `0`, `⌫`) matching the OTP verification keypad.
struct KeypadGrid: View {
    let onDigitClick: (String) -> Void
    let onBackspaceClick: () -> Void

    private let rows: [[String]] = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"],
        ["", "0", "⌫"]
    ]

    var body: some View {
        VStack(spacing: PostikMetrics.keypadRowSpacing) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        if key.isEmpty {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: PostikMetrics.keypadKeyHeight)
                        } else {
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                if key == "⌫" {
                                    onBackspaceClick()
                                } else {
                                    onDigitClick(key)
                                }
                            } label: {
                                Group {
                                    if key == "⌫" {
                                        Image(systemName: "delete.left")
                                            .font(.system(size: 18, weight: .medium))
                                    } else {
                                        Text(key)
                                            .font(.system(size: 18, weight: .semibold))
                                    }
                                }
                                .foregroundStyle(Color(postik: PostikColors.textPrimary))
                                .frame(maxWidth: .infinity)
                                .frame(height: PostikMetrics.keypadKeyHeight)
                                .background(
                                    RoundedRectangle(cornerRadius: PostikMetrics.radiusSmall)
                                        .fill(Color(postik: PostikColors.surface))
                                        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

/// Shared layout metrics, corner radii, and supported dialing codes matching the Login & OTP design.
public enum PostikMetrics {
    public static let moduleName = "PostikDesignSystem"

    public static let radiusSmall: Double = 10
    public static let radiusMedium: Double = 16
    public static let radiusLarge: Double = 24
    public static let radiusPill: Double = 28

    public static let buttonHeight: Double = 54
    public static let inputHeight: Double = 56
    public static let heroBadgeSize: Double = 96

    public static let pinLength: Int = 6
    public static let pinBoxWidth: Double = 46
    public static let pinBoxHeight: Double = 54
    public static let pinBoxSpacing: Double = 8

    public static let keypadKeyHeight: Double = 48
    public static let keypadRowSpacing: Double = 10
}

/// Represents a selectable international dialing code option in the phone input dropdown.
public struct CountryDialCode: Sendable, Equatable, Codable, Identifiable {
    public let code: String
    public let label: String

    public var id: String { code }

    public init(code: String, label: String) {
        self.code = code
        self.label = label
    }

    public static let supported: [CountryDialCode] = [
        CountryDialCode(code: "+1", label: "US/CA (+1)"),
        CountryDialCode(code: "+91", label: "India (+91)"),
        CountryDialCode(code: "+44", label: "UK (+44)"),
        CountryDialCode(code: "+61", label: "Australia (+61)"),
        CountryDialCode(code: "+81", label: "Japan (+81)")
    ]
}

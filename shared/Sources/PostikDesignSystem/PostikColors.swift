import Foundation

/// Platform-agnostic ARGB color token that maps cleanly to SwiftUI Color and Jetpack Compose Color.
public struct PostikColorToken: Sendable, Equatable, Codable {
    public let argb: UInt32
    public let hex: String

    public init(argb: UInt32, hex: String) {
        self.argb = argb
        self.hex = hex
    }

    public var alpha: Double {
        Double((argb >> 24) & 0xFF) / 255.0
    }

    public var red: Double {
        Double((argb >> 16) & 0xFF) / 255.0
    }

    public var green: Double {
        Double((argb >> 8) & 0xFF) / 255.0
    }

    public var blue: Double {
        Double(argb & 0xFF) / 255.0
    }
}

/// Postik color tokens matching the Login & OTP Verification UI design.
public enum PostikColors {
    public static let primary = PostikColorToken(argb: 0xFF487453, hex: "#487453")         // Forest Sage Green CTA & accents
    public static let primaryVariant = PostikColorToken(argb: 0xFF3A5F43, hex: "#3A5F43")  // Darker Sage Green
    public static let background = PostikColorToken(argb: 0xFFF4F4EC, hex: "#F4F4EC")      // Warm Cream Canvas
    public static let surface = PostikColorToken(argb: 0xFFFFFFFF, hex: "#FFFFFF")         // Elevated White Card / Key / Input
    public static let surfaceMuted = PostikColorToken(argb: 0xFFE5E6E1, hex: "#E5E6E1")    // Empty OTP Box Fill
    public static let surfaceBorder = PostikColorToken(argb: 0xFFE2E2DC, hex: "#E2E2DC")   // Subtle Card Border
    public static let textPrimary = PostikColorToken(argb: 0xFF1A1A1A, hex: "#1A1A1A")     // Deep Charcoal Heading & Digits
    public static let textSecondary = PostikColorToken(argb: 0xFF6E6E6A, hex: "#6E6E6A")   // Muted Subtitle & Footer
    public static let textPlaceholder = PostikColorToken(argb: 0xFF9E9E98, hex: "#9E9E98") // Input Placeholder
    public static let onPrimary = PostikColorToken(argb: 0xFFFFFFFF, hex: "#FFFFFF")       // Text/Icon on Primary Button
    public static let success = PostikColorToken(argb: 0xFF34C759, hex: "#34C759")
    public static let error = PostikColorToken(argb: 0xFFD93829, hex: "#D93829")
    public static let primaryGlow = PostikColorToken(argb: 0xFFEAF2EC, hex: "#EAF2EC")     // Soft Mint Hero Badge Surface
}

/// Serializable color palette snapshot exposed across JNI to Android.
public struct PostikDesignTokensSnapshot: Sendable, Codable, Equatable {
    public let primaryArgb: UInt32
    public let primaryVariantArgb: UInt32
    public let backgroundArgb: UInt32
    public let surfaceArgb: UInt32
    public let surfaceMutedArgb: UInt32
    public let surfaceBorderArgb: UInt32
    public let textPrimaryArgb: UInt32
    public let textSecondaryArgb: UInt32
    public let textPlaceholderArgb: UInt32
    public let onPrimaryArgb: UInt32
    public let successArgb: UInt32
    public let errorArgb: UInt32
    public let primaryGlowArgb: UInt32

    public static let current = PostikDesignTokensSnapshot(
        primaryArgb: PostikColors.primary.argb,
        primaryVariantArgb: PostikColors.primaryVariant.argb,
        backgroundArgb: PostikColors.background.argb,
        surfaceArgb: PostikColors.surface.argb,
        surfaceMutedArgb: PostikColors.surfaceMuted.argb,
        surfaceBorderArgb: PostikColors.surfaceBorder.argb,
        textPrimaryArgb: PostikColors.textPrimary.argb,
        textSecondaryArgb: PostikColors.textSecondary.argb,
        textPlaceholderArgb: PostikColors.textPlaceholder.argb,
        onPrimaryArgb: PostikColors.onPrimary.argb,
        successArgb: PostikColors.success.argb,
        errorArgb: PostikColors.error.argb,
        primaryGlowArgb: PostikColors.primaryGlow.argb
    )
}

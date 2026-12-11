/// Constants and API routes for the authentication feature.
public enum AuthFeatureConstants {
    public static let featureName = "PostikAuth"
    public static let otpLength = 6
    public static let defaultResendCooldownSeconds = 60

    public enum Endpoints {
        public static let sendOtp = "/auth/otp/send"
        public static let verifyOtp = "/auth/otp/verify"
        public static let register = "/auth/register"
        public static let refresh = "/auth/refresh"
        public static let currentUser = "/auth/me"
    }
}

import Foundation

/// Network configuration constants and environment base URLs.
public enum NetworkConstants {
    public static let defaultTimeoutSeconds: TimeInterval = 15.0

    public enum Environment: Sendable, Equatable {
        case androidEmulatorLocal
        case iosSimulatorLocal
        case production
        case custom(String)

        public var baseURLString: String {
            switch self {
            case .androidEmulatorLocal:
                return "http://10.0.2.2:8000/api/v1"
            case .iosSimulatorLocal:
                return "http://localhost:8000/api/v1"
            case .production:
                return "https://api.postik.com/api/v1"
            case .custom(let url):
                return url
            }
        }
    }
}

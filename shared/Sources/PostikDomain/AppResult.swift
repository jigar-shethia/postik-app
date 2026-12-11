import Foundation

/// Common result representation for domain operations across iOS and Android.
public enum AppResult<Success: Sendable>: Sendable {
    case success(Success)
    case failure(AppError)

    public var value: Success? {
        if case .success(let value) = self { return value }
        return nil
    }

    public var error: AppError? {
        if case .failure(let error) = self { return error }
        return nil
    }
}

/// Typed domain error hierarchy shared across features.
public enum AppError: Error, Sendable, Equatable {
    case network(NetworkError)
    case validation(message: String)
    case unauthorized(message: String = "Authentication is required.")
    case forbidden(message: String)
    case conflict(code: String?, message: String)
    case rateLimited(retryInSeconds: Int, message: String)
    case unknown(message: String)

    public var localizedDescription: String {
        switch self {
        case .network(let networkError):
            return networkError.message
        case .validation(let message),
             .unauthorized(let message),
             .forbidden(let message),
             .conflict(_, let message),
             .rateLimited(_, let message),
             .unknown(let message):
            return message
        }
    }
}

/// Typed networking failure causes.
public enum NetworkError: Error, Sendable, Equatable {
    case http(statusCode: Int, code: String?, message: String)
    case noInternetConnection
    case timeout
    case serialization(message: String)
    case invalidURL

    public var message: String {
        switch self {
        case .http(_, _, let message):
            return message
        case .noInternetConnection:
            return "No internet connection. Please check your network and try again."
        case .timeout:
            return "The request timed out. Please try again."
        case .serialization(let message):
            return "Failed to parse server response: \(message)"
        case .invalidURL:
            return "Invalid request URL."
        }
    }
}

/// Base contract for single-responsibility domain use cases.
public protocol UseCase<Input, Output>: Sendable {
    associatedtype Input: Sendable
    associatedtype Output: Sendable

    func execute(_ input: Input) async -> AppResult<Output>
}

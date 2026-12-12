import Foundation
import PostikDomain

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Supported HTTP request methods used by `APIRequest`.
public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

/// Specifies which stored credential (if any) should be attached as a Bearer token.
public enum AuthRequirement: Sendable, Equatable {
    case none
    case accessToken
    case registrationToken
}

/// Immutable description of an outgoing API request before transport execution.
public struct APIRequest: Sendable {
    public let path: String
    public let method: HTTPMethod
    public let body: Data?
    public let headers: [String: String]
    public let authRequirement: AuthRequirement

    public init(
        path: String,
        method: HTTPMethod = .get,
        body: Data? = nil,
        headers: [String: String] = [:],
        authRequirement: AuthRequirement = .none
    ) {
        self.path = path
        self.method = method
        self.body = body
        self.headers = headers
        self.authRequirement = authRequirement
    }

    public func withBearerToken(_ token: String) -> APIRequest {
        var updatedHeaders = headers
        updatedHeaders["Authorization"] = "Bearer \(token)"
        return APIRequest(
            path: path,
            method: method,
            body: body,
            headers: updatedHeaders,
            authRequirement: authRequirement
        )
    }
}

/// Raw HTTP response containing status code and response body bytes.
public struct HTTPResponse: Sendable {
    public let statusCode: Int
    public let data: Data

    public init(statusCode: Int, data: Data) {
        self.statusCode = statusCode
        self.data = data
    }
}

/// Abstraction over HTTP transport so production code uses `URLSession` and tests can inject mocks.
public protocol HTTPClient: Sendable {
    func send(_ request: APIRequest) async -> AppResult<HTTPResponse>
}

/// Factory for JSON encoders/decoders configured for FastAPI's `snake_case` payloads.
public enum JSONCoders {
    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    public static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }
}

public extension HTTPClient {
    func sendDecodable<Response: Decodable & Sendable>(
        _ request: APIRequest,
        as type: Response.Type = Response.self
    ) async -> AppResult<Response> {
        let result = await send(request)
        switch result {
        case .success(let response):
            do {
                let decoded = try JSONCoders.makeDecoder().decode(Response.self, from: response.data)
                return .success(decoded)
            } catch {
                return .failure(.network(.serialization(message: error.localizedDescription)))
            }
        case .failure(let error):
            return .failure(error)
        }
    }

    func sendJSON<Payload: Encodable & Sendable, Response: Decodable & Sendable>(
        path: String,
        method: HTTPMethod = .post,
        payload: Payload,
        headers: [String: String] = [:],
        authRequirement: AuthRequirement = .none,
        as responseType: Response.Type = Response.self
    ) async -> AppResult<Response> {
        let encodedBody: Data
        do {
            encodedBody = try JSONCoders.makeEncoder().encode(payload)
        } catch {
            return .failure(.network(.serialization(message: error.localizedDescription)))
        }

        let request = APIRequest(
            path: path,
            method: method,
            body: encodedBody,
            headers: headers,
            authRequirement: authRequirement
        )
        return await sendDecodable(request, as: responseType)
    }
}

/// Parses FastAPI `detail` error responses into typed `AppError` values.
public enum BackendErrorParser {
    private struct StructuredDetailEnvelope: Decodable {
        let detail: DetailPayload?
    }

    private enum DetailPayload: Decodable {
        case text(String)
        case object(ErrorDetailObject)
        case validationList([ValidationIssue])

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let text = try? container.decode(String.self) {
                self = .text(text)
            } else if let object = try? container.decode(ErrorDetailObject.self) {
                self = .object(object)
            } else if let list = try? container.decode([ValidationIssue].self) {
                self = .validationList(list)
            } else {
                self = .text("Request failed.")
            }
        }
    }

    private struct ErrorDetailObject: Decodable {
        let code: String?
        let message: String?
        let retryInSeconds: Int?
    }

    private struct ValidationIssue: Decodable {
        let msg: String?
    }

    public static func parse(statusCode: Int, data: Data) -> AppError {
        var code: String?
        var message = "Request failed with status \(statusCode)."
        var retryInSeconds = 60

        if let envelope = try? JSONCoders.makeDecoder().decode(StructuredDetailEnvelope.self, from: data),
           let detail = envelope.detail {
            switch detail {
            case .text(let text):
                message = text
            case .object(let obj):
                code = obj.code
                if let msg = obj.message, !msg.isEmpty {
                    message = msg
                }
                if let retry = obj.retryInSeconds {
                    retryInSeconds = retry
                }
            case .validationList(let issues):
                if let firstMsg = issues.compactMap(\.msg).first, !firstMsg.isEmpty {
                    message = firstMsg
                }
            }
        }

        switch statusCode {
        case 401:
            return .unauthorized(message: message)
        case 403:
            return .forbidden(message: message)
        case 409:
            return .conflict(code: code, message: message)
        case 422:
            return .validation(message: message)
        case 429:
            return .rateLimited(retryInSeconds: retryInSeconds, message: message)
        default:
            return .network(.http(statusCode: statusCode, code: code, message: message))
        }
    }
}

/// Cross-platform URLSession-backed HTTP client working on Apple platforms and Android.
public final class URLSessionHTTPClient: HTTPClient {
    private let baseURLString: String
    private let session: URLSession
    private let defaultHeaders: [String: String]
    private let enableDebugLogging: Bool

    public init(
        baseURLString: String = NetworkConstants.Environment.production.baseURLString,
        timeoutSeconds: TimeInterval = NetworkConstants.defaultTimeoutSeconds,
        defaultHeaders: [String: String] = [:],
        enableDebugLogging: Bool = false
    ) {
        self.baseURLString = baseURLString.hasSuffix("/") ? String(baseURLString.dropLast()) : baseURLString
        self.defaultHeaders = defaultHeaders
        self.enableDebugLogging = enableDebugLogging

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = timeoutSeconds
        configuration.timeoutIntervalForResource = timeoutSeconds * 2
        self.session = URLSession(configuration: configuration)
    }

    public func send(_ request: APIRequest) async -> AppResult<HTTPResponse> {
        let normalizedPath = request.path.hasPrefix("/") ? request.path : "/\(request.path)"
        guard let url = URL(string: "\(baseURLString)\(normalizedPath)") else {
            return .failure(.network(.invalidURL))
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.httpBody = request.body
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        if request.body != nil {
            urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        for (key, value) in defaultHeaders {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
        for (key, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }

        if enableDebugLogging {
            print("[PostikNetwork] -> \(request.method.rawValue) \(normalizedPath)")
        }

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(.unknown(message: "Unexpected non-HTTP response"))
            }

            if enableDebugLogging {
                print("[PostikNetwork] <- \(httpResponse.statusCode) \(normalizedPath) (\(data.count) bytes)")
            }

            if (200...299).contains(httpResponse.statusCode) {
                return .success(HTTPResponse(statusCode: httpResponse.statusCode, data: data))
            }

            return .failure(BackendErrorParser.parse(statusCode: httpResponse.statusCode, data: data))
        } catch let urlError as URLError {
            switch urlError.code {
            case .timedOut:
                return .failure(.network(.timeout))
            case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost:
                return .failure(.network(.noInternetConnection))
            default:
                return .failure(.unknown(message: urlError.localizedDescription))
            }
        } catch {
            return .failure(.unknown(message: error.localizedDescription))
        }
    }
}

import Foundation

enum HTTPMethod: String {
    case GET = "GET"
    case POST = "POST"
    case PUT = "PUT"
    case DELETE = "DELETE"
}

class APIService {
    static let shared = APIService()

    private let baseURL = "http://localhost:8000/api"
    private var authToken: String?

    private init() {}

    func setAuthToken(_ token: String?) {
        authToken = token
    }

    func request<T: Codable, U: Codable>(
        endpoint: String,
        method: HTTPMethod,
        body: U? = nil
    ) async throws -> T {
        guard let url = URL(string: baseURL + endpoint) else {
            throw APIError(detail: "Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if let token = authToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        if let body = body {
            do {
                let encoder = JSONEncoder()
                encoder.keyEncodingStrategy = .convertToSnakeCase
                encoder.dateEncodingStrategy = .iso8601
                request.httpBody = try encoder.encode(body)
            } catch {
                throw APIError(detail: "Failed to encode request body")
            }
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError(detail: "Invalid response")
            }

            if httpResponse.statusCode >= 400 {
                if let errorResponse = try? JSONDecoder().decode(APIError.self, from: data) {
                    throw errorResponse
                } else {
                    throw APIError(detail: "HTTP \(httpResponse.statusCode)")
                }
            }

            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            decoder.dateDecodingStrategy = .iso8601

            return try decoder.decode(T.self, from: data)
        } catch {
            if error is APIError {
                throw error
            } else {
                throw APIError(detail: error.localizedDescription)
            }
        }
    }

    func request<T: Codable>(
        endpoint: String,
        method: HTTPMethod
    ) async throws -> T {
        return try await request(endpoint: endpoint, method: method, body: Optional<String>.none)
    }
}
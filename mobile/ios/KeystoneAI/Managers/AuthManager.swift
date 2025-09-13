import Foundation
import SwiftUI
import Combine

@MainActor
class AuthManager: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUser: User?
    @Published var isLoading = false
    @Published var errorMessage = ""

    private let apiService = APIService.shared
    private let tokenKey = "keystone_access_token"

    init() {
        checkAuthenticationStatus()
    }

    func checkAuthenticationStatus() {
        if let token = UserDefaults.standard.string(forKey: tokenKey), !token.isEmpty {
            // TODO: Validate token with server
            isAuthenticated = true
        }
    }

    func login(email: String, password: String) async {
        isLoading = true
        errorMessage = ""

        do {
            let request = LoginRequest(email: email, password: password)
            let response: AuthResponse = try await apiService.request(
                endpoint: "/auth/login",
                method: .POST,
                body: request
            )

            UserDefaults.standard.set(response.accessToken, forKey: tokenKey)
            apiService.setAuthToken(response.accessToken)
            currentUser = response.user
            isAuthenticated = true
        } catch {
            if let apiError = error as? APIError {
                errorMessage = apiError.detail
            } else {
                errorMessage = error.localizedDescription
            }
        }

        isLoading = false
    }

    func register(email: String, password: String, username: String) async {
        isLoading = true
        errorMessage = ""

        do {
            let request = RegisterRequest(email: email, password: password, username: username)
            let response: AuthResponse = try await apiService.request(
                endpoint: "/auth/register",
                method: .POST,
                body: request
            )

            UserDefaults.standard.set(response.accessToken, forKey: tokenKey)
            apiService.setAuthToken(response.accessToken)
            currentUser = response.user
            isAuthenticated = true
        } catch {
            if let apiError = error as? APIError {
                errorMessage = apiError.detail
            } else {
                errorMessage = error.localizedDescription
            }
        }

        isLoading = false
    }

    func logout() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        apiService.setAuthToken(nil)
        currentUser = nil
        isAuthenticated = false
    }

    func getAuthToken() -> String? {
        return UserDefaults.standard.string(forKey: tokenKey)
    }
}
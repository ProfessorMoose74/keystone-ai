package com.keystoneai.data.repository

import android.content.SharedPreferences
import com.keystoneai.data.api.APIService
import com.keystoneai.data.model.*
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class AuthRepository @Inject constructor(
    private val apiService: APIService,
    private val sharedPreferences: SharedPreferences
) {
    companion object {
        private const val TOKEN_KEY = "keystone_access_token"
        private const val USER_ID_KEY = "user_id"
        private const val USER_EMAIL_KEY = "user_email"
        private const val USER_USERNAME_KEY = "user_username"
    }

    fun isAuthenticated(): Boolean {
        return getAuthToken() != null
    }

    fun getAuthToken(): String? {
        return sharedPreferences.getString(TOKEN_KEY, null)
    }

    fun getCurrentUser(): User? {
        val userId = sharedPreferences.getInt(USER_ID_KEY, -1)
        val email = sharedPreferences.getString(USER_EMAIL_KEY, null)
        val username = sharedPreferences.getString(USER_USERNAME_KEY, null)

        return if (userId != -1 && email != null && username != null) {
            User(
                id = userId,
                email = email,
                username = username,
                createdAt = java.util.Date() // TODO: Store actual creation date
            )
        } else null
    }

    suspend fun login(email: String, password: String): Result<AuthResponse> {
        return try {
            val request = LoginRequest(email, password)
            val response = apiService.login(request)

            if (response.isSuccessful) {
                val authResponse = response.body()!!
                saveAuthData(authResponse)
                Result.success(authResponse)
            } else {
                Result.failure(APIError("Login failed: ${response.message()}"))
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }

    suspend fun register(email: String, password: String, username: String): Result<AuthResponse> {
        return try {
            val request = RegisterRequest(email, password, username)
            val response = apiService.register(request)

            if (response.isSuccessful) {
                val authResponse = response.body()!!
                saveAuthData(authResponse)
                Result.success(authResponse)
            } else {
                Result.failure(APIError("Registration failed: ${response.message()}"))
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }

    fun logout() {
        sharedPreferences.edit()
            .remove(TOKEN_KEY)
            .remove(USER_ID_KEY)
            .remove(USER_EMAIL_KEY)
            .remove(USER_USERNAME_KEY)
            .apply()
    }

    private fun saveAuthData(authResponse: AuthResponse) {
        sharedPreferences.edit()
            .putString(TOKEN_KEY, authResponse.accessToken)
            .putInt(USER_ID_KEY, authResponse.user.id)
            .putString(USER_EMAIL_KEY, authResponse.user.email)
            .putString(USER_USERNAME_KEY, authResponse.user.username)
            .apply()
    }
}
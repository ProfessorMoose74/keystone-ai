package com.keystoneai.ui.viewmodel

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.keystoneai.data.model.User
import com.keystoneai.data.repository.AuthRepository
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

data class AuthState(
    val isAuthenticated: Boolean = false,
    val currentUser: User? = null,
    val isLoading: Boolean = false,
    val errorMessage: String = ""
)

@HiltViewModel
class AuthViewModel @Inject constructor(
    private val authRepository: AuthRepository
) : ViewModel() {

    private val _authState = MutableStateFlow(
        AuthState(isAuthenticated = authRepository.isAuthenticated())
    )
    val authState: StateFlow<AuthState> = _authState.asStateFlow()

    val isLoading: StateFlow<Boolean> = MutableStateFlow(false)
    val errorMessage: StateFlow<String> = MutableStateFlow("")

    init {
        checkAuthenticationStatus()
    }

    private fun checkAuthenticationStatus() {
        if (authRepository.isAuthenticated()) {
            val user = authRepository.getCurrentUser()
            _authState.value = _authState.value.copy(
                isAuthenticated = true,
                currentUser = user
            )
        }
    }

    fun login(email: String, password: String) {
        viewModelScope.launch {
            _authState.value = _authState.value.copy(isLoading = true, errorMessage = "")

            authRepository.login(email, password)
                .onSuccess { authResponse ->
                    _authState.value = _authState.value.copy(
                        isAuthenticated = true,
                        currentUser = authResponse.user,
                        isLoading = false,
                        errorMessage = ""
                    )
                }
                .onFailure { error ->
                    _authState.value = _authState.value.copy(
                        isLoading = false,
                        errorMessage = error.message ?: "Login failed"
                    )
                }
        }
    }

    fun register(email: String, password: String, username: String) {
        viewModelScope.launch {
            _authState.value = _authState.value.copy(isLoading = true, errorMessage = "")

            authRepository.register(email, password, username)
                .onSuccess { authResponse ->
                    _authState.value = _authState.value.copy(
                        isAuthenticated = true,
                        currentUser = authResponse.user,
                        isLoading = false,
                        errorMessage = ""
                    )
                }
                .onFailure { error ->
                    _authState.value = _authState.value.copy(
                        isLoading = false,
                        errorMessage = error.message ?: "Registration failed"
                    )
                }
        }
    }

    fun logout() {
        authRepository.logout()
        _authState.value = AuthState()
    }

    fun clearError() {
        _authState.value = _authState.value.copy(errorMessage = "")
    }
}
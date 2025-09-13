package com.keystoneai.data.model

import com.google.gson.annotations.SerializedName
import java.util.Date

// MARK: - Authentication Models
data class User(
    val id: Int,
    val email: String,
    val username: String,
    @SerializedName("created_at") val createdAt: Date
)

data class LoginRequest(
    val email: String,
    val password: String
)

data class RegisterRequest(
    val email: String,
    val password: String,
    val username: String
)

data class AuthResponse(
    @SerializedName("access_token") val accessToken: String,
    val user: User
)

// MARK: - Chat Models
data class Message(
    val id: Int,
    val role: MessageRole,
    val content: String,
    val citations: List<Citation>? = null,
    @SerializedName("created_at") val createdAt: Date
)

enum class MessageRole {
    @SerializedName("user") USER,
    @SerializedName("assistant") ASSISTANT
}

data class Citation(
    val source: String,
    val title: String,
    val author: String?,
    val reference: String,
    val quote: String,
    val confidence: Double
)

data class ChatRequest(
    val message: String,
    @SerializedName("conversation_id") val conversationId: Int? = null,
    @SerializedName("context_type") val contextType: String,
    @SerializedName("include_sources") val includeSources: Boolean = true
)

data class ChatResponse(
    val response: String,
    @SerializedName("conversation_id") val conversationId: Int,
    val citations: List<Citation>,
    @SerializedName("principle_weights_used") val principleWeightsUsed: Map<String, Double>,
    @SerializedName("confidence_level") val confidenceLevel: Double,
    @SerializedName("alternative_perspectives") val alternativePerspectives: List<String>? = null
)

// MARK: - Context Types
enum class ContextType(val value: String, val displayName: String) {
    GENERAL("general", "General"),
    PERSONAL("personal", "Personal"),
    POLICY("policy", "Policy"),
    CRISIS("crisis", "Crisis")
}

// MARK: - Conversation Models
data class Conversation(
    val id: Int,
    val title: String,
    @SerializedName("created_at") val createdAt: Date,
    @SerializedName("updated_at") val updatedAt: Date
)

// MARK: - Source Models
data class Source(
    val id: Int,
    val title: String,
    val author: String?,
    val category: String,
    val content: String,
    val metadata: Map<String, String>,
    @SerializedName("created_at") val createdAt: Date
)

// MARK: - API Response Models
data class APIError(
    val detail: String
) : Exception(detail)

data class APIResponse<T>(
    val data: T?,
    val error: APIError?
)
package com.keystoneai.data.api

import com.keystoneai.data.model.*
import retrofit2.Response
import retrofit2.http.*

interface APIService {
    @POST("auth/login")
    suspend fun login(@Body request: LoginRequest): Response<AuthResponse>

    @POST("auth/register")
    suspend fun register(@Body request: RegisterRequest): Response<AuthResponse>

    @POST("chat/query")
    suspend fun sendMessage(@Body request: ChatRequest): Response<ChatResponse>

    @GET("chat/conversations")
    suspend fun getConversations(): Response<List<Conversation>>

    @GET("chat/conversation/{id}/messages")
    suspend fun getMessages(@Path("id") conversationId: Int): Response<List<Message>>

    @GET("sources")
    suspend fun getSources(
        @Query("category") category: String? = null,
        @Query("search") search: String? = null
    ): Response<List<Source>>

    @GET("chat/model-status")
    suspend fun getModelStatus(): Response<Map<String, String>>
}
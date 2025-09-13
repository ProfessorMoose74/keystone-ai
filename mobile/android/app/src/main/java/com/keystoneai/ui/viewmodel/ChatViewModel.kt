package com.keystoneai.ui.viewmodel

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.keystoneai.data.model.*
import com.keystoneai.data.repository.ChatRepository
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.util.*
import javax.inject.Inject

@HiltViewModel
class ChatViewModel @Inject constructor(
    private val chatRepository: ChatRepository
) : ViewModel() {

    private val _messages = MutableStateFlow<List<Message>>(emptyList())
    val messages: StateFlow<List<Message>> = _messages.asStateFlow()

    private val _conversations = MutableStateFlow<List<Conversation>>(emptyList())
    val conversations: StateFlow<List<Conversation>> = _conversations.asStateFlow()

    private val _currentConversationId = MutableStateFlow<Int?>(null)
    val currentConversationId: StateFlow<Int?> = _currentConversationId.asStateFlow()

    private val _isLoading = MutableStateFlow(false)
    val isLoading: StateFlow<Boolean> = _isLoading.asStateFlow()

    private val _errorMessage = MutableStateFlow("")
    val errorMessage: StateFlow<String> = _errorMessage.asStateFlow()

    private val _lastCitations = MutableStateFlow<List<Citation>>(emptyList())
    val lastCitations: StateFlow<List<Citation>> = _lastCitations.asStateFlow()

    fun sendMessage(text: String, contextType: ContextType) {
        val userMessage = Message(
            id = Random().nextInt(100000),
            role = MessageRole.USER,
            content = text,
            citations = null,
            createdAt = Date()
        )

        _messages.value = _messages.value + userMessage
        _isLoading.value = true
        _errorMessage.value = ""

        viewModelScope.launch {
            chatRepository.sendMessage(text, contextType, _currentConversationId.value)
                .onSuccess { response ->
                    val assistantMessage = Message(
                        id = Random().nextInt(100000),
                        role = MessageRole.ASSISTANT,
                        content = response.response,
                        citations = response.citations,
                        createdAt = Date()
                    )

                    _messages.value = _messages.value + assistantMessage
                    _lastCitations.value = response.citations
                    _currentConversationId.value = response.conversationId
                }
                .onFailure { error ->
                    _errorMessage.value = error.message ?: "Failed to send message"
                }

            _isLoading.value = false
        }
    }

    fun loadConversations() {
        viewModelScope.launch {
            chatRepository.getConversations()
                .onSuccess { conversations ->
                    _conversations.value = conversations
                }
                .onFailure { error ->
                    _errorMessage.value = error.message ?: "Failed to load conversations"
                }
        }
    }

    fun loadMessages(conversationId: Int) {
        viewModelScope.launch {
            chatRepository.getMessages(conversationId)
                .onSuccess { messages ->
                    _messages.value = messages
                    _currentConversationId.value = conversationId
                }
                .onFailure { error ->
                    _errorMessage.value = error.message ?: "Failed to load messages"
                }
        }
    }

    fun startNewConversation() {
        _messages.value = emptyList()
        _currentConversationId.value = null
        _lastCitations.value = emptyList()
        _errorMessage.value = ""
    }

    fun shareConversation(): String {
        return chatRepository.shareConversation(_messages.value)
    }

    fun clearError() {
        _errorMessage.value = ""
    }

    fun bookmarkMessage(messageId: Int) {
        // TODO: Implement bookmark functionality
        // This would save the message to local storage or sync with server
    }

    fun getModelStatus() {
        viewModelScope.launch {
            chatRepository.getModelStatus()
                .onSuccess { status ->
                    // Handle model status update if needed
                }
                .onFailure { error ->
                    // Handle error quietly or show in debug mode
                }
        }
    }
}
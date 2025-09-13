// Shared data models for Keystone AI mobile apps

import Foundation

struct User: Codable {
    let id: Int
    let email: String
    let username: String
    let isActive: Bool
    let isAdmin: Bool
    
    enum CodingKeys: String, CodingKey {
        case id, email, username
        case isActive = "is_active"
        case isAdmin = "is_admin"
    }
}

struct Message: Codable, Identifiable {
    let id: Int?
    let role: MessageRole
    let content: String
    let citations: [Citation]?
    let createdAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id, role, content, citations
        case createdAt = "created_at"
    }
}

enum MessageRole: String, Codable {
    case user = "user"
    case assistant = "assistant"
}

struct Citation: Codable, Identifiable {
    let id = UUID()
    let source: String
    let title: String
    let author: String?
    let reference: String
    let quote: String
    let confidence: Double
}

struct Conversation: Codable, Identifiable {
    let id: Int
    let title: String
    let createdAt: Date
    let updatedAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id, title
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct ChatRequest: Codable {
    let message: String
    let conversationId: Int?
    let contextType: String
    let includeSources: Bool
    
    enum CodingKeys: String, CodingKey {
        case message
        case conversationId = "conversation_id"
        case contextType = "context_type"
        case includeSources = "include_sources"
    }
}

struct ChatResponse: Codable {
    let response: String
    let conversationId: Int
    let citations: [Citation]
    let principleWeightsUsed: [String: Double]
    let confidenceLevel: Double
    let alternativePerspectives: [String]?
    
    enum CodingKeys: String, CodingKey {
        case response, citations
        case conversationId = "conversation_id"
        case principleWeightsUsed = "principle_weights_used"
        case confidenceLevel = "confidence_level"
        case alternativePerspectives = "alternative_perspectives"
    }
}

struct Source: Codable, Identifiable {
    let id: Int
    let title: String
    let author: String?
    let category: String
    let subcategory: String?
    let embeddingId: String?
    
    enum CodingKeys: String, CodingKey {
        case id, title, author, category, subcategory
        case embeddingId = "embedding_id"
    }
}

struct LoginCredentials: Codable {
    let username: String
    let password: String
}

struct TokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    
    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
    }
}

enum ContextType: String, CaseIterable {
    case general = "general"
    case personal = "personal"
    case policy = "policy"
    case crisis = "crisis"
    
    var displayName: String {
        switch self {
        case .general:
            return "General"
        case .personal:
            return "Personal"
        case .policy:
            return "Policy"
        case .crisis:
            return "Crisis"
        }
    }
}
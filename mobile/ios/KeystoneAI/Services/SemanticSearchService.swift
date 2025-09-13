import Foundation
import NaturalLanguage
import CoreML

@MainActor
class SemanticSearchService: ObservableObject {
    @Published var searchResults: [SearchResult] = []
    @Published var isSearching = false
    @Published var searchSuggestions: [SearchSuggestion] = []
    @Published var recentSearches: [String] = []

    private let embeddingService = EmbeddingService()
    private let searchIndexService = SearchIndexService()
    private let personalizedRanking = PersonalizedRankingService()

    // Advanced search capabilities
    private let semanticThreshold: Float = 0.75
    private let maxResults = 50
    private let maxSuggestions = 8

    init() {
        loadRecentSearches()
        preloadSearchIndex()
    }

    // MARK: - Main Search Interface

    func search(_ query: String, filters: SearchFilters = SearchFilters()) async {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            searchResults = []
            return
        }

        isSearching = true
        saveRecentSearch(query)

        do {
            // Multi-modal search combining different techniques
            let results = await performMultiModalSearch(query: query, filters: filters)

            // Apply personalized ranking
            let personalizedResults = await personalizedRanking.rankResults(results, for: query)

            // Add search analytics
            await trackSearchAnalytics(query: query, resultCount: personalizedResults.count)

            searchResults = personalizedResults
        } catch {
            searchResults = []
        }

        isSearching = false
    }

    private func performMultiModalSearch(query: String, filters: SearchFilters) async -> [SearchResult] {
        // 1. Semantic Vector Search (70% weight)
        let semanticResults = await performSemanticSearch(query: query, filters: filters)

        // 2. Full-Text Search (20% weight)
        let textResults = await performFullTextSearch(query: query, filters: filters)

        // 3. Contextual Search (10% weight)
        let contextualResults = await performContextualSearch(query: query, filters: filters)

        // Combine and deduplicate results
        return combineSearchResults([
            (semanticResults, 0.7),
            (textResults, 0.2),
            (contextualResults, 0.1)
        ])
    }

    // MARK: - Semantic Vector Search

    private func performSemanticSearch(query: String, filters: SearchFilters) async -> [SearchResult] {
        // Generate query embedding
        let queryEmbedding = await embeddingService.generateEmbedding(for: query)

        // Search biblical content
        let biblicalResults = await searchBiblicalContent(embedding: queryEmbedding, filters: filters)

        // Search constitutional documents
        let constitutionalResults = await searchConstitutionalContent(embedding: queryEmbedding, filters: filters)

        // Search economic texts
        let economicResults = await searchEconomicContent(embedding: queryEmbedding, filters: filters)

        // Search conversation history
        let conversationResults = await searchConversationHistory(embedding: queryEmbedding, filters: filters)

        return biblicalResults + constitutionalResults + economicResults + conversationResults
    }

    private func searchBiblicalContent(embedding: [Float], filters: SearchFilters) async -> [SearchResult] {
        guard filters.includeBiblical else { return [] }

        let biblicalIndex = await searchIndexService.getBiblicalIndex()
        let matches = await findSimilarEmbeddings(queryEmbedding: embedding, in: biblicalIndex)

        return matches.compactMap { match in
            guard match.similarity > semanticThreshold else { return nil }

            return SearchResult(
                id: match.id,
                title: match.title,
                content: match.content,
                source: .biblical,
                sourceDetails: BibleReference(
                    book: match.book,
                    chapter: match.chapter,
                    verse: match.verse,
                    translation: "Ethiopian Orthodox Bible"
                ),
                relevanceScore: match.similarity,
                searchType: .semantic,
                highlights: generateHighlights(content: match.content, similarity: match.similarity)
            )
        }
    }

    private func searchConstitutionalContent(embedding: [Float], filters: SearchFilters) async -> [SearchResult] {
        guard filters.includeConstitutional else { return [] }

        // Search founding documents with vector similarity
        let constitutionalMatches = await searchIndexService.searchConstitutionalDocuments(embedding: embedding)

        return constitutionalMatches.compactMap { match in
            SearchResult(
                id: match.id,
                title: match.title,
                content: match.content,
                source: .constitutional,
                sourceDetails: ConstitutionalReference(
                    document: match.document,
                    section: match.section,
                    amendment: match.amendment,
                    date: match.date
                ),
                relevanceScore: match.similarity,
                searchType: .semantic,
                highlights: generateHighlights(content: match.content, similarity: match.similarity)
            )
        }
    }

    private func searchEconomicContent(embedding: [Float], filters: SearchFilters) async -> [SearchResult] {
        guard filters.includeEconomic else { return [] }

        let economicMatches = await searchIndexService.searchEconomicTexts(embedding: embedding)

        return economicMatches.compactMap { match in
            SearchResult(
                id: match.id,
                title: match.title,
                content: match.content,
                source: .economic,
                sourceDetails: EconomicReference(
                    author: match.author,
                    work: match.work,
                    chapter: match.chapter,
                    school: match.school,
                    year: match.year
                ),
                relevanceScore: match.similarity,
                searchType: .semantic,
                highlights: generateHighlights(content: match.content, similarity: match.similarity)
            )
        }
    }

    // MARK: - Advanced Search Features

    func generateSearchSuggestions(for partialQuery: String) async {
        guard partialQuery.count >= 2 else {
            searchSuggestions = []
            return
        }

        // Real-time query completion using multiple sources
        let suggestions = await generateIntelligentSuggestions(partialQuery)
        searchSuggestions = Array(suggestions.prefix(maxSuggestions))
    }

    private func generateIntelligentSuggestions(_ partialQuery: String) async -> [SearchSuggestion] {
        var suggestions: [SearchSuggestion] = []

        // 1. Autocomplete based on content
        let contentSuggestions = await generateContentBasedSuggestions(partialQuery)
        suggestions.append(contentsOf: contentSuggestions)

        // 2. Popular questions
        let popularSuggestions = await generatePopularQuestionSuggestions(partialQuery)
        suggestions.append(contentsOf: popularSuggestions)

        // 3. Personalized suggestions
        let personalizedSuggestions = await generatePersonalizedSuggestions(partialQuery)
        suggestions.append(contentsOf: personalizedSuggestions)

        // 4. Semantic expansion
        let semanticSuggestions = await generateSemanticSuggestions(partialQuery)
        suggestions.append(contentsOf: semanticSuggestions)

        return suggestions.uniqued(by: \.text).sorted { $0.relevance > $1.relevance }
    }

    // MARK: - Smart Query Understanding

    func analyzeSearchIntent(_ query: String) async -> SearchIntent {
        let nlProcessor = NLLanguageRecognizer()
        nlProcessor.processString(query)

        let queryAnalysis = QueryAnalysis(
            originalQuery: query,
            normalizedQuery: query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines),
            detectedLanguage: nlProcessor.dominantLanguage?.rawValue ?? "en",
            queryLength: query.count,
            wordCount: query.components(separatedBy: .whitespacesAndNewlines).count
        )

        // Determine search intent using NLP
        let intent = await classifySearchIntent(queryAnalysis)

        return intent
    }

    private func classifySearchIntent(_ analysis: QueryAnalysis) async -> SearchIntent {
        let query = analysis.normalizedQuery

        // Question patterns
        if query.starts(with: "what") || query.starts(with: "how") ||
           query.starts(with: "why") || query.contains("?") {
            return .question
        }

        // Biblical reference patterns
        if query.matches(regex: #"\b\w+\s+\d+:\d+"#) {
            return .biblicalReference
        }

        // Topic exploration
        if query.contains("about") || query.contains("regarding") {
            return .topicExploration
        }

        // Comparison queries
        if query.contains("vs") || query.contains("versus") ||
           query.contains("compared to") || query.contains("difference between") {
            return .comparison
        }

        // Definition queries
        if query.starts(with: "define") || query.starts(with: "what is") ||
           query.starts(with: "meaning of") {
            return .definition
        }

        return .general
    }

    // MARK: - Advanced Result Processing

    private func combineSearchResults(_ weightedResults: [([SearchResult], Double)]) -> [SearchResult] {
        var combinedResults: [String: SearchResult] = [:]
        var scoreMap: [String: Double] = [:]

        for (results, weight) in weightedResults {
            for result in results {
                let key = "\(result.source.rawValue)_\(result.id)"

                if let existing = combinedResults[key] {
                    // Combine scores with weights
                    let newScore = (scoreMap[key] ?? 0) + (Double(result.relevanceScore) * weight)
                    scoreMap[key] = newScore

                    // Update result with combined score
                    var updatedResult = existing
                    updatedResult.relevanceScore = Float(newScore)
                    combinedResults[key] = updatedResult
                } else {
                    combinedResults[key] = result
                    scoreMap[key] = Double(result.relevanceScore) * weight
                }
            }
        }

        return Array(combinedResults.values)
            .sorted { $0.relevanceScore > $1.relevanceScore }
            .prefix(maxResults)
            .map { $0 }
    }

    private func generateHighlights(content: String, similarity: Float) -> [TextHighlight] {
        // Generate intelligent highlights based on semantic similarity
        let sentences = content.components(separatedBy: ". ")
        var highlights: [TextHighlight] = []

        for (index, sentence) in sentences.enumerated() {
            if sentence.count > 20 { // Meaningful sentences only
                let highlight = TextHighlight(
                    text: sentence,
                    range: NSRange(location: index * 50, length: sentence.count), // Approximate
                    highlightType: similarity > 0.9 ? .primary : .secondary,
                    confidence: similarity
                )
                highlights.append(highlight)
            }
        }

        return highlights
    }

    // MARK: - Search Analytics & Personalization

    private func trackSearchAnalytics(query: String, resultCount: Int) async {
        let searchEvent = SearchAnalyticsEvent(
            query: query,
            resultCount: resultCount,
            timestamp: Date(),
            userId: UserDefaults.standard.string(forKey: "user_id") ?? "anonymous"
        )

        // Store for offline analytics
        await AnalyticsService.shared.trackSearchEvent(searchEvent)
    }

    private func saveRecentSearch(_ query: String) {
        var recent = recentSearches
        recent.removeAll { $0 == query } // Remove if already exists
        recent.insert(query, at: 0)
        recentSearches = Array(recent.prefix(20)) // Keep last 20

        UserDefaults.standard.set(recentSearches, forKey: "recent_searches")
    }

    private func loadRecentSearches() {
        recentSearches = UserDefaults.standard.stringArray(forKey: "recent_searches") ?? []
    }

    private func preloadSearchIndex() {
        Task {
            await searchIndexService.ensureIndexLoaded()
        }
    }
}

// MARK: - Data Models

struct SearchResult: Identifiable {
    let id: String
    let title: String
    let content: String
    let source: ContentSource
    let sourceDetails: SourceDetails
    var relevanceScore: Float
    let searchType: SearchType
    let highlights: [TextHighlight]

    var formattedScore: String {
        "\(Int(relevanceScore * 100))%"
    }
}

enum ContentSource: String, CaseIterable {
    case biblical = "Biblical"
    case constitutional = "Constitutional"
    case economic = "Economic"
    case conversation = "Conversation"
    case philosophical = "Philosophical"
}

protocol SourceDetails {
    var displayTitle: String { get }
    var citation: String { get }
}

struct BibleReference: SourceDetails {
    let book: String
    let chapter: Int
    let verse: String
    let translation: String

    var displayTitle: String { "\(book) \(chapter):\(verse)" }
    var citation: String { "\(book) \(chapter):\(verse), \(translation)" }
}

struct ConstitutionalReference: SourceDetails {
    let document: String
    let section: String?
    let amendment: String?
    let date: String

    var displayTitle: String {
        if let amendment = amendment {
            return "\(amendment)"
        }
        return "\(document) \(section ?? "")"
    }
    var citation: String { "\(document), \(section ?? ""), \(date)" }
}

struct EconomicReference: SourceDetails {
    let author: String
    let work: String
    let chapter: String?
    let school: String
    let year: String

    var displayTitle: String { "\(author), \(work)" }
    var citation: String { "\(author), \(work), \(chapter ?? ""), \(year)" }
}

struct SearchFilters {
    var includeBiblical = true
    var includeConstitutional = true
    var includeEconomic = true
    var includePhilosophical = true
    var includeConversations = true
    var timeRange: TimeRange = .all
    var sourceLanguage: String = "en"
    var minRelevance: Float = 0.6
}

enum TimeRange {
    case all, lastWeek, lastMonth, lastYear
}

struct SearchSuggestion: Identifiable {
    let id = UUID()
    let text: String
    let type: SuggestionType
    let relevance: Float
    let icon: String
}

enum SuggestionType {
    case autocomplete, popular, personalized, semantic, trending
}

enum SearchType {
    case semantic, fullText, contextual, hybrid
}

struct TextHighlight {
    let text: String
    let range: NSRange
    let highlightType: HighlightType
    let confidence: Float
}

enum HighlightType {
    case primary, secondary, keyword
}

enum SearchIntent {
    case question, biblicalReference, topicExploration, comparison, definition, general
}

struct QueryAnalysis {
    let originalQuery: String
    let normalizedQuery: String
    let detectedLanguage: String
    let queryLength: Int
    let wordCount: Int
}

struct SearchAnalyticsEvent {
    let query: String
    let resultCount: Int
    let timestamp: Date
    let userId: String
}

// MARK: - Extensions

extension Array {
    func uniqued<T: Hashable>(by keyPath: KeyPath<Element, T>) -> [Element] {
        var seen = Set<T>()
        return filter { seen.insert($0[keyPath: keyPath]).inserted }
    }
}

extension String {
    func matches(regex pattern: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        let range = NSRange(location: 0, length: self.utf16.count)
        return regex.firstMatch(in: self, options: [], range: range) != nil
    }
}
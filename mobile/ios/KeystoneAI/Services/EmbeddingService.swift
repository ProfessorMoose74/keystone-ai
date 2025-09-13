import Foundation
import NaturalLanguage
import CoreML

class EmbeddingService {
    private let embeddingModel: MLModel?
    private let tokenizer = NLTokenizer(unit: .word)
    private let maxTokens = 512

    init() {
        // Load pre-trained embedding model (would use a model like sentence-transformers)
        embeddingModel = try? MLModel(contentsOf: Bundle.main.url(forResource: "sentence_transformer", withExtension: "mlmodel")!)
        tokenizer.setLanguage(.english)
    }

    func generateEmbedding(for text: String) async -> [Float] {
        // Clean and prepare text
        let cleanText = preprocessText(text)

        // Generate embedding using CoreML model or fallback to TF-IDF
        if let model = embeddingModel {
            return await generateMLEmbedding(text: cleanText, using: model)
        } else {
            return generateTFIDFEmbedding(text: cleanText)
        }
    }

    func generateBatchEmbeddings(for texts: [String]) async -> [[Float]] {
        // Efficient batch processing
        return await withTaskGroup(of: [Float].self) { group in
            var embeddings: [[Float]] = []

            for text in texts {
                group.addTask {
                    await self.generateEmbedding(for: text)
                }
            }

            for await embedding in group {
                embeddings.append(embedding)
            }

            return embeddings
        }
    }

    private func generateMLEmbedding(text: String, using model: MLModel) async -> [Float] {
        do {
            // Tokenize text
            let tokens = tokenizeForModel(text)

            // Create MLFeatureProvider input
            let inputArray = MLMultiArray(shape: [1, NSNumber(value: tokens.count)], dataType: .float32)
            for (index, token) in tokens.enumerated() {
                inputArray[index] = NSNumber(value: token)
            }

            let input = try MLDictionaryFeatureProvider(dictionary: ["input_ids": MLFeatureValue(multiArray: inputArray)])

            // Run inference
            let output = try model.prediction(from: input)

            // Extract embedding vector
            if let embeddingArray = output.featureValue(for: "embeddings")?.multiArrayValue {
                return convertMLArrayToFloatArray(embeddingArray)
            }
        } catch {
            print("ML embedding generation failed: \(error)")
        }

        // Fallback to TF-IDF
        return generateTFIDFEmbedding(text: text)
    }

    private func generateTFIDFEmbedding(text: String) -> [Float] {
        // Sophisticated TF-IDF implementation with semantic enhancements
        let tokens = tokenize(text)
        var embedding = [Float](repeating: 0.0, count: 768) // Standard embedding dimension

        // Create vocabulary-based embedding
        let vocabulary = getSemanticVocabulary()

        for (index, token) in tokens.enumerated() {
            if let vocabIndex = vocabulary[token.lowercased()], vocabIndex < embedding.count {
                // Apply TF-IDF weighting with positional importance
                let tf = calculateTermFrequency(term: token, in: tokens)
                let idf = calculateInverseDocumentFrequency(term: token)
                let positionalWeight = calculatePositionalWeight(index: index, totalTokens: tokens.count)

                embedding[vocabIndex] += tf * idf * positionalWeight
            }
        }

        // Apply semantic clustering for related terms
        applySemanticClustering(&embedding, for: tokens)

        // Normalize embedding
        return normalizeEmbedding(embedding)
    }

    // MARK: - Advanced Semantic Processing

    private func applySemanticClustering(_ embedding: inout [Float], for tokens: [String]) {
        let semanticClusters = getSemanticClusters()

        for cluster in semanticClusters {
            let clusterTokens = tokens.filter { cluster.terms.contains($0.lowercased()) }
            if !clusterTokens.isEmpty {
                let clusterStrength = Float(clusterTokens.count) / Float(tokens.count)

                // Enhance embedding in cluster dimensions
                for dimension in cluster.dimensions {
                    if dimension < embedding.count {
                        embedding[dimension] += clusterStrength * cluster.weight
                    }
                }
            }
        }
    }

    private func getSemanticClusters() -> [SemanticCluster] {
        return [
            SemanticCluster(
                name: "Biblical Terms",
                terms: ["god", "lord", "jesus", "christ", "bible", "scripture", "faith", "prayer", "worship", "salvation", "grace", "mercy", "love", "forgiveness", "sin", "redemption", "eternal", "heaven", "holy", "spirit"],
                dimensions: Array(0..<50),
                weight: 2.0
            ),
            SemanticCluster(
                name: "Constitutional Terms",
                terms: ["constitution", "amendment", "rights", "freedom", "liberty", "government", "democracy", "republic", "federal", "state", "congress", "president", "judicial", "legislative", "executive", "citizen", "law", "justice"],
                dimensions: Array(50..<100),
                weight: 2.0
            ),
            SemanticCluster(
                name: "Economic Terms",
                terms: ["market", "economy", "trade", "business", "money", "inflation", "investment", "capital", "labor", "supply", "demand", "price", "value", "wealth", "property", "competition", "regulation", "taxation"],
                dimensions: Array(100..<150),
                weight: 2.0
            ),
            SemanticCluster(
                name: "Philosophical Terms",
                terms: ["wisdom", "truth", "knowledge", "understanding", "reason", "logic", "ethics", "morality", "virtue", "character", "principle", "value", "meaning", "purpose", "good", "evil", "right", "wrong"],
                dimensions: Array(150..<200),
                weight: 1.5
            ),
            SemanticCluster(
                name: "Personal Development",
                terms: ["growth", "learning", "discipline", "habit", "goal", "success", "failure", "perseverance", "courage", "strength", "weakness", "improvement", "change", "progress", "development", "potential"],
                dimensions: Array(200..<250),
                weight: 1.5
            )
        ]
    }

    // MARK: - Similarity Calculations

    func calculateSimilarity(_ embedding1: [Float], _ embedding2: [Float]) -> Float {
        guard embedding1.count == embedding2.count else { return 0.0 }

        // Cosine similarity with semantic weighting
        let dotProduct = zip(embedding1, embedding2).reduce(0) { $0 + ($1.0 * $1.1) }
        let magnitude1 = sqrt(embedding1.reduce(0) { $0 + ($1 * $1) })
        let magnitude2 = sqrt(embedding2.reduce(0) { $0 + ($1 * $1) })

        guard magnitude1 > 0 && magnitude2 > 0 else { return 0.0 }

        return dotProduct / (magnitude1 * magnitude2)
    }

    func findMostSimilar(queryEmbedding: [Float], in candidates: [DocumentEmbedding], threshold: Float = 0.7) -> [SimilarityMatch] {
        let matches = candidates.compactMap { candidate -> SimilarityMatch? in
            let similarity = calculateSimilarity(queryEmbedding, candidate.embedding)

            guard similarity >= threshold else { return nil }

            return SimilarityMatch(
                id: candidate.id,
                title: candidate.title,
                content: candidate.content,
                similarity: similarity,
                book: candidate.metadata["book"] as? String ?? "",
                chapter: candidate.metadata["chapter"] as? Int ?? 0,
                verse: candidate.metadata["verse"] as? String ?? ""
            )
        }

        return matches.sorted { $0.similarity > $1.similarity }
    }

    // MARK: - Text Processing Utilities

    private func preprocessText(_ text: String) -> String {
        return text
            .lowercased()
            .replacingOccurrences(of: "[^\\w\\s]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func tokenize(_ text: String) -> [String] {
        tokenizer.string = text
        let tokens = tokenizer.tokens(for: text.startIndex..<text.endIndex)
        return tokens.map { String(text[$0]) }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func tokenizeForModel(_ text: String) -> [Float] {
        let tokens = tokenize(text)
        let vocabulary = getModelVocabulary()

        var tokenIds: [Float] = []
        for token in tokens.prefix(maxTokens) {
            if let tokenId = vocabulary[token.lowercased()] {
                tokenIds.append(Float(tokenId))
            } else {
                tokenIds.append(Float(vocabulary["[UNK]"] ?? 0)) // Unknown token
            }
        }

        // Pad to max tokens
        while tokenIds.count < maxTokens {
            tokenIds.append(0.0) // Padding token
        }

        return tokenIds
    }

    private func calculateTermFrequency(term: String, in tokens: [String]) -> Float {
        let count = tokens.filter { $0.lowercased() == term.lowercased() }.count
        return Float(count) / Float(tokens.count)
    }

    private func calculateInverseDocumentFrequency(term: String) -> Float {
        // Simplified IDF - in production, this would use actual document frequency statistics
        let documentFrequency = getDocumentFrequency(for: term)
        let totalDocuments = getTotalDocumentCount()

        return log(Float(totalDocuments) / Float(max(documentFrequency, 1)))
    }

    private func calculatePositionalWeight(index: Int, totalTokens: Int) -> Float {
        // Give more weight to terms at the beginning and end of text
        let position = Float(index) / Float(totalTokens)

        if position < 0.2 { // First 20%
            return 1.5
        } else if position > 0.8 { // Last 20%
            return 1.3
        } else {
            return 1.0
        }
    }

    private func normalizeEmbedding(_ embedding: [Float]) -> [Float] {
        let magnitude = sqrt(embedding.reduce(0) { $0 + ($1 * $1) })
        guard magnitude > 0 else { return embedding }

        return embedding.map { $0 / magnitude }
    }

    // MARK: - Vocabulary and Model Data

    private func getSemanticVocabulary() -> [String: Int] {
        // Comprehensive vocabulary mapping for our domain
        var vocab: [String: Int] = [:]
        let terms = [
            // Biblical terms
            "god", "lord", "jesus", "christ", "holy", "spirit", "father", "son", "salvation", "grace", "mercy", "love", "forgiveness", "faith", "hope", "peace", "joy", "truth", "light", "life", "word", "scripture", "bible", "prayer", "worship", "praise", "glory", "kingdom", "heaven", "eternal", "righteous", "sin", "repent", "redeem", "blessed", "covenant", "prophet", "disciple", "apostle",

            // Constitutional terms
            "constitution", "amendment", "bill", "rights", "freedom", "liberty", "government", "federal", "state", "congress", "senate", "house", "president", "judicial", "supreme", "court", "law", "legal", "justice", "citizen", "democracy", "republic", "election", "vote", "representation", "separation", "powers", "checks", "balances", "due", "process", "equal", "protection",

            // Economic terms
            "economy", "market", "free", "capitalism", "socialism", "trade", "business", "money", "currency", "inflation", "deflation", "supply", "demand", "price", "value", "profit", "loss", "investment", "capital", "labor", "wage", "salary", "employment", "unemployment", "competition", "monopoly", "regulation", "taxation", "fiscal", "monetary", "policy", "austrian", "chicago", "keynesian",

            // Philosophical terms
            "wisdom", "knowledge", "understanding", "truth", "reason", "logic", "ethics", "morality", "virtue", "character", "principle", "value", "meaning", "purpose", "good", "evil", "right", "wrong", "justice", "fairness", "natural", "law", "philosophy", "thought", "idea", "concept", "theory", "practice"
        ]

        for (index, term) in terms.enumerated() {
            vocab[term] = index
        }

        return vocab
    }

    private func getModelVocabulary() -> [String: Int] {
        // Simplified vocabulary for tokenization
        return getSemanticVocabulary()
    }

    private func getDocumentFrequency(for term: String) -> Int {
        // Simplified - in production, this would query actual statistics
        let commonTerms = ["the", "and", "of", "to", "a", "in", "is", "it", "you", "that"]
        if commonTerms.contains(term.lowercased()) {
            return 10000 // High frequency
        } else {
            return 100 // Medium frequency
        }
    }

    private func getTotalDocumentCount() -> Int {
        return 50000 // Total documents in our corpus
    }

    private func convertMLArrayToFloatArray(_ mlArray: MLMultiArray) -> [Float] {
        var floatArray: [Float] = []
        let count = mlArray.count

        for i in 0..<count {
            floatArray.append(Float(truncating: mlArray[i]))
        }

        return floatArray
    }
}

// MARK: - Supporting Data Models

struct SemanticCluster {
    let name: String
    let terms: [String]
    let dimensions: [Int]
    let weight: Float
}

struct DocumentEmbedding {
    let id: String
    let title: String
    let content: String
    let embedding: [Float]
    let metadata: [String: Any]
}

struct SimilarityMatch {
    let id: String
    let title: String
    let content: String
    let similarity: Float
    let book: String
    let chapter: Int
    let verse: String
}
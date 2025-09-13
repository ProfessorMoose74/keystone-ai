import Intents
import Foundation

class IntentHandler: INExtension {
    override func handler(for intent: INIntent) -> Any {
        switch intent {
        case is AskKeystoneIntent:
            return AskKeystoneIntentHandler()
        case is GetDailyWisdomIntent:
            return GetDailyWisdomIntentHandler()
        default:
            fatalError("Unhandled intent type: \(intent)")
        }
    }
}

// MARK: - Ask Keystone Intent Handler
class AskKeystoneIntentHandler: NSObject, AskKeystoneIntentHandling {

    func handle(intent: AskKeystoneIntent, completion: @escaping (AskKeystoneIntentResponse) -> Void) {
        guard let question = intent.question, !question.isEmpty else {
            completion(AskKeystoneIntentResponse(code: .failure, userActivity: nil))
            return
        }

        let context = intent.context?.rawValue ?? "general"

        // Use local model for Siri requests to ensure quick response
        Task {
            do {
                let localModelService = LocalModelService()
                let request = ChatRequest(
                    message: question,
                    conversationId: nil,
                    contextType: context,
                    includeSources: true
                )

                let response = try await localModelService.processQuery(request)

                let intentResponse = AskKeystoneIntentResponse(code: .success, userActivity: nil)
                intentResponse.response = response.response
                intentResponse.sourcesCount = NSNumber(value: response.citations.count)

                completion(intentResponse)

            } catch {
                let intentResponse = AskKeystoneIntentResponse(code: .failure, userActivity: nil)
                intentResponse.response = "I apologize, but I'm having trouble accessing my knowledge right now. Please try again later."
                completion(intentResponse)
            }
        }
    }

    func resolveQuestion(for intent: AskKeystoneIntent, with completion: @escaping (INStringResolutionResult) -> Void) {
        guard let question = intent.question, !question.isEmpty else {
            completion(INStringResolutionResult.needsValue())
            return
        }

        completion(INStringResolutionResult.success(with: question))
    }

    func resolveContext(for intent: AskKeystoneIntent, with completion: @escaping (WisdomContextResolutionResult) -> Void) {
        let context = intent.context ?? .general
        completion(WisdomContextResolutionResult.success(with: context))
    }
}

// MARK: - Daily Wisdom Intent Handler
class GetDailyWisdomIntentHandler: NSObject, GetDailyWisdomIntentHandling {

    func handle(intent: GetDailyWisdomIntent, completion: @escaping (GetDailyWisdomIntentResponse) -> Void) {
        Task {
            let dailyWisdom = await getDailyWisdom()

            let intentResponse = GetDailyWisdomIntentResponse(code: .success, userActivity: nil)
            intentResponse.dailyWisdom = dailyWisdom.wisdom
            intentResponse.scriptureReference = dailyWisdom.reference

            completion(intentResponse)
        }
    }

    private func getDailyWisdom() async -> (wisdom: String, reference: String) {
        // Get daily wisdom based on Ethiopian Orthodox liturgical calendar
        let calendar = Calendar.current
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: Date()) ?? 1

        let dailyWisdomList = [
            (wisdom: "Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.", reference: "Proverbs 3:5-6"),
            (wisdom: "The fear of the Lord is the beginning of wisdom, and knowledge of the Holy One is understanding.", reference: "Proverbs 9:10"),
            (wisdom: "For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, to give you hope and a future.", reference: "Jeremiah 29:11"),
            (wisdom: "Cast all your anxiety on him because he cares for you.", reference: "1 Peter 5:7"),
            (wisdom: "And we know that in all things God works for the good of those who love him, who have been called according to his purpose.", reference: "Romans 8:28"),
            (wisdom: "Be strong and courageous. Do not be afraid or terrified because of them, for the Lord your God goes with you; he will never leave you nor forsake you.", reference: "Deuteronomy 31:6"),
            (wisdom: "The Lord is my shepherd, I lack nothing. He makes me lie down in green pastures, he leads me beside quiet waters, he refreshes my soul.", reference: "Psalm 23:1-3"),
            (wisdom: "Rejoice always, pray continually, give thanks in all circumstances; for this is God's will for you in Christ Jesus.", reference: "1 Thessalonians 5:16-18"),
            (wisdom: "But seek first his kingdom and his righteousness, and all these things will be given to you as well.", reference: "Matthew 6:33"),
            (wisdom: "I can do all this through him who gives me strength.", reference: "Philippians 4:13")
        ]

        let index = (dayOfYear - 1) % dailyWisdomList.count
        return dailyWisdomList[index]
    }
}

// MARK: - Siri Shortcuts Support
extension IntentHandler {

    static func donateShortcuts() {
        // Donate common interactions to Siri for suggestions

        // Ask about biblical wisdom
        let askBiblicalIntent = AskKeystoneIntent()
        askBiblicalIntent.question = "What does the Bible say about forgiveness?"
        askBiblicalIntent.context = .personal
        askBiblicalIntent.suggestedInvocationPhrase = "Ask Keystone about forgiveness"

        let askBiblicalInteraction = INInteraction(intent: askBiblicalIntent, response: nil)
        askBiblicalInteraction.donate { error in
            if let error = error {
                print("Failed to donate biblical shortcut: \(error)")
            }
        }

        // Ask about constitutional principles
        let askConstitutionalIntent = AskKeystoneIntent()
        askConstitutionalIntent.question = "What do the founding fathers say about limited government?"
        askConstitutionalIntent.context = .policy
        askConstitutionalIntent.suggestedInvocationPhrase = "Ask Keystone about government"

        let askConstitutionalInteraction = INInteraction(intent: askConstitutionalIntent, response: nil)
        askConstitutionalInteraction.donate { error in
            if let error = error {
                print("Failed to donate constitutional shortcut: \(error)")
            }
        }

        // Ask about economic principles
        let askEconomicIntent = AskKeystoneIntent()
        askEconomicIntent.question = "What does Austrian economics teach about inflation?"
        askEconomicIntent.context = .general
        askEconomicIntent.suggestedInvocationPhrase = "Ask Keystone about economics"

        let askEconomicInteraction = INInteraction(intent: askEconomicIntent, response: nil)
        askEconomicInteraction.donate { error in
            if let error = error {
                print("Failed to donate economic shortcut: \(error)")
            }
        }

        // Daily wisdom
        let dailyWisdomIntent = GetDailyWisdomIntent()
        dailyWisdomIntent.suggestedInvocationPhrase = "Get my daily wisdom"

        let dailyWisdomInteraction = INInteraction(intent: dailyWisdomIntent, response: nil)
        dailyWisdomInteraction.donate { error in
            if let error = error {
                print("Failed to donate daily wisdom shortcut: \(error)")
            }
        }
    }
}

// MARK: - Voice Shortcuts for Common Questions
struct VoiceShortcuts {
    static let commonQuestions = [
        "What does the Bible say about money?",
        "How should Christians view government?",
        "What is biblical leadership?",
        "How do I make difficult decisions?",
        "What does scripture say about work?",
        "How should I handle conflict?",
        "What is true freedom?",
        "How do I find my purpose?",
        "What does the Bible teach about family?",
        "How should Christians engage in politics?"
    ]

    static let contextualPhrases = [
        "Ask Keystone about biblical wisdom",
        "Get constitutional guidance from Keystone",
        "Ask Keystone for economic principles",
        "Get daily wisdom from Keystone",
        "Ask Keystone AI for guidance",
        "Get biblical perspective from Keystone",
        "Ask about founding fathers principles",
        "Get Austrian economics insight"
    ]
}
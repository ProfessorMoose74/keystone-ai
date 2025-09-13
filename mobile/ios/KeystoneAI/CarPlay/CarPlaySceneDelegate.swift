import CarPlay
import UIKit

class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {

    var interfaceController: CPInterfaceController?
    private let carPlayManager = CarPlayManager()

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                didConnect interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController

        // Set up the main CarPlay interface
        setupCarPlayInterface()
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        self.interfaceController = nil
    }

    private func setupCarPlayInterface() {
        guard let interfaceController = interfaceController else { return }

        // Create the main tab bar template
        let mainTemplate = createMainTemplate()
        interfaceController.setRootTemplate(mainTemplate, animated: true)
    }

    private func createMainTemplate() -> CPTabBarTemplate {
        let quickWisdomTab = CPListTemplate(
            title: "Quick Wisdom",
            sections: [createQuickWisdomSection()]
        )
        quickWisdomTab.tabImage = UIImage(systemName: "lightbulb.fill")
        quickWisdomTab.tabTitle = "Wisdom"

        let dailyVerseTab = CPListTemplate(
            title: "Daily Verse",
            sections: [createDailyVerseSection()]
        )
        dailyVerseTab.tabImage = UIImage(systemName: "book.fill")
        dailyVerseTab.tabTitle = "Daily"

        let favoritesTab = CPListTemplate(
            title: "Favorites",
            sections: [createFavoritesSection()]
        )
        favoritesTab.tabImage = UIImage(systemName: "heart.fill")
        favoritesTab.tabTitle = "Favorites"

        return CPTabBarTemplate(templates: [quickWisdomTab, dailyVerseTab, favoritesTab])
    }

    private func createQuickWisdomSection() -> CPListSection {
        let quickTopics = [
            ("Biblical Guidance", "What does the Bible say about making good decisions?"),
            ("Work Wisdom", "How should I approach my work according to scripture?"),
            ("Family Values", "What does the Bible teach about family relationships?"),
            ("Financial Wisdom", "What are biblical principles for managing money?"),
            ("Leadership", "How should I lead others according to biblical principles?"),
            ("Patience", "How can I develop patience in difficult situations?")
        ]

        let items = quickTopics.map { topic, question in
            CPListItem(text: topic, detailText: "Tap for biblical wisdom") { [weak self] _, completion in
                self?.handleQuickWisdomRequest(question: question, completion: completion)
            }
        }

        return CPListSection(items: items, header: "Quick Topics", sectionIndexTitle: nil)
    }

    private func createDailyVerseSection() -> CPListSection {
        let dailyWisdom = carPlayManager.getDailyWisdom()

        let dailyItem = CPListItem(
            text: "Today's Wisdom",
            detailText: dailyWisdom.reference
        ) { [weak self] _, completion in
            self?.handleDailyWisdomRequest(completion: completion)
        }

        let reflectionItem = CPListItem(
            text: "Reflection Question",
            detailText: "How can I apply today's wisdom?"
        ) { [weak self] _, completion in
            self?.handleReflectionRequest(completion: completion)
        }

        return CPListSection(items: [dailyItem, reflectionItem], header: "Daily Inspiration", sectionIndexTitle: nil)
    }

    private func createFavoritesSection() -> CPListSection {
        let favoriteWisdom = [
            ("Trust in the Lord", "Proverbs 3:5-6"),
            ("God's Plans", "Jeremiah 29:11"),
            ("Strength in Him", "Philippians 4:13"),
            ("Cast Your Anxieties", "1 Peter 5:7"),
            ("Good Works Together", "Romans 8:28")
        ]

        let items = favoriteWisdom.map { title, reference in
            CPListItem(text: title, detailText: reference) { [weak self] _, completion in
                self?.handleFavoriteWisdomRequest(reference: reference, completion: completion)
            }
        }

        return CPListSection(items: items, header: "Favorite Verses", sectionIndexTitle: nil)
    }

    private func handleQuickWisdomRequest(question: String, completion: @escaping () -> Void) {
        Task {
            let wisdom = await carPlayManager.getWisdomFor(question: question)
            await MainActor.run {
                self.showWisdomResponse(wisdom)
                completion()
            }
        }
    }

    private func handleDailyWisdomRequest(completion: @escaping () -> Void) {
        let dailyWisdom = carPlayManager.getDailyWisdom()
        showDailyWisdomResponse(dailyWisdom)
        completion()
    }

    private func handleReflectionRequest(completion: @escaping () -> Void) {
        let reflection = carPlayManager.getReflectionPrompt()
        showReflectionResponse(reflection)
        completion()
    }

    private func handleFavoriteWisdomRequest(reference: String, completion: @escaping () -> Void) {
        let wisdom = carPlayManager.getWisdomForReference(reference)
        showWisdomResponse(wisdom)
        completion()
    }

    private func showWisdomResponse(_ wisdom: String) {
        let alertTemplate = CPAlertTemplate(
            titleVariants: ["Biblical Wisdom"],
            actions: [
                CPAlertAction(title: "Listen", style: .default) { _ in
                    // Use text-to-speech to read the wisdom
                    self.carPlayManager.speakWisdom(wisdom)
                },
                CPAlertAction(title: "Done", style: .cancel) { _ in
                    // Dismiss alert
                }
            ]
        )

        // Limit text for CarPlay display
        let displayText = String(wisdom.prefix(200)) + (wisdom.count > 200 ? "..." : "")
        alertTemplate.message = displayText

        interfaceController?.presentTemplate(alertTemplate, animated: true)
    }

    private func showDailyWisdomResponse(_ dailyWisdom: (wisdom: String, reference: String)) {
        let alertTemplate = CPAlertTemplate(
            titleVariants: ["Today's Wisdom"],
            actions: [
                CPAlertAction(title: "Listen", style: .default) { _ in
                    let fullText = "\(dailyWisdom.wisdom) From \(dailyWisdom.reference)"
                    self.carPlayManager.speakWisdom(fullText)
                },
                CPAlertAction(title: "Done", style: .cancel) { _ in
                    // Dismiss alert
                }
            ]
        )

        let displayText = String(dailyWisdom.wisdom.prefix(180)) + (dailyWisdom.wisdom.count > 180 ? "..." : "")
        alertTemplate.message = "\(displayText)\n\n— \(dailyWisdom.reference)"

        interfaceController?.presentTemplate(alertTemplate, animated: true)
    }

    private func showReflectionResponse(_ reflection: String) {
        let alertTemplate = CPAlertTemplate(
            titleVariants: ["Reflection"],
            actions: [
                CPAlertAction(title: "Listen", style: .default) { _ in
                    self.carPlayManager.speakWisdom(reflection)
                },
                CPAlertAction(title: "Done", style: .cancel) { _ in
                    // Dismiss alert
                }
            ]
        )

        alertTemplate.message = reflection

        interfaceController?.presentTemplate(alertTemplate, animated: true)
    }
}

// MARK: - CarPlay Manager
class CarPlayManager {
    private let speechSynthesizer = AVSpeechSynthesizer()

    func getDailyWisdom() -> (wisdom: String, reference: String) {
        let calendar = Calendar.current
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: Date()) ?? 1

        let dailyWisdomList = [
            (wisdom: "Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.", reference: "Proverbs 3:5-6"),
            (wisdom: "The fear of the Lord is the beginning of wisdom, and knowledge of the Holy One is understanding.", reference: "Proverbs 9:10"),
            (wisdom: "For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, to give you hope and a future.", reference: "Jeremiah 29:11"),
            (wisdom: "Cast all your anxiety on him because he cares for you.", reference: "1 Peter 5:7"),
            (wisdom: "And we know that in all things God works for the good of those who love him, who have been called according to his purpose.", reference: "Romans 8:28")
        ]

        let index = (dayOfYear - 1) % dailyWisdomList.count
        return dailyWisdomList[index]
    }

    func getWisdomFor(question: String) async -> String {
        // Provide quick, safe-driving appropriate wisdom
        switch question.lowercased() {
        case let q where q.contains("decision"):
            return "Trust in the Lord with all your heart and lean not on your own understanding. In all your ways submit to him, and he will make your paths straight. - Proverbs 3:5-6"

        case let q where q.contains("work"):
            return "Whatever you do, work heartily, as for the Lord and not for men, knowing that from the Lord you will receive the inheritance as your reward. - Colossians 3:23-24"

        case let q where q.contains("family"):
            return "Honor your father and mother, and love your neighbor as yourself. These are the greatest commandments. - Matthew 22:37-39"

        case let q where q.contains("money") || q.contains("financial"):
            return "For the love of money is a root of all kinds of evils. Be content with what you have, for he has said, 'I will never leave you nor forsake you.' - 1 Timothy 6:10, Hebrews 13:5"

        case let q where q.contains("leadership") || q.contains("lead"):
            return "Whoever wants to become great among you must be your servant, and whoever wants to be first must be slave of all. - Mark 10:43-44"

        case let q where q.contains("patience"):
            return "Be still before the Lord and wait patiently for him. The Lord is good to those who wait for him, to the soul who seeks him. - Psalm 37:7, Lamentations 3:25"

        default:
            return "The Lord is my shepherd; I shall not want. He makes me lie down in green pastures. He leads me beside still waters. He restores my soul. - Psalm 23:1-3"
        }
    }

    func getWisdomForReference(_ reference: String) -> String {
        let wisdomMap = [
            "Proverbs 3:5-6": "Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.",
            "Jeremiah 29:11": "For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, to give you hope and a future.",
            "Philippians 4:13": "I can do all this through him who gives me strength.",
            "1 Peter 5:7": "Cast all your anxiety on him because he cares for you.",
            "Romans 8:28": "And we know that in all things God works for the good of those who love him, who have been called according to his purpose."
        ]

        return wisdomMap[reference] ?? "The Lord is good to those who wait for him."
    }

    func getReflectionPrompt() -> String {
        let prompts = [
            "How can I show God's love in my interactions today?",
            "What am I truly grateful for in this moment?",
            "How can I be a blessing to someone today?",
            "What would it look like to trust God more fully?",
            "How can I use my time and talents to serve others?"
        ]

        return prompts.randomElement() ?? prompts[0]
    }

    func speakWisdom(_ text: String) {
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.4 // Slower for driving safety
        utterance.volume = 0.8

        speechSynthesizer.speak(utterance)
    }
}
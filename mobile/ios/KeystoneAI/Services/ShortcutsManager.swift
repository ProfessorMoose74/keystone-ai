import Foundation
import Intents
import IntentsUI

@MainActor
class ShortcutsManager: ObservableObject {
    @Published var suggestedShortcuts: [INVoiceShortcut] = []
    @Published var isSetupComplete = false

    init() {
        setupShortcuts()
    }

    func setupShortcuts() {
        // Donate common interactions to Siri
        donateCommonInteractions()

        // Check for existing shortcuts
        INVoiceShortcutCenter.shared.getAllVoiceShortcuts { [weak self] shortcuts, error in
            DispatchQueue.main.async {
                if let shortcuts = shortcuts {
                    self?.suggestedShortcuts = shortcuts
                }
                self?.isSetupComplete = true
            }
        }
    }

    private func donateCommonInteractions() {
        let commonInteractions = createCommonInteractions()

        for interaction in commonInteractions {
            interaction.donate { error in
                if let error = error {
                    print("Failed to donate interaction: \(error)")
                }
            }
        }
    }

    private func createCommonInteractions() -> [INInteraction] {
        var interactions: [INInteraction] = []

        // Daily wisdom shortcut
        let dailyWisdomIntent = GetDailyWisdomIntent()
        dailyWisdomIntent.suggestedInvocationPhrase = "Get my daily wisdom from Keystone"
        let dailyWisdomInteraction = INInteraction(intent: dailyWisdomIntent, response: nil)
        interactions.append(dailyWisdomInteraction)

        // Common question shortcuts
        let commonQuestions = [
            ("What does the Bible say about forgiveness?", "Ask Keystone about forgiveness", WisdomContext.personal),
            ("How should Christians view money?", "Ask Keystone about money", WisdomContext.personal),
            ("What do the founding fathers say about freedom?", "Ask Keystone about freedom", WisdomContext.policy),
            ("How does Austrian economics view inflation?", "Ask Keystone about inflation", WisdomContext.general),
            ("What is biblical leadership?", "Ask Keystone about leadership", WisdomContext.personal),
            ("How should I make difficult decisions?", "Get wisdom for decisions", WisdomContext.personal),
            ("What does scripture teach about work?", "Ask Keystone about work", WisdomContext.personal),
            ("How should Christians engage in politics?", "Ask Keystone about politics", WisdomContext.policy)
        ]

        for (question, phrase, context) in commonQuestions {
            let intent = AskKeystoneIntent()
            intent.question = question
            intent.context = context
            intent.suggestedInvocationPhrase = phrase

            let interaction = INInteraction(intent: intent, response: nil)
            interactions.append(interaction)
        }

        return interactions
    }

    func addVoiceShortcut(for intent: INIntent, completion: @escaping (Bool) -> Void) {
        let shortcut = INShortcut(intent: intent)

        let viewController = INUIAddVoiceShortcutViewController(shortcut: shortcut)
        viewController.delegate = VoiceShortcutDelegate { success in
            completion(success)
        }

        // Present the view controller
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first,
           let rootViewController = window.rootViewController {
            rootViewController.present(viewController, animated: true)
        }
    }

    func suggestShortcuts() -> [SuggestedShortcut] {
        return [
            SuggestedShortcut(
                title: "Daily Wisdom",
                description: "Get your daily biblical wisdom",
                phrase: "Get my daily wisdom",
                intent: GetDailyWisdomIntent()
            ),
            SuggestedShortcut(
                title: "Ask About Forgiveness",
                description: "Biblical guidance on forgiveness",
                phrase: "Ask Keystone about forgiveness",
                intent: createAskIntent("What does the Bible say about forgiveness?", .personal)
            ),
            SuggestedShortcut(
                title: "Constitutional Wisdom",
                description: "Founding fathers' principles",
                phrase: "Ask Keystone about the Constitution",
                intent: createAskIntent("What do the founding fathers teach about limited government?", .policy)
            ),
            SuggestedShortcut(
                title: "Economic Principles",
                description: "Free market guidance",
                phrase: "Ask Keystone about economics",
                intent: createAskIntent("What does Austrian economics teach about free markets?", .general)
            ),
            SuggestedShortcut(
                title: "Decision Making",
                description: "Biblical wisdom for tough choices",
                phrase: "Help me make this decision",
                intent: createAskIntent("How should I make difficult decisions according to biblical principles?", .personal)
            )
        ]
    }

    private func createAskIntent(_ question: String, _ context: WisdomContext) -> AskKeystoneIntent {
        let intent = AskKeystoneIntent()
        intent.question = question
        intent.context = context
        return intent
    }
}

struct SuggestedShortcut: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let phrase: String
    let intent: INIntent
}

class VoiceShortcutDelegate: NSObject, INUIAddVoiceShortcutViewControllerDelegate {
    let completion: (Bool) -> Void

    init(completion: @escaping (Bool) -> Void) {
        self.completion = completion
        super.init()
    }

    func addVoiceShortcutViewController(_ controller: INUIAddVoiceShortcutViewController, didFinishWith voiceShortcut: INVoiceShortcut?, error: Error?) {
        controller.dismiss(animated: true) {
            self.completion(voiceShortcut != nil && error == nil)
        }
    }

    func addVoiceShortcutViewControllerDidCancel(_ controller: INUIAddVoiceShortcutViewController) {
        controller.dismiss(animated: true) {
            self.completion(false)
        }
    }
}

// MARK: - Contextual Suggestions
extension ShortcutsManager {

    func suggestContextualShortcuts(for currentContext: String) -> [SuggestedShortcut] {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: Date())

        switch hour {
        case 6...9: // Morning
            return morningShortcuts()
        case 10...16: // Work day
            return workDayShortcuts()
        case 17...21: // Evening
            return eveningShortcuts()
        default: // Night
            return nightShortcuts()
        }
    }

    private func morningShortcuts() -> [SuggestedShortcut] {
        return [
            SuggestedShortcut(
                title: "Morning Wisdom",
                description: "Start your day with biblical guidance",
                phrase: "Good morning Keystone",
                intent: createAskIntent("Give me wisdom for starting my day well", .personal)
            ),
            SuggestedShortcut(
                title: "Daily Strength",
                description: "Scripture for strength and courage",
                phrase: "Give me strength for today",
                intent: createAskIntent("What does the Bible say about finding strength for the day?", .personal)
            )
        ]
    }

    private func workDayShortcuts() -> [SuggestedShortcut] {
        return [
            SuggestedShortcut(
                title: "Work Wisdom",
                description: "Biblical principles for work",
                phrase: "Ask Keystone about work",
                intent: createAskIntent("What does scripture teach about work and diligence?", .personal)
            ),
            SuggestedShortcut(
                title: "Leadership Guidance",
                description: "Biblical leadership principles",
                phrase: "Ask about biblical leadership",
                intent: createAskIntent("What does the Bible teach about godly leadership?", .personal)
            )
        ]
    }

    private func eveningShortcuts() -> [SuggestedShortcut] {
        return [
            SuggestedShortcut(
                title: "Reflection",
                description: "Evening reflection and gratitude",
                phrase: "Help me reflect on today",
                intent: createAskIntent("What does the Bible say about reflection and gratitude?", .personal)
            )
        ]
    }

    private func nightShortcuts() -> [SuggestedShortcut] {
        return [
            SuggestedShortcut(
                title: "Peace for Sleep",
                description: "Biblical comfort for rest",
                phrase: "Give me peace for sleep",
                intent: createAskIntent("What does scripture say about finding peace and rest?", .personal)
            )
        ]
    }
}
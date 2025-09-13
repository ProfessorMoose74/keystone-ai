import WidgetKit
import SwiftUI
import Intents

// MARK: - Widget Bundle

@main
struct KeystoneWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyWisdomWidget()
        QuickWisdomWidget()
        PrincipleTrackerWidget()
        StreakWidget()
        WisdomSearchWidget()
    }
}

// MARK: - Daily Wisdom Widget

struct DailyWisdomWidget: Widget {
    let kind: String = "DailyWisdomWidget"

    var body: some WidgetConfiguration {
        IntentConfiguration(kind: kind, intent: DailyWisdomIntent.self, provider: DailyWisdomProvider()) { entry in
            DailyWisdomEntryView(entry: entry)
        }
        .configurationDisplayName("Daily Wisdom")
        .description("Start each day with biblical wisdom and constitutional principles.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct DailyWisdomEntry: TimelineEntry {
    let date: Date
    let wisdom: DailyWisdom
    let relevance: Double
}

struct DailyWisdomProvider: IntentTimelineProvider {
    func placeholder(in context: Context) -> DailyWisdomEntry {
        DailyWisdomEntry(
            date: Date(),
            wisdom: DailyWisdom.placeholder,
            relevance: 1.0
        )
    }

    func getSnapshot(for configuration: DailyWisdomIntent, in context: Context, completion: @escaping (DailyWisdomEntry) -> ()) {
        let entry = DailyWisdomEntry(
            date: Date(),
            wisdom: DailyWisdom.sample,
            relevance: 0.95
        )
        completion(entry)
    }

    func getTimeline(for configuration: DailyWisdomIntent, in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        Task {
            let entry = await generateDailyWisdomEntry(for: configuration)

            // Update timeline at midnight
            let calendar = Calendar.current
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
            let startOfTomorrow = calendar.startOfDay(for: tomorrow)

            let timeline = Timeline(entries: [entry], policy: .after(startOfTomorrow))
            completion(timeline)
        }
    }

    private func generateDailyWisdomEntry(for configuration: DailyWisdomIntent) async -> DailyWisdomEntry {
        let wisdomGenerator = WisdomGenerator.shared
        let userContext = await UserContextProvider.getCurrentContext()

        let wisdom = await wisdomGenerator.generateDailyWisdom(
            category: configuration.category ?? .general,
            userContext: userContext
        )

        return DailyWisdomEntry(
            date: Date(),
            wisdom: wisdom,
            relevance: wisdom.relevanceScore
        )
    }
}

struct DailyWisdomEntryView: View {
    var entry: DailyWisdomEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallDailyWisdomView(entry: entry)
        case .systemMedium:
            MediumDailyWisdomView(entry: entry)
        case .systemLarge:
            LargeDailyWisdomView(entry: entry)
        default:
            SmallDailyWisdomView(entry: entry)
        }
    }
}

struct SmallDailyWisdomView: View {
    let entry: DailyWisdomEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.yellow)
                Text("Daily Wisdom")
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
            }

            Text(entry.wisdom.shortText)
                .font(.caption)
                .lineLimit(4)
                .foregroundColor(.primary)

            Spacer()

            Text(entry.wisdom.shortReference)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.all, 12)
        .background(LinearGradient(
            colors: [.blue.opacity(0.1), .purple.opacity(0.05)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        ))
    }
}

struct MediumDailyWisdomView: View {
    let entry: DailyWisdomEntry

    var body: some View {
        HStack(spacing: 12) {
            VStack {
                Image(systemName: "key.horizontal.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.blue)

                Text("\(Calendar.current.component(.day, from: entry.date))")
                    .font(.title2)
                    .fontWeight(.bold)

                Text(Calendar.current.shortWeekdaySymbols[Calendar.current.component(.weekday, from: entry.date) - 1])
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(width: 60)

            VStack(alignment: .leading, spacing: 6) {
                Text("Daily Wisdom")
                    .font(.headline)
                    .foregroundColor(.primary)

                Text(entry.wisdom.mediumText)
                    .font(.subheadline)
                    .lineLimit(3)
                    .foregroundColor(.primary)

                Spacer()

                HStack {
                    Text(entry.wisdom.reference)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    Image(systemName: "arrow.right.circle.fill")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
        }
        .padding(.all, 16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(
                    colors: [.white, .blue.opacity(0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
        )
    }
}

struct LargeDailyWisdomView: View {
    let entry: DailyWisdomEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading) {
                    Text("Daily Wisdom")
                        .font(.title2)
                        .fontWeight(.bold)

                    Text(entry.date, style: .date)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "key.horizontal.fill")
                    .font(.title)
                    .foregroundColor(.blue)
            }

            Divider()

            // Main wisdom content
            VStack(alignment: .leading, spacing: 8) {
                Text(entry.wisdom.fullText)
                    .font(.body)
                    .lineLimit(4)
                    .foregroundColor(.primary)

                Text("— \(entry.wisdom.reference)")
                    .font(.caption)
                    .fontStyle(.italic)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Action buttons
            HStack {
                Label("Reflect", systemImage: "heart")
                    .font(.caption)
                    .foregroundColor(.blue)

                Spacer()

                Label("Share", systemImage: "square.and.arrow.up")
                    .font(.caption)
                    .foregroundColor(.blue)

                Spacer()

                Label("More", systemImage: "ellipsis")
                    .font(.caption)
                    .foregroundColor(.blue)
            }
        }
        .padding(.all, 16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(
                    colors: [.white, .blue.opacity(0.03)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
        )
    }
}

// MARK: - Quick Wisdom Widget

struct QuickWisdomWidget: Widget {
    let kind: String = "QuickWisdomWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickWisdomProvider()) { entry in
            QuickWisdomEntryView(entry: entry)
        }
        .configurationDisplayName("Quick Wisdom")
        .description("Quick access to wisdom categories.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct QuickWisdomEntry: TimelineEntry {
    let date: Date
    let categories: [WisdomCategory]
}

struct QuickWisdomProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickWisdomEntry {
        QuickWisdomEntry(date: Date(), categories: WisdomCategory.popular)
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickWisdomEntry) -> ()) {
        completion(QuickWisdomEntry(date: Date(), categories: WisdomCategory.popular))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let entry = QuickWisdomEntry(date: Date(), categories: WisdomCategory.popular)
        let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(3600)))
        completion(timeline)
    }
}

struct QuickWisdomEntryView: View {
    var entry: QuickWisdomEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemMedium:
            MediumQuickWisdomView(entry: entry)
        case .systemLarge:
            LargeQuickWisdomView(entry: entry)
        default:
            MediumQuickWisdomView(entry: entry)
        }
    }
}

struct MediumQuickWisdomView: View {
    let entry: QuickWisdomEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Wisdom")
                .font(.headline)
                .foregroundColor(.primary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                ForEach(entry.categories.prefix(4)) { category in
                    Link(destination: category.deepLinkURL) {
                        VStack {
                            Image(systemName: category.icon)
                                .font(.title3)
                                .foregroundColor(.white)

                            Text(category.name)
                                .font(.caption)
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        .frame(height: 40)
                        .frame(maxWidth: .infinity)
                        .background(category.color)
                        .cornerRadius(8)
                    }
                }
            }
        }
        .padding(.all, 12)
    }
}

// MARK: - Streak Widget

struct StreakWidget: Widget {
    let kind: String = "StreakWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StreakProvider()) { entry in
            StreakEntryView(entry: entry)
        }
        .configurationDisplayName("Wisdom Streak")
        .description("Track your daily wisdom reading streak.")
        .supportedFamilies([.systemSmall])
    }
}

struct StreakEntry: TimelineEntry {
    let date: Date
    let currentStreak: Int
    let longestStreak: Int
    let todayCompleted: Bool
}

struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: Date(), currentStreak: 7, longestStreak: 30, todayCompleted: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> ()) {
        Task {
            let streakData = await StreakTracker.shared.getCurrentStreak()
            let entry = StreakEntry(
                date: Date(),
                currentStreak: streakData.current,
                longestStreak: streakData.longest,
                todayCompleted: streakData.todayCompleted
            )
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        Task {
            let streakData = await StreakTracker.shared.getCurrentStreak()
            let entry = StreakEntry(
                date: Date(),
                currentStreak: streakData.current,
                longestStreak: streakData.longest,
                todayCompleted: streakData.todayCompleted
            )

            let timeline = Timeline(entries: [entry], policy: .after(Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))))
            completion(timeline)
        }
    }
}

struct StreakEntryView: View {
    var entry: StreakEntry

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Image(systemName: "flame.fill")
                    .foregroundColor(entry.todayCompleted ? .orange : .gray)
                Text("Streak")
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
            }

            Text("\(entry.currentStreak)")
                .font(.title)
                .fontWeight(.bold)
                .foregroundColor(entry.todayCompleted ? .orange : .gray)

            Text("days")
                .font(.caption2)
                .foregroundColor(.secondary)

            Spacer()

            HStack {
                Text("Best: \(entry.longestStreak)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()

                if !entry.todayCompleted {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
        }
        .padding(.all, 12)
        .background(
            LinearGradient(
                colors: entry.todayCompleted
                    ? [.orange.opacity(0.1), .yellow.opacity(0.05)]
                    : [.gray.opacity(0.1), .gray.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

// MARK: - Data Models

struct DailyWisdom {
    let shortText: String
    let mediumText: String
    let fullText: String
    let reference: String
    let shortReference: String
    let category: WisdomCategory
    let relevanceScore: Double

    static let placeholder = DailyWisdom(
        shortText: "Trust in the Lord...",
        mediumText: "Trust in the Lord with all your heart and lean not on your own understanding.",
        fullText: "Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.",
        reference: "Proverbs 3:5-6",
        shortReference: "Prov 3:5-6",
        category: WisdomCategory.biblical,
        relevanceScore: 1.0
    )

    static let sample = DailyWisdom(
        shortText: "Cast all your anxiety on him because he cares for you.",
        mediumText: "Cast all your anxiety on him because he cares for you. Find peace in God's loving care.",
        fullText: "Cast all your anxiety on him because he cares for you. Humble yourselves, therefore, under God's mighty hand, that he may lift you up in due time.",
        reference: "1 Peter 5:7",
        shortReference: "1 Pet 5:7",
        category: WisdomCategory.biblical,
        relevanceScore: 0.95
    )
}

struct WisdomCategory: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let color: Color
    let deepLinkURL: URL

    static let biblical = WisdomCategory(
        name: "Biblical",
        icon: "book.fill",
        color: .blue,
        deepLinkURL: URL(string: "keystoneai://wisdom/biblical")!
    )

    static let constitutional = WisdomCategory(
        name: "Constitutional",
        icon: "flag.fill",
        color: .red,
        deepLinkURL: URL(string: "keystoneai://wisdom/constitutional")!
    )

    static let economic = WisdomCategory(
        name: "Economic",
        icon: "chart.line.uptrend.xyaxis",
        color: .green,
        deepLinkURL: URL(string: "keystoneai://wisdom/economic")!
    )

    static let personal = WisdomCategory(
        name: "Personal",
        icon: "person.fill",
        color: .purple,
        deepLinkURL: URL(string: "keystoneai://wisdom/personal")!
    )

    static let popular: [WisdomCategory] = [biblical, constitutional, economic, personal]
}

// MARK: - Supporting Services

class WisdomGenerator {
    static let shared = WisdomGenerator()

    func generateDailyWisdom(category: WisdomCategory, userContext: UserContext) async -> DailyWisdom {
        // Implementation would use AI to generate contextual wisdom
        return DailyWisdom.sample
    }
}

class UserContextProvider {
    static func getCurrentContext() async -> UserContext {
        // Implementation would gather user context
        return UserContext(
            currentLocation: nil,
            currentActivity: .unknown,
            timeOfDay: .morning,
            dayOfWeek: Calendar.current.component(.weekday, from: Date()),
            recentAppUsage: AppUsagePattern(),
            stressLevel: .low,
            preferredName: nil,
            currentLifeChallenge: nil
        )
    }
}

class StreakTracker {
    static let shared = StreakTracker()

    func getCurrentStreak() async -> (current: Int, longest: Int, todayCompleted: Bool) {
        // Implementation would track user's daily wisdom reading streak
        return (current: 7, longest: 30, todayCompleted: true)
    }
}

// MARK: - Principle Tracker Widget

struct PrincipleTrackerWidget: Widget {
    let kind: String = "PrincipleTrackerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrincipleTrackerProvider()) { entry in
            PrincipleTrackerEntryView(entry: entry)
        }
        .configurationDisplayName("Principle Tracker")
        .description("Track your daily application of biblical and constitutional principles.")
        .supportedFamilies([.systemMedium])
    }
}

struct PrincipleTrackerEntry: TimelineEntry {
    let date: Date
    let principles: [DailyPrinciple]
    let completionRate: Float
}

struct PrincipleTrackerProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrincipleTrackerEntry {
        PrincipleTrackerEntry(
            date: Date(),
            principles: DailyPrinciple.sample,
            completionRate: 0.75
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (PrincipleTrackerEntry) -> ()) {
        completion(PrincipleTrackerEntry(
            date: Date(),
            principles: DailyPrinciple.sample,
            completionRate: 0.75
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        Task {
            let principles = await PrincipleTrackingService.shared.getTodaysPrinciples()
            let completionRate = await PrincipleTrackingService.shared.getCompletionRate()

            let entry = PrincipleTrackerEntry(
                date: Date(),
                principles: principles,
                completionRate: completionRate
            )

            let timeline = Timeline(entries: [entry], policy: .after(Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))))
            completion(timeline)
        }
    }
}

struct PrincipleTrackerEntryView: View {
    var entry: PrincipleTrackerEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Daily Principles")
                        .font(.headline)
                        .fontWeight(.bold)

                    Text("\(Int(entry.completionRate * 100))% Complete")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                CircularProgressView(progress: entry.completionRate)
                    .frame(width: 40, height: 40)
            }

            VStack(spacing: 4) {
                ForEach(entry.principles.prefix(3)) { principle in
                    HStack {
                        Image(systemName: principle.isCompleted ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(principle.isCompleted ? .green : .gray)
                            .font(.caption)

                        Text(principle.title)
                            .font(.caption)
                            .lineLimit(1)
                            .strikethrough(principle.isCompleted)

                        Spacer()
                    }
                }
            }

            Spacer()
        }
        .padding(.all, 12)
        .background(
            LinearGradient(
                colors: [.blue.opacity(0.1), .green.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

struct CircularProgressView: View {
    let progress: Float

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.3), lineWidth: 3)

            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(Color.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut, value: progress)
        }
    }
}

// MARK: - Wisdom Search Widget

struct WisdomSearchWidget: Widget {
    let kind: String = "WisdomSearchWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WisdomSearchProvider()) { entry in
            WisdomSearchEntryView(entry: entry)
        }
        .configurationDisplayName("Wisdom Search")
        .description("Quick access to search biblical and constitutional wisdom.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct WisdomSearchEntry: TimelineEntry {
    let date: Date
    let recentSearches: [String]
    let popularQueries: [String]
    let suggestionOfTheDay: String
}

struct WisdomSearchProvider: TimelineProvider {
    func placeholder(in context: Context) -> WisdomSearchEntry {
        WisdomSearchEntry(
            date: Date(),
            recentSearches: ["Faith", "Constitution", "Economic freedom"],
            popularQueries: ["Prayer", "Liberty", "Wisdom"],
            suggestionOfTheDay: "What does the Bible say about leadership?"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (WisdomSearchEntry) -> ()) {
        completion(WisdomSearchEntry(
            date: Date(),
            recentSearches: ["Faith", "Constitution", "Economic freedom"],
            popularQueries: ["Prayer", "Liberty", "Wisdom"],
            suggestionOfTheDay: "What does the Bible say about leadership?"
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let entry = WisdomSearchEntry(
            date: Date(),
            recentSearches: UserDefaults.standard.stringArray(forKey: "recent_searches") ?? [],
            popularQueries: ["Faith and government", "Biblical economics", "Constitutional principles"],
            suggestionOfTheDay: generateDailySuggestion()
        )

        let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(3600)))
        completion(timeline)
    }

    private func generateDailySuggestion() -> String {
        let suggestions = [
            "What does the Bible say about stewardship?",
            "How do constitutional principles apply today?",
            "Biblical perspective on economic justice",
            "Wisdom for government leaders",
            "Faith and personal responsibility"
        ]
        return suggestions.randomElement() ?? suggestions[0]
    }
}

struct WisdomSearchEntryView: View {
    var entry: WisdomSearchEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWisdomSearchView(entry: entry)
        case .systemMedium:
            MediumWisdomSearchView(entry: entry)
        default:
            SmallWisdomSearchView(entry: entry)
        }
    }
}

struct SmallWisdomSearchView: View {
    let entry: WisdomSearchEntry

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.blue)
                Text("Search")
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
            }

            Link(destination: URL(string: "keystoneai://search")!) {
                VStack(spacing: 4) {
                    Image(systemName: "text.magnifyingglass")
                        .font(.title2)
                        .foregroundColor(.white)

                    Text("Search Wisdom")
                        .font(.caption)
                        .foregroundColor(.white)
                        .fontWeight(.medium)
                }
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                )
            }

            Spacer()

            Text("Today's Suggestion:")
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .padding(.all, 12)
    }
}

struct MediumWisdomSearchView: View {
    let entry: WisdomSearchEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.blue)
                Text("Wisdom Search")
                    .font(.headline)
                    .fontWeight(.bold)
                Spacer()
            }

            Link(destination: URL(string: "keystoneai://search")!) {
                HStack {
                    Image(systemName: "text.magnifyingglass")
                        .font(.title3)
                        .foregroundColor(.white)

                    Text("Search Biblical & Constitutional Wisdom")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)

                    Spacer()

                    Image(systemName: "arrow.right")
                        .foregroundColor(.white.opacity(0.8))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Suggestion of the Day:")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)

                Text(entry.suggestionOfTheDay)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(.all, 12)
        .background(Color.clear)
    }
}

// MARK: - Supporting Data Models

struct DailyPrinciple: Identifiable {
    let id = UUID()
    let title: String
    let category: String
    let description: String
    var isCompleted: Bool
    let importance: PrincipleImportance

    static let sample = [
        DailyPrinciple(title: "Practice gratitude", category: "Biblical", description: "Give thanks in all circumstances", isCompleted: true, importance: .high),
        DailyPrinciple(title: "Respect others' rights", category: "Constitutional", description: "Honor individual liberties", isCompleted: false, importance: .high),
        DailyPrinciple(title: "Exercise stewardship", category: "Economic", description: "Manage resources wisely", isCompleted: true, importance: .medium),
        DailyPrinciple(title: "Seek understanding", category: "Wisdom", description: "Listen before speaking", isCompleted: false, importance: .medium)
    ]
}

enum PrincipleImportance {
    case low, medium, high

    var color: Color {
        switch self {
        case .low: return .gray
        case .medium: return .blue
        case .high: return .red
        }
    }
}

// MARK: - Supporting Services

class PrincipleTrackingService {
    static let shared = PrincipleTrackingService()

    func getTodaysPrinciples() async -> [DailyPrinciple] {
        return DailyPrinciple.sample
    }

    func getCompletionRate() async -> Float {
        let completed = DailyPrinciple.sample.filter { $0.isCompleted }.count
        return Float(completed) / Float(DailyPrinciple.sample.count)
    }
}

// Widget Intent for configuration
class DailyWisdomIntent: INIntent {
    @NSManaged public var category: WisdomCategory?
}
import EventKit
import Foundation

@MainActor
class CalendarService: ObservableObject {
    @Published var isAuthorized = false
    @Published var contextualWisdom: [ContextualWisdom] = []
    @Published var upcomingEvents: [EKEvent] = []

    private let eventStore = EKEventStore()

    init() {
        checkAuthorizationStatus()
    }

    func requestAuthorization() async -> Bool {
        let status = await eventStore.requestAccess(to: .event)
        isAuthorized = status
        if isAuthorized {
            await loadUpcomingEvents()
            await generateContextualWisdom()
        }
        return status
    }

    private func checkAuthorizationStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        isAuthorized = (status == .authorized)

        if isAuthorized {
            Task {
                await loadUpcomingEvents()
                await generateContextualWisdom()
            }
        }
    }

    // MARK: - Calendar Events

    private func loadUpcomingEvents() async {
        guard isAuthorized else { return }

        let calendar = Calendar.current
        let now = Date()
        let endOfDay = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: now) ?? now
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let endOfWeek = calendar.date(byAdding: .day, value: 7, to: now)!

        // Today's remaining events
        let todayPredicate = eventStore.predicateForEvents(
            withStart: now,
            end: endOfDay,
            calendars: nil
        )

        // This week's events
        let weekPredicate = eventStore.predicateForEvents(
            withStart: startOfTomorrow,
            end: endOfWeek,
            calendars: nil
        )

        let todayEvents = eventStore.events(matching: todayPredicate)
        let weekEvents = eventStore.events(matching: weekPredicate)

        upcomingEvents = (todayEvents + weekEvents)
            .filter { !$0.isAllDay } // Focus on scheduled meetings/appointments
            .prefix(10) // Limit to 10 events
            .map { $0 }
    }

    // MARK: - Contextual Wisdom Generation

    private func generateContextualWisdom() async {
        guard isAuthorized else { return }

        var wisdom: [ContextualWisdom] = []

        for event in upcomingEvents.prefix(5) { // Analyze top 5 events
            let eventWisdom = await generateWisdomFor(event: event)
            if let eventWisdom = eventWisdom {
                wisdom.append(eventWisdom)
            }
        }

        // Add general daily wisdom if no specific events
        if wisdom.isEmpty {
            wisdom.append(generateDailyWisdom())
        }

        contextualWisdom = wisdom
    }

    private func generateWisdomFor(event: EKEvent) async -> ContextualWisdom? {
        let title = event.title?.lowercased() ?? ""
        let notes = event.notes?.lowercased() ?? ""
        let eventText = "\(title) \(notes)"

        // Determine event type and provide relevant wisdom
        let wisdom = getWisdomForEventType(eventText: eventText, event: event)
        guard let wisdom = wisdom else { return nil }

        return ContextualWisdom(
            id: event.eventIdentifier,
            eventTitle: event.title ?? "Event",
            eventDate: event.startDate,
            wisdom: wisdom.text,
            scriptureReference: wisdom.reference,
            category: wisdom.category,
            contextType: wisdom.contextType
        )
    }

    private func getWisdomForEventType(eventText: String, event: EKEvent) -> (text: String, reference: String, category: String, contextType: ContextType)? {

        // Work/Business meetings
        if eventText.contains("meeting") || eventText.contains("standup") ||
           eventText.contains("review") || eventText.contains("presentation") ||
           eventText.contains("interview") || eventText.contains("client") {
            return (
                text: "Let your speech always be gracious, seasoned with salt, so that you may know how you ought to answer each person. Work with excellence as unto the Lord.",
                reference: "Colossians 4:6",
                category: "Work Wisdom",
                contextType: .personal
            )
        }

        // Doctor/Health appointments
        if eventText.contains("doctor") || eventText.contains("appointment") ||
           eventText.contains("dentist") || eventText.contains("checkup") ||
           eventText.contains("medical") || eventText.contains("health") {
            return (
                text: "Cast all your anxiety on him because he cares for you. Your body is a temple of the Holy Spirit; honor God with your body.",
                reference: "1 Peter 5:7, 1 Corinthians 6:19",
                category: "Health & Healing",
                contextType: .personal
            )
        }

        // Family events
        if eventText.contains("family") || eventText.contains("dinner") ||
           eventText.contains("birthday") || eventText.contains("anniversary") ||
           eventText.contains("kids") || eventText.contains("children") {
            return (
                text: "Love is patient and kind; love does not envy or boast. Train up a child in the way he should go; even when he is old he will not depart from it.",
                reference: "1 Corinthians 13:4, Proverbs 22:6",
                category: "Family Love",
                contextType: .personal
            )
        }

        // Church/Worship
        if eventText.contains("church") || eventText.contains("service") ||
           eventText.contains("worship") || eventText.contains("prayer") ||
           eventText.contains("bible") || eventText.contains("fellowship") {
            return (
                text: "Let us not give up meeting together, as some are in the habit of doing, but let us encourage one another. Worship the Lord with gladness; come before him with joyful songs.",
                reference: "Hebrews 10:25, Psalm 100:2",
                category: "Worship & Fellowship",
                contextType: .personal
            )
        }

        // Travel
        if eventText.contains("flight") || eventText.contains("travel") ||
           eventText.contains("vacation") || eventText.contains("trip") {
            return (
                text: "The Lord will keep your going out and your coming in from this time forth and forevermore. May the Lord bless you and keep you wherever you go.",
                reference: "Psalm 121:8",
                category: "Safe Travels",
                contextType: .personal
            )
        }

        // Financial/Legal meetings
        if eventText.contains("bank") || eventText.contains("financial") ||
           eventText.contains("legal") || eventText.contains("lawyer") ||
           eventText.contains("tax") || eventText.contains("insurance") {
            return (
                text: "The plans of the diligent lead surely to abundance. Give everyone what you owe them: If you owe taxes, pay taxes; if revenue, then revenue; if respect, then respect.",
                reference: "Proverbs 21:5, Romans 13:7",
                category: "Financial Wisdom",
                contextType: .general
            )
        }

        // Social events
        if eventText.contains("party") || eventText.contains("social") ||
           eventText.contains("gathering") || eventText.contains("celebration") {
            return (
                text: "A time to weep and a time to laugh, a time to mourn and a time to dance. Let your light shine before others, that they may see your good deeds and glorify your Father in heaven.",
                reference: "Ecclesiastes 3:4, Matthew 5:16",
                category: "Social Grace",
                contextType: .personal
            )
        }

        // Education/Learning
        if eventText.contains("class") || eventText.contains("training") ||
           eventText.contains("workshop") || eventText.contains("seminar") ||
           eventText.contains("conference") || eventText.contains("learning") {
            return (
                text: "The heart of the discerning acquires knowledge, for the ears of the wise seek it out. Whatever you do, work at it with all your heart, as working for the Lord.",
                reference: "Proverbs 18:15, Colossians 3:23",
                category: "Learning & Growth",
                contextType: .personal
            )
        }

        // Default for other events
        if event.startDate.timeIntervalSinceNow < 3600 { // Within 1 hour
            return (
                text: "Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.",
                reference: "Proverbs 3:5-6",
                category: "General Guidance",
                contextType: .personal
            )
        }

        return nil
    }

    private func generateDailyWisdom() -> ContextualWisdom {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: Date())

        let (wisdom, reference, category) = getDailyWisdomForTime(hour: hour)

        return ContextualWisdom(
            id: UUID().uuidString,
            eventTitle: "Daily Wisdom",
            eventDate: Date(),
            wisdom: wisdom,
            scriptureReference: reference,
            category: category,
            contextType: .personal
        )
    }

    private func getDailyWisdomForTime(hour: Int) -> (String, String, String) {
        switch hour {
        case 5...9: // Early Morning
            return (
                "This is the day that the Lord has made; let us rejoice and be glad in it. Begin each day with thanksgiving and trust in God's goodness.",
                "Psalm 118:24",
                "Morning Blessing"
            )

        case 10...12: // Late Morning
            return (
                "Commit your work to the Lord, and your plans will be established. Let all that you do be done in love and with excellence.",
                "Proverbs 16:3",
                "Work Dedication"
            )

        case 13...17: // Afternoon
            return (
                "Be strong and courageous. Do not be frightened, and do not be dismayed, for the Lord your God is with you wherever you go.",
                "Joshua 1:9",
                "Afternoon Strength"
            )

        case 18...21: // Evening
            return (
                "Cast all your anxieties on him, because he cares for you. Reflect on God's faithfulness throughout this day.",
                "1 Peter 5:7",
                "Evening Peace"
            )

        default: // Night
            return (
                "In peace I will both lie down and sleep; for you alone, O Lord, make me dwell in safety. Rest in God's protection.",
                "Psalm 4:8",
                "Night Rest"
            )
        }
    }

    // MARK: - Event Reminders

    func scheduleWisdomReminder(for event: EKEvent, minutesBefore: Int = 15) async -> Bool {
        guard isAuthorized else { return false }

        // Create a reminder with biblical wisdom for the event
        let wisdom = await generateWisdomFor(event: event)

        // This would integrate with local notifications
        // to show wisdom reminders before events

        return true
    }

    // MARK: - Weekly Planning

    func getWeeklyWisdomPlan() async -> [WeeklyWisdomPlan] {
        guard isAuthorized else { return [] }

        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()

        var weeklyPlan: [WeeklyWisdomPlan] = []

        for dayOffset in 0..<7 {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: startOfWeek)!
            let dayEvents = upcomingEvents.filter { event in
                calendar.isDate(event.startDate, inSameDayAs: day)
            }

            let dayWisdom = if !dayEvents.isEmpty {
                generateWisdomForMultipleEvents(dayEvents)
            } else {
                getDailyWisdomForDay(day: day)
            }

            weeklyPlan.append(
                WeeklyWisdomPlan(
                    date: day,
                    dayName: getDayName(for: day),
                    events: dayEvents,
                    wisdom: dayWisdom.text,
                    reference: dayWisdom.reference,
                    focus: dayWisdom.focus
                )
            )
        }

        return weeklyPlan
    }

    private func generateWisdomForMultipleEvents(_ events: [EKEvent]) -> (text: String, reference: String, focus: String) {
        let eventTypes = events.compactMap { event in
            getWisdomForEventType(eventText: event.title?.lowercased() ?? "", event: event)
        }

        if eventTypes.contains(where: { $0.category.contains("Work") }) {
            return (
                "Whatever you do, work heartily, as for the Lord and not for men. Let your conduct be worthy of the gospel of Christ.",
                "Colossians 3:23",
                "Work Excellence"
            )
        } else {
            return (
                "In all your ways acknowledge him, and he will make straight your paths. Trust God's guidance throughout your day.",
                "Proverbs 3:6",
                "Daily Trust"
            )
        }
    }

    private func getDailyWisdomForDay(day: Date) -> (text: String, reference: String, focus: String) {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, day)

        switch weekday {
        case 1: // Sunday
            return (
                "Remember the Sabbath day, to keep it holy. Rest in the Lord and find renewal for your soul.",
                "Exodus 20:8",
                "Sabbath Rest"
            )
        case 2: // Monday
            return (
                "This is the day that the Lord has made; let us rejoice and be glad in it. Begin this week with hope and purpose.",
                "Psalm 118:24",
                "New Beginnings"
            )
        case 6: // Friday
            return (
                "Let us not become weary in doing good, for at the proper time we will reap a harvest if we do not give up.",
                "Galatians 6:9",
                "Perseverance"
            )
        default:
            return (
                "The steadfast love of the Lord never ceases; his mercies never come to an end; they are new every morning; great is your faithfulness.",
                "Lamentations 3:22-23",
                "Daily Faithfulness"
            )
        }
    }

    private func getDayName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }
}

// MARK: - Data Models

struct ContextualWisdom: Identifiable {
    let id: String
    let eventTitle: String
    let eventDate: Date
    let wisdom: String
    let scriptureReference: String
    let category: String
    let contextType: ContextType
}

struct WeeklyWisdomPlan: Identifiable {
    let id = UUID()
    let date: Date
    let dayName: String
    let events: [EKEvent]
    let wisdom: String
    let reference: String
    let focus: String

    var hasEvents: Bool {
        !events.isEmpty
    }

    var eventCount: Int {
        events.count
    }
}

enum ContextType {
    case general
    case personal
    case policy
    case crisis
}
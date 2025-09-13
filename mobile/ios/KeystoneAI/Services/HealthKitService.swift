import HealthKit
import Foundation

@MainActor
class HealthKitService: ObservableObject {
    @Published var isAuthorized = false
    @Published var mindfulSessions: [MindfulSession] = []
    @Published var dailyStats = DailyMindfulnessStats()

    private let healthStore = HKHealthStore()

    // Types we want to read and write
    private let mindfulnessType = HKObjectType.categoryType(forIdentifier: .mindfulSession)!
    private let readTypes: Set<HKObjectType> = [
        HKObjectType.categoryType(forIdentifier: .mindfulSession)!
    ]
    private let writeTypes: Set<HKSampleType> = [
        HKObjectType.categoryType(forIdentifier: .mindfulSession)!
    ]

    init() {
        checkAuthorizationStatus()
    }

    func requestAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else {
            return false
        }

        do {
            try await healthStore.requestAuthorization(toShare: writeTypes, read: readTypes)
            await checkAuthorizationStatus()
            return isAuthorized
        } catch {
            print("HealthKit authorization error: \(error)")
            return false
        }
    }

    private func checkAuthorizationStatus() {
        let status = healthStore.authorizationStatus(for: mindfulnessType)
        isAuthorized = (status == .sharingAuthorized || status == .sharingDenied)

        if isAuthorized {
            Task {
                await loadMindfulSessions()
                await updateDailyStats()
            }
        }
    }

    // MARK: - Recording Mindful Sessions

    func recordKeystoneSession(duration: TimeInterval, startDate: Date = Date()) async -> Bool {
        guard isAuthorized else { return false }

        let endDate = startDate.addingTimeInterval(duration)

        let mindfulSession = HKCategorySample(
            type: mindfulnessType,
            value: HKCategoryValue.notApplicable.rawValue,
            start: startDate,
            end: endDate,
            metadata: [
                HKMetadataKeyExternalUUID: UUID().uuidString,
                "app_name": "Keystone AI",
                "session_type": "biblical_reflection",
                "activity": "wisdom_meditation"
            ]
        )

        do {
            try await healthStore.save(mindfulSession)
            await loadMindfulSessions()
            await updateDailyStats()
            return true
        } catch {
            print("Error saving mindful session: \(error)")
            return false
        }
    }

    func recordWisdomReflection(question: String, reflectionTime: TimeInterval) async {
        // Record as a mindfulness session with specific metadata
        let startDate = Date().addingTimeInterval(-reflectionTime)
        let endDate = Date()

        let reflectionSession = HKCategorySample(
            type: mindfulnessType,
            value: HKCategoryValue.notApplicable.rawValue,
            start: startDate,
            end: endDate,
            metadata: [
                HKMetadataKeyExternalUUID: UUID().uuidString,
                "app_name": "Keystone AI",
                "session_type": "wisdom_reflection",
                "question": question,
                "activity": "contemplative_prayer"
            ]
        )

        do {
            try await healthStore.save(reflectionSession)
            await loadMindfulSessions()
        } catch {
            print("Error saving reflection session: \(error)")
        }
    }

    // MARK: - Reading Data

    private func loadMindfulSessions() async {
        let calendar = Calendar.current
        let now = Date()
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfWeek,
            end: now,
            options: .strictStartDate
        )

        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        let query = HKSampleQuery(
            sampleType: mindfulnessType,
            predicate: predicate,
            limit: 50,
            sortDescriptors: [sortDescriptor]
        ) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample] else { return }

            DispatchQueue.main.async {
                self?.mindfulSessions = samples.compactMap { sample in
                    MindfulSession(
                        id: sample.uuid.uuidString,
                        startDate: sample.startDate,
                        endDate: sample.endDate,
                        duration: sample.endDate.timeIntervalSince(sample.startDate),
                        source: sample.sourceRevision.source.name,
                        sessionType: sample.metadata?["session_type"] as? String ?? "mindfulness",
                        question: sample.metadata?["question"] as? String
                    )
                }
            }
        }

        healthStore.execute(query)
    }

    private func updateDailyStats() async {
        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: .strictStartDate
        )

        let query = HKSampleQuery(
            sampleType: mindfulnessType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: nil
        ) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample] else { return }

            let keystoneSessions = samples.filter { sample in
                sample.metadata?["app_name"] as? String == "Keystone AI"
            }

            let totalDuration = keystoneSessions.reduce(0) { result, sample in
                result + sample.endDate.timeIntervalSince(sample.startDate)
            }

            let sessionCount = keystoneSessions.count

            DispatchQueue.main.async {
                self?.dailyStats = DailyMindfulnessStats(
                    totalMindfulMinutes: Int(totalDuration / 60),
                    sessionCount: sessionCount,
                    date: now
                )
            }
        }

        healthStore.execute(query)
    }

    // MARK: - Streak Tracking

    func getMindfulnessStreak() async -> Int {
        let calendar = Calendar.current
        var currentDate = Date()
        var streak = 0

        // Check each day going backwards
        for _ in 0..<30 { // Check up to 30 days
            let startOfDay = calendar.startOfDay(for: currentDate)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

            let predicate = HKQuery.predicateForSamples(
                withStart: startOfDay,
                end: endOfDay,
                options: .strictStartDate
            )

            let hasSession = await withCheckedContinuation { continuation in
                let query = HKSampleQuery(
                    sampleType: mindfulnessType,
                    predicate: predicate,
                    limit: 1,
                    sortDescriptors: nil
                ) { _, samples, error in
                    let keystoneSessions = (samples as? [HKCategorySample])?.filter { sample in
                        sample.metadata?["app_name"] as? String == "Keystone AI"
                    } ?? []

                    continuation.resume(returning: !keystoneSessions.isEmpty)
                }

                healthStore.execute(query)
            }

            if hasSession {
                streak += 1
                currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate)!
            } else {
                break
            }
        }

        return streak
    }

    // MARK: - Goals and Achievements

    func checkDailyGoal(targetMinutes: Int = 10) async -> Bool {
        return dailyStats.totalMindfulMinutes >= targetMinutes
    }

    func getWeeklyProgress() async -> WeeklyMindfulnessProgress {
        let calendar = Calendar.current
        let now = Date()
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        var dailyMinutes: [Int] = Array(repeating: 0, count: 7)

        for dayOffset in 0..<7 {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: startOfWeek)!
            let startOfDay = calendar.startOfDay(for: day)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

            let predicate = HKQuery.predicateForSamples(
                withStart: startOfDay,
                end: endOfDay,
                options: .strictStartDate
            )

            let dayMinutes = await withCheckedContinuation { continuation in
                let query = HKSampleQuery(
                    sampleType: mindfulnessType,
                    predicate: predicate,
                    limit: HKObjectQueryNoLimit,
                    sortDescriptors: nil
                ) { _, samples, error in
                    let keystoneSessions = (samples as? [HKCategorySample])?.filter { sample in
                        sample.metadata?["app_name"] as? String == "Keystone AI"
                    } ?? []

                    let totalDuration = keystoneSessions.reduce(0) { result, sample in
                        result + sample.endDate.timeIntervalSince(sample.startDate)
                    }

                    continuation.resume(returning: Int(totalDuration / 60))
                }

                healthStore.execute(query)
            }

            dailyMinutes[dayOffset] = dayMinutes
        }

        return WeeklyMindfulnessProgress(
            dailyMinutes: dailyMinutes,
            weekStart: startOfWeek,
            totalWeeklyMinutes: dailyMinutes.reduce(0, +)
        )
    }
}

// MARK: - Data Models

struct MindfulSession: Identifiable {
    let id: String
    let startDate: Date
    let endDate: Date
    let duration: TimeInterval
    let source: String
    let sessionType: String
    let question: String?

    var durationMinutes: Int {
        Int(duration / 60)
    }

    var formattedDuration: String {
        let minutes = durationMinutes
        return minutes == 1 ? "1 minute" : "\(minutes) minutes"
    }
}

struct DailyMindfulnessStats {
    let totalMindfulMinutes: Int
    let sessionCount: Int
    let date: Date

    init(totalMindfulMinutes: Int = 0, sessionCount: Int = 0, date: Date = Date()) {
        self.totalMindfulMinutes = totalMindfulMinutes
        self.sessionCount = sessionCount
        self.date = date
    }

    var hasMetGoal: Bool {
        totalMindfulMinutes >= 10 // Default 10 minutes daily goal
    }

    var formattedStats: String {
        let minuteText = totalMindfulMinutes == 1 ? "minute" : "minutes"
        let sessionText = sessionCount == 1 ? "session" : "sessions"
        return "\(totalMindfulMinutes) \(minuteText) in \(sessionCount) \(sessionText)"
    }
}

struct WeeklyMindfulnessProgress {
    let dailyMinutes: [Int]
    let weekStart: Date
    let totalWeeklyMinutes: Int

    var averageDailyMinutes: Double {
        guard !dailyMinutes.isEmpty else { return 0 }
        return Double(totalWeeklyMinutes) / Double(dailyMinutes.count)
    }

    var daysWithSessions: Int {
        dailyMinutes.filter { $0 > 0 }.count
    }
}
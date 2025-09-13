import Foundation
import CloudKit
import Network
import CryptoKit

@MainActor
class CommunityService: ObservableObject {
    @Published var communityPosts: [CommunityPost] = []
    @Published var wisdomCircles: [WisdomCircle] = []
    @Published var studyGroups: [StudyGroup] = []
    @Published var mentorships: [MentorshipConnection] = []
    @Published var devotionalGroups: [DevotionalGroup] = []
    @Published var prayerRequests: [PrayerRequest] = []

    @Published var userProfile: CommunityProfile = CommunityProfile()
    @Published var connections: [UserConnection] = []
    @Published var recentActivity: [CommunityActivity] = []

    private let cloudKitService = CloudKitCommunityService()
    private let moderationService = ContentModerationService()
    private let privacyService = CommunityPrivacyService()
    private let networkMonitor = NetworkMonitor()

    private var communityContainer: CKContainer
    private var publicDatabase: CKDatabase

    init() {
        communityContainer = CKContainer(identifier: "iCloud.com.keystoneai.community")
        publicDatabase = communityContainer.publicCloudDatabase

        Task {
            await initializeCommunityFeatures()
        }
    }

    // MARK: - Community Initialization

    private func initializeCommunityFeatures() async {
        await checkAccountStatus()
        await loadUserProfile()
        await loadCommunityContent()
        await startNetworkMonitoring()
    }

    private func checkAccountStatus() async {
        do {
            let status = try await communityContainer.accountStatus()
            switch status {
            case .available:
                print("CloudKit account available")
            case .noAccount:
                print("No iCloud account available")
            case .restricted:
                print("iCloud account restricted")
            case .couldNotDetermine:
                print("Could not determine iCloud status")
            @unknown default:
                print("Unknown iCloud status")
            }
        } catch {
            print("Error checking CloudKit account: \(error)")
        }
    }

    // MARK: - Wisdom Sharing

    func shareWisdom(_ content: String, category: WisdomCategory, visibility: PostVisibility = .public) async -> Bool {
        // Create wisdom post
        let post = CommunityPost(
            id: UUID().uuidString,
            authorId: userProfile.userId,
            authorName: userProfile.displayName,
            content: content,
            category: category,
            visibility: visibility,
            timestamp: Date(),
            type: .wisdom
        )

        // Apply content moderation
        let moderationResult = await moderationService.moderateContent(content)
        guard moderationResult.isApproved else {
            print("Content rejected by moderation: \(moderationResult.reason)")
            return false
        }

        // Apply privacy filters
        let filteredPost = await privacyService.applyPrivacyFilters(post, for: userProfile)

        // Share to CloudKit
        let success = await cloudKitService.sharePost(filteredPost)

        if success {
            communityPosts.insert(filteredPost, at: 0)
            await trackSharingActivity(post)
        }

        return success
    }

    func shareReflection(_ reflection: PersonalReflection, toCircle circleId: String? = nil) async -> Bool {
        let post = CommunityPost(
            id: UUID().uuidString,
            authorId: userProfile.userId,
            authorName: userProfile.displayName,
            content: reflection.content,
            category: .reflection,
            visibility: circleId != nil ? .circle : .friends,
            timestamp: Date(),
            type: .reflection,
            associatedCircle: circleId
        )

        return await shareWisdom(post.content, category: post.category, visibility: post.visibility)
    }

    // MARK: - Wisdom Circles

    func createWisdomCircle(_ circle: WisdomCircle) async -> Bool {
        let success = await cloudKitService.createWisdomCircle(circle)

        if success {
            wisdomCircles.append(circle)
            await sendInvitations(circle.invitedMembers, to: circle.id)
        }

        return success
    }

    func joinWisdomCircle(_ circleId: String) async -> Bool {
        guard let circleIndex = wisdomCircles.firstIndex(where: { $0.id == circleId }) else {
            return false
        }

        let success = await cloudKitService.joinWisdomCircle(circleId, userId: userProfile.userId)

        if success {
            wisdomCircles[circleIndex].members.append(CommunityMember(
                userId: userProfile.userId,
                displayName: userProfile.displayName,
                role: .member,
                joinedAt: Date()
            ))
        }

        return success
    }

    func shareToCircle(_ content: String, circleId: String, contentType: CircleContentType = .wisdom) async -> Bool {
        let post = CirclePost(
            id: UUID().uuidString,
            authorId: userProfile.userId,
            authorName: userProfile.displayName,
            content: content,
            contentType: contentType,
            circleId: circleId,
            timestamp: Date()
        )

        return await cloudKitService.shareToCircle(post)
    }

    // MARK: - Study Groups

    func createStudyGroup(_ studyPlan: StudyPlan) async -> StudyGroup {
        let studyGroup = StudyGroup(
            id: UUID().uuidString,
            name: studyPlan.name,
            description: studyPlan.description,
            category: studyPlan.category,
            creatorId: userProfile.userId,
            studyPlan: studyPlan,
            schedule: studyPlan.schedule,
            maxMembers: studyPlan.maxMembers
        )

        let success = await cloudKitService.createStudyGroup(studyGroup)

        if success {
            studyGroups.append(studyGroup)
        }

        return studyGroup
    }

    func joinStudyGroup(_ groupId: String) async -> Bool {
        guard let groupIndex = studyGroups.firstIndex(where: { $0.id == groupId }),
              studyGroups[groupIndex].members.count < studyGroups[groupIndex].maxMembers else {
            return false
        }

        let success = await cloudKitService.joinStudyGroup(groupId, userId: userProfile.userId)

        if success {
            studyGroups[groupIndex].members.append(StudyGroupMember(
                userId: userProfile.userId,
                displayName: userProfile.displayName,
                joinedAt: Date(),
                progress: StudyProgress()
            ))
        }

        return success
    }

    // MARK: - Mentorship System

    func requestMentorship(in area: MentorshipArea, message: String) async -> Bool {
        let request = MentorshipRequest(
            id: UUID().uuidString,
            menteeId: userProfile.userId,
            menteeName: userProfile.displayName,
            area: area,
            message: message,
            experience: userProfile.experienceLevel[area.rawValue] ?? .beginner,
            timestamp: Date()
        )

        return await cloudKitService.submitMentorshipRequest(request)
    }

    func offerMentorship(in area: MentorshipArea, availability: MentorAvailability) async -> Bool {
        let mentorProfile = MentorProfile(
            userId: userProfile.userId,
            displayName: userProfile.displayName,
            area: area,
            experienceLevel: userProfile.experienceLevel[area.rawValue] ?? .intermediate,
            availability: availability,
            bio: userProfile.mentorBio ?? "Experienced in \(area.rawValue)",
            credentials: userProfile.credentials
        )

        let success = await cloudKitService.registerMentor(mentorProfile)

        if success {
            userProfile.isMentor = true
            userProfile.mentorshipAreas.append(area)
        }

        return success
    }

    func acceptMentorshipRequest(_ requestId: String) async -> Bool {
        let success = await cloudKitService.acceptMentorshipRequest(requestId, mentorId: userProfile.userId)

        if success {
            // Create mentorship connection
            await establishMentorshipConnection(requestId)
        }

        return success
    }

    // MARK: - Devotional Groups

    func createDevotionalGroup(_ devotional: GroupDevotional) async -> DevotionalGroup {
        let group = DevotionalGroup(
            id: UUID().uuidString,
            name: devotional.name,
            description: devotional.description,
            creatorId: userProfile.userId,
            devotional: devotional,
            schedule: devotional.schedule
        )

        let success = await cloudKitService.createDevotionalGroup(group)

        if success {
            devotionalGroups.append(group)
        }

        return group
    }

    func joinDailyDevotional(_ groupId: String) async -> Bool {
        guard let groupIndex = devotionalGroups.firstIndex(where: { $0.id == groupId }) else {
            return false
        }

        let success = await cloudKitService.joinDevotionalGroup(groupId, userId: userProfile.userId)

        if success {
            devotionalGroups[groupIndex].members.append(DevotionalMember(
                userId: userProfile.userId,
                displayName: userProfile.displayName,
                joinedAt: Date(),
                streak: 0
            ))
        }

        return success
    }

    func shareDevotionalReflection(_ reflection: String, groupId: String) async -> Bool {
        let devotionalReflection = DevotionalReflection(
            id: UUID().uuidString,
            authorId: userProfile.userId,
            authorName: userProfile.displayName,
            groupId: groupId,
            reflection: reflection,
            timestamp: Date(),
            verse: getCurrentDevotionalVerse(groupId)
        )

        return await cloudKitService.shareDevotionalReflection(devotionalReflection)
    }

    // MARK: - Prayer Request System

    func submitPrayerRequest(_ request: String, isAnonymous: Bool = false, category: PrayerCategory = .general) async -> Bool {
        let prayerRequest = PrayerRequest(
            id: UUID().uuidString,
            requesterId: isAnonymous ? nil : userProfile.userId,
            requesterName: isAnonymous ? "Anonymous" : userProfile.displayName,
            request: request,
            category: category,
            isAnonymous: isAnonymous,
            timestamp: Date(),
            status: .active
        )

        let success = await cloudKitService.submitPrayerRequest(prayerRequest)

        if success {
            prayerRequests.insert(prayerRequest, at: 0)
        }

        return success
    }

    func prayFor(_ requestId: String) async -> Bool {
        let success = await cloudKitService.recordPrayer(requestId, prayerId: userProfile.userId)

        if success {
            // Update local prayer request
            if let index = prayerRequests.firstIndex(where: { $0.id == requestId }) {
                prayerRequests[index].prayerCount += 1
                if !prayerRequests[index].prayedBy.contains(userProfile.userId) {
                    prayerRequests[index].prayedBy.append(userProfile.userId)
                }
            }

            // Track prayer activity
            await trackPrayerActivity(requestId)
        }

        return success
    }

    // MARK: - Community Discovery

    func discoverRelevantContent() async -> [CommunityPost] {
        let userInterests = userProfile.interests
        let connections = self.connections.map { $0.userId }

        let discoveredContent = await cloudKitService.discoverContent(
            interests: userInterests,
            connections: connections,
            contentTypes: [.wisdom, .reflection, .question, .encouragement]
        )

        return discoveredContent
    }

    func findWisdomCircles(matching interests: [String]) async -> [WisdomCircle] {
        return await cloudKitService.findWisdomCircles(interests: interests)
    }

    func findStudyGroups(for category: StudyCategory) async -> [StudyGroup] {
        return await cloudKitService.findStudyGroups(category: category)
    }

    func findMentors(for area: MentorshipArea) async -> [MentorProfile] {
        return await cloudKitService.findMentors(area: area)
    }

    // MARK: - Content Interaction

    func likePost(_ postId: String) async -> Bool {
        let success = await cloudKitService.likePost(postId, userId: userProfile.userId)

        if success {
            // Update local post
            if let index = communityPosts.firstIndex(where: { $0.id == postId }) {
                communityPosts[index].likes += 1
                communityPosts[index].likedBy.append(userProfile.userId)
            }
        }

        return success
    }

    func commentOnPost(_ postId: String, comment: String) async -> Bool {
        let postComment = PostComment(
            id: UUID().uuidString,
            postId: postId,
            authorId: userProfile.userId,
            authorName: userProfile.displayName,
            content: comment,
            timestamp: Date()
        )

        let success = await cloudKitService.addComment(postComment)

        if success {
            // Update local post
            if let index = communityPosts.firstIndex(where: { $0.id == postId }) {
                communityPosts[index].comments.append(postComment)
            }
        }

        return success
    }

    func sharePost(_ postId: String, message: String? = nil) async -> Bool {
        let share = PostShare(
            id: UUID().uuidString,
            originalPostId: postId,
            sharerId: userProfile.userId,
            sharerName: userProfile.displayName,
            message: message,
            timestamp: Date()
        )

        return await cloudKitService.sharePost(share)
    }

    // MARK: - Community Moderation

    func reportContent(_ contentId: String, reason: ReportReason, details: String?) async -> Bool {
        let report = ContentReport(
            id: UUID().uuidString,
            contentId: contentId,
            reporterId: userProfile.userId,
            reason: reason,
            details: details,
            timestamp: Date()
        )

        return await cloudKitService.submitContentReport(report)
    }

    func blockUser(_ userId: String) async -> Bool {
        let success = await cloudKitService.blockUser(userId, blockerId: userProfile.userId)

        if success {
            userProfile.blockedUsers.append(userId)
            // Remove blocked user's content from local arrays
            await filterBlockedUserContent()
        }

        return success
    }

    // MARK: - Privacy and Safety

    func updatePrivacySettings(_ settings: CommunityPrivacySettings) async -> Bool {
        userProfile.privacySettings = settings
        return await cloudKitService.updatePrivacySettings(settings, userId: userProfile.userId)
    }

    func enableSafeMode(_ enabled: Bool) async {
        userProfile.safeMode = enabled

        if enabled {
            // Filter content more strictly
            await filterContentForSafeMode()
        } else {
            // Reload with standard filtering
            await loadCommunityContent()
        }
    }

    // MARK: - Offline Support

    func syncWhenOnline() async {
        guard networkMonitor.isConnected else { return }

        // Sync pending posts
        await syncPendingPosts()

        // Sync pending interactions
        await syncPendingInteractions()

        // Download latest content
        await loadCommunityContent()
    }

    private func syncPendingPosts() async {
        // Sync posts created while offline
        let pendingPosts = loadPendingPosts()

        for post in pendingPosts {
            let success = await cloudKitService.sharePost(post)
            if success {
                removePendingPost(post.id)
            }
        }
    }

    // MARK: - Analytics and Insights

    func getCommunityInsights() -> CommunityInsights {
        let totalPosts = communityPosts.count
        let totalInteractions = communityPosts.reduce(0) { $0 + $1.likes + $1.comments.count }
        let activeDays = calculateActiveDays()

        return CommunityInsights(
            totalPostsShared: totalPosts,
            totalInteractions: totalInteractions,
            activeDays: activeDays,
            wisdomCirclesJoined: wisdomCircles.count,
            studyGroupsJoined: studyGroups.count,
            prayersOffered: calculatePrayersOffered(),
            mentorshipConnections: mentorships.count,
            communityRanking: calculateCommunityRanking()
        )
    }

    // MARK: - Data Persistence

    private func loadUserProfile() async {
        if let data = UserDefaults.standard.data(forKey: "community_profile") {
            do {
                let decoder = JSONDecoder()
                userProfile = try decoder.decode(CommunityProfile.self, from: data)
            } catch {
                print("Failed to load community profile: \(error)")
            }
        }
    }

    private func saveUserProfile() async {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(userProfile)
            UserDefaults.standard.set(data, forKey: "community_profile")
        } catch {
            print("Failed to save community profile: \(error)")
        }
    }

    private func loadCommunityContent() async {
        // Load posts, circles, groups, etc.
        communityPosts = await cloudKitService.loadRecentPosts()
        wisdomCircles = await cloudKitService.loadUserWisdomCircles(userProfile.userId)
        studyGroups = await cloudKitService.loadUserStudyGroups(userProfile.userId)
        prayerRequests = await cloudKitService.loadActivePrayerRequests()
    }
}

// MARK: - Supporting Services

class CloudKitCommunityService {
    private let container: CKContainer
    private let publicDatabase: CKDatabase

    init() {
        container = CKContainer(identifier: "iCloud.com.keystoneai.community")
        publicDatabase = container.publicCloudDatabase
    }

    func sharePost(_ post: CommunityPost) async -> Bool {
        let record = CKRecord(recordType: "CommunityPost")
        record["id"] = post.id
        record["authorId"] = post.authorId
        record["authorName"] = post.authorName
        record["content"] = post.content
        record["category"] = post.category.rawValue
        record["visibility"] = post.visibility.rawValue
        record["timestamp"] = post.timestamp
        record["type"] = post.type.rawValue

        do {
            _ = try await publicDatabase.save(record)
            return true
        } catch {
            print("Failed to save post: \(error)")
            return false
        }
    }

    func createWisdomCircle(_ circle: WisdomCircle) async -> Bool {
        let record = CKRecord(recordType: "WisdomCircle")
        record["id"] = circle.id
        record["name"] = circle.name
        record["description"] = circle.description
        record["creatorId"] = circle.creatorId
        record["category"] = circle.category.rawValue
        record["isPrivate"] = circle.isPrivate
        record["createdAt"] = circle.createdAt

        do {
            _ = try await publicDatabase.save(record)
            return true
        } catch {
            print("Failed to create wisdom circle: \(error)")
            return false
        }
    }

    func loadRecentPosts() async -> [CommunityPost] {
        let query = CKQuery(recordType: "CommunityPost", predicate: NSPredicate(value: true))
        query.sortDescriptors = [NSSortDescriptor(key: "timestamp", ascending: false)]

        do {
            let result = try await publicDatabase.records(matching: query)
            return result.matchResults.compactMap { _, result in
                switch result {
                case .success(let record):
                    return CommunityPost(from: record)
                case .failure(let error):
                    print("Failed to load post record: \(error)")
                    return nil
                }
            }
        } catch {
            print("Failed to load posts: \(error)")
            return []
        }
    }

    // Placeholder implementations for other methods
    func joinWisdomCircle(_ circleId: String, userId: String) async -> Bool { return true }
    func shareToCircle(_ post: CirclePost) async -> Bool { return true }
    func createStudyGroup(_ group: StudyGroup) async -> Bool { return true }
    func joinStudyGroup(_ groupId: String, userId: String) async -> Bool { return true }
    func submitMentorshipRequest(_ request: MentorshipRequest) async -> Bool { return true }
    func registerMentor(_ profile: MentorProfile) async -> Bool { return true }
    func acceptMentorshipRequest(_ requestId: String, mentorId: String) async -> Bool { return true }
    func createDevotionalGroup(_ group: DevotionalGroup) async -> Bool { return true }
    func joinDevotionalGroup(_ groupId: String, userId: String) async -> Bool { return true }
    func shareDevotionalReflection(_ reflection: DevotionalReflection) async -> Bool { return true }
    func submitPrayerRequest(_ request: PrayerRequest) async -> Bool { return true }
    func recordPrayer(_ requestId: String, prayerId: String) async -> Bool { return true }
    func discoverContent(interests: [String], connections: [String], contentTypes: [PostType]) async -> [CommunityPost] { return [] }
    func findWisdomCircles(interests: [String]) async -> [WisdomCircle] { return [] }
    func findStudyGroups(category: StudyCategory) async -> [StudyGroup] { return [] }
    func findMentors(area: MentorshipArea) async -> [MentorProfile] { return [] }
    func likePost(_ postId: String, userId: String) async -> Bool { return true }
    func addComment(_ comment: PostComment) async -> Bool { return true }
    func sharePost(_ share: PostShare) async -> Bool { return true }
    func submitContentReport(_ report: ContentReport) async -> Bool { return true }
    func blockUser(_ userId: String, blockerId: String) async -> Bool { return true }
    func updatePrivacySettings(_ settings: CommunityPrivacySettings, userId: String) async -> Bool { return true }
    func loadUserWisdomCircles(_ userId: String) async -> [WisdomCircle] { return [] }
    func loadUserStudyGroups(_ userId: String) async -> [StudyGroup] { return [] }
    func loadActivePrayerRequests() async -> [PrayerRequest] { return [] }
}

class ContentModerationService {
    func moderateContent(_ content: String) async -> ModerationResult {
        // Implement content moderation logic
        return ModerationResult(isApproved: true, reason: nil)
    }
}

class CommunityPrivacyService {
    func applyPrivacyFilters(_ post: CommunityPost, for profile: CommunityProfile) async -> CommunityPost {
        // Apply privacy filters based on user settings
        return post
    }
}

class NetworkMonitor: ObservableObject {
    @Published var isConnected = true
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isConnected = path.status == .satisfied
            }
        }
        let queue = DispatchQueue(label: "NetworkMonitor")
        monitor.start(queue: queue)
    }
}

// MARK: - Data Models

struct CommunityProfile: Codable {
    var userId: String = UUID().uuidString
    var displayName: String = ""
    var bio: String = ""
    var interests: [String] = []
    var experienceLevel: [String: ExperienceLevel] = [:]
    var isMentor: Bool = false
    var mentorshipAreas: [MentorshipArea] = []
    var mentorBio: String?
    var credentials: [String] = []
    var profileImageURL: String?
    var joinedAt: Date = Date()
    var lastActiveAt: Date = Date()
    var privacySettings: CommunityPrivacySettings = CommunityPrivacySettings()
    var safeMode: Bool = true
    var blockedUsers: [String] = []
    var reputation: Int = 0
}

struct CommunityPost: Identifiable, Codable {
    let id: String
    let authorId: String
    let authorName: String
    let content: String
    let category: WisdomCategory
    let visibility: PostVisibility
    let timestamp: Date
    let type: PostType
    let associatedCircle: String?
    var likes: Int = 0
    var likedBy: [String] = []
    var comments: [PostComment] = []
    var shares: Int = 0
    var tags: [String] = []

    init(id: String, authorId: String, authorName: String, content: String, category: WisdomCategory, visibility: PostVisibility, timestamp: Date, type: PostType, associatedCircle: String? = nil) {
        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.content = content
        self.category = category
        self.visibility = visibility
        self.timestamp = timestamp
        self.type = type
        self.associatedCircle = associatedCircle
    }

    init?(from record: CKRecord) {
        guard let id = record["id"] as? String,
              let authorId = record["authorId"] as? String,
              let authorName = record["authorName"] as? String,
              let content = record["content"] as? String,
              let categoryString = record["category"] as? String,
              let category = WisdomCategory(rawValue: categoryString),
              let visibilityString = record["visibility"] as? String,
              let visibility = PostVisibility(rawValue: visibilityString),
              let timestamp = record["timestamp"] as? Date,
              let typeString = record["type"] as? String,
              let type = PostType(rawValue: typeString) else {
            return nil
        }

        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.content = content
        self.category = category
        self.visibility = visibility
        self.timestamp = timestamp
        self.type = type
        self.associatedCircle = record["associatedCircle"] as? String
        self.likes = record["likes"] as? Int ?? 0
        self.shares = record["shares"] as? Int ?? 0
    }
}

enum PostVisibility: String, Codable {
    case public, friends, circle, private
}

enum PostType: String, Codable {
    case wisdom, reflection, question, encouragement, prayer, testimony
}

struct WisdomCircle: Identifiable, Codable {
    let id: String
    let name: String
    let description: String
    let creatorId: String
    let category: CircleCategory
    let isPrivate: Bool
    let createdAt: Date
    var members: [CommunityMember] = []
    var invitedMembers: [String] = []
    var posts: [CirclePost] = []
    let maxMembers: Int
    var tags: [String] = []
}

enum CircleCategory: String, Codable {
    case biblical, constitutional, economic, prayer, youth, family, ministry
}

struct CommunityMember: Codable {
    let userId: String
    let displayName: String
    let role: MemberRole
    let joinedAt: Date
    var lastActiveAt: Date = Date()
}

enum MemberRole: String, Codable {
    case member, moderator, admin, creator
}

struct CirclePost: Codable {
    let id: String
    let authorId: String
    let authorName: String
    let content: String
    let contentType: CircleContentType
    let circleId: String
    let timestamp: Date
}

enum CircleContentType: String, Codable {
    case wisdom, discussion, question, prayer, announcement
}

struct StudyGroup: Identifiable, Codable {
    let id: String
    let name: String
    let description: String
    let category: StudyCategory
    let creatorId: String
    let studyPlan: StudyPlan
    let schedule: StudySchedule
    let maxMembers: Int
    var members: [StudyGroupMember] = []
    var currentModule: String?
    let createdAt: Date = Date()
}

enum StudyCategory: String, Codable {
    case biblical, constitutional, economic, apologetics, theology, ethics
}

struct StudyPlan: Codable {
    let name: String
    let description: String
    let category: StudyCategory
    let modules: [StudyModule]
    let duration: TimeInterval
    let difficulty: DifficultyLevel
    let schedule: StudySchedule
    let maxMembers: Int
}

struct StudyModule: Codable {
    let id: String
    let title: String
    let description: String
    let content: [StudyMaterial]
    let assignments: [Assignment]
    let discussion: DiscussionTopic
    let estimatedTime: TimeInterval
}

struct StudyMaterial: Codable {
    let type: MaterialType
    let title: String
    let content: String
    let url: String?
}

enum MaterialType: String, Codable {
    case text, video, audio, external
}

struct Assignment: Codable {
    let id: String
    let title: String
    let description: String
    let type: AssignmentType
    let dueDate: Date?
}

enum AssignmentType: String, Codable {
    case reading, reflection, research, discussion, practical
}

struct DiscussionTopic: Codable {
    let id: String
    let title: String
    let description: String
    let questions: [String]
}

struct StudySchedule: Codable {
    let frequency: ScheduleFrequency
    let dayOfWeek: Int?
    let timeOfDay: DateComponents?
    let duration: TimeInterval
}

enum ScheduleFrequency: String, Codable {
    case daily, weekly, biweekly, monthly
}

enum DifficultyLevel: String, Codable {
    case beginner, intermediate, advanced, expert
}

struct StudyGroupMember: Codable {
    let userId: String
    let displayName: String
    let joinedAt: Date
    var progress: StudyProgress
    var lastActiveAt: Date = Date()
}

struct StudyProgress: Codable {
    var completedModules: [String] = []
    var currentModule: String?
    var completionPercentage: Float = 0.0
    var assignments: [AssignmentSubmission] = []
}

struct AssignmentSubmission: Codable {
    let assignmentId: String
    let submission: String
    let submittedAt: Date
    var feedback: String?
    var grade: Grade?
}

enum Grade: String, Codable {
    case excellent, good, satisfactory, needsImprovement
}

struct MentorshipConnection: Identifiable, Codable {
    let id: String
    let mentorId: String
    let menteeId: String
    let area: MentorshipArea
    let establishedAt: Date
    var status: MentorshipStatus
    var meetings: [MentorshipMeeting] = []
    var goals: [MentorshipGoal] = []
}

enum MentorshipArea: String, Codable, CaseIterable {
    case biblical = "Biblical Studies"
    case constitutional = "Constitutional Principles"
    case economic = "Economic Wisdom"
    case leadership = "Christian Leadership"
    case apologetics = "Apologetics"
    case discipleship = "Discipleship"
    case ministry = "Ministry"
    case family = "Family Life"
}

enum MentorshipStatus: String, Codable {
    case active, paused, completed, discontinued
}

struct MentorshipMeeting: Codable {
    let id: String
    let date: Date
    let duration: TimeInterval
    let notes: String
    let topics: [String]
    let actionItems: [ActionItem]
}

struct MentorshipGoal: Codable {
    let id: String
    let title: String
    let description: String
    let targetDate: Date
    var progress: Float = 0.0
    var isCompleted: Bool = false
}

struct MentorshipRequest: Codable {
    let id: String
    let menteeId: String
    let menteeName: String
    let area: MentorshipArea
    let message: String
    let experience: ExperienceLevel
    let timestamp: Date
    var status: RequestStatus = .pending
}

enum RequestStatus: String, Codable {
    case pending, accepted, rejected, expired
}

struct MentorProfile: Codable {
    let userId: String
    let displayName: String
    let area: MentorshipArea
    let experienceLevel: ExperienceLevel
    let availability: MentorAvailability
    let bio: String
    let credentials: [String]
    var rating: Float = 0.0
    var reviewCount: Int = 0
}

enum ExperienceLevel: String, Codable {
    case beginner, intermediate, advanced, expert
}

struct MentorAvailability: Codable {
    let hoursPerWeek: Int
    let timeZone: String
    let preferredTimes: [TimeSlot]
    let languages: [String]
}

struct TimeSlot: Codable {
    let dayOfWeek: Int
    let startTime: DateComponents
    let endTime: DateComponents
}

struct DevotionalGroup: Identifiable, Codable {
    let id: String
    let name: String
    let description: String
    let creatorId: String
    let devotional: GroupDevotional
    let schedule: DevotionalSchedule
    var members: [DevotionalMember] = []
    let createdAt: Date = Date()
}

struct GroupDevotional: Codable {
    let name: String
    let description: String
    let duration: TimeInterval // e.g., 30 days
    let dailyReadings: [DailyReading]
    let reflectionPrompts: [String]
}

struct DailyReading: Codable {
    let day: Int
    let title: String
    let scripture: ScriptureReference
    let content: String
    let reflectionQuestions: [String]
}

struct ScriptureReference: Codable {
    let book: String
    let chapter: Int
    let verses: String
    let translation: String = "Ethiopian Orthodox Bible"
}

struct DevotionalSchedule: Codable {
    let startDate: Date
    let frequency: DevotionalFrequency
    let reminderTime: DateComponents?
}

enum DevotionalFrequency: String, Codable {
    case daily, weekly
}

struct DevotionalMember: Codable {
    let userId: String
    let displayName: String
    let joinedAt: Date
    var streak: Int = 0
    var completedDays: [Int] = []
    var reflections: [DevotionalReflection] = []
}

struct DevotionalReflection: Codable {
    let id: String
    let authorId: String
    let authorName: String
    let groupId: String
    let reflection: String
    let timestamp: Date
    let verse: ScriptureReference?
}

struct PrayerRequest: Identifiable, Codable {
    let id: String
    let requesterId: String?
    let requesterName: String
    let request: String
    let category: PrayerCategory
    let isAnonymous: Bool
    let timestamp: Date
    var status: PrayerStatus
    var prayerCount: Int = 0
    var prayedBy: [String] = []
    var updates: [PrayerUpdate] = []
}

enum PrayerCategory: String, Codable, CaseIterable {
    case general = "General"
    case healing = "Healing"
    case family = "Family"
    case guidance = "Guidance"
    case salvation = "Salvation"
    case provision = "Provision"
    case protection = "Protection"
    case thanksgiving = "Thanksgiving"
}

enum PrayerStatus: String, Codable {
    case active, answered, closed
}

struct PrayerUpdate: Codable {
    let id: String
    let update: String
    let timestamp: Date
    let isAnswered: Bool
}

struct PostComment: Codable {
    let id: String
    let postId: String
    let authorId: String
    let authorName: String
    let content: String
    let timestamp: Date
    var likes: Int = 0
}

struct PostShare: Codable {
    let id: String
    let originalPostId: String
    let sharerId: String
    let sharerName: String
    let message: String?
    let timestamp: Date
}

struct ContentReport: Codable {
    let id: String
    let contentId: String
    let reporterId: String
    let reason: ReportReason
    let details: String?
    let timestamp: Date
    var status: ReportStatus = .pending
}

enum ReportReason: String, Codable {
    case inappropriate, spam, harassment, falseTeaching, other
}

enum ReportStatus: String, Codable {
    case pending, reviewed, actionTaken, dismissed
}

struct CommunityPrivacySettings: Codable {
    var profileVisibility: ProfileVisibility = .public
    var postVisibility: PostVisibility = .public
    var allowMessages: Bool = true
    var allowMentorshipRequests: Bool = true
    var showOnlineStatus: Bool = true
    var allowTagging: Bool = true
}

enum ProfileVisibility: String, Codable {
    case public, friendsOnly, private
}

struct ModerationResult {
    let isApproved: Bool
    let reason: String?
}

struct UserConnection: Codable {
    let userId: String
    let displayName: String
    let connectionType: ConnectionType
    let establishedAt: Date
}

enum ConnectionType: String, Codable {
    case friend, mentor, mentee, studyPartner
}

struct CommunityActivity: Codable {
    let id: String
    let userId: String
    let activityType: ActivityType
    let timestamp: Date
    let details: [String: String]
}

enum ActivityType: String, Codable {
    case postShared, commentAdded, circleJoined, studyCompleted, prayerOffered
}

struct PersonalReflection {
    let content: String
    let scriptureReference: ScriptureReference?
    let tags: [String]
    let isPrivate: Bool
}

struct CommunityInsights {
    let totalPostsShared: Int
    let totalInteractions: Int
    let activeDays: Int
    let wisdomCirclesJoined: Int
    let studyGroupsJoined: Int
    let prayersOffered: Int
    let mentorshipConnections: Int
    let communityRanking: CommunityRank
}

struct CommunityRank {
    let level: String
    let points: Int
    let nextLevel: String
    let pointsToNext: Int
}

// MARK: - Extensions

extension CommunityService {
    private func trackSharingActivity(_ post: CommunityPost) async {
        let activity = CommunityActivity(
            id: UUID().uuidString,
            userId: userProfile.userId,
            activityType: .postShared,
            timestamp: Date(),
            details: [
                "postId": post.id,
                "category": post.category.rawValue
            ]
        )

        recentActivity.insert(activity, at: 0)
        userProfile.reputation += 5 // Points for sharing wisdom
        await saveUserProfile()
    }

    private func sendInvitations(_ invitedUserIds: [String], to circleId: String) async {
        for userId in invitedUserIds {
            let invitation = CircleInvitation(
                id: UUID().uuidString,
                circleId: circleId,
                invitedUserId: userId,
                inviterId: userProfile.userId,
                timestamp: Date()
            )

            await cloudKitService.sendCircleInvitation(invitation)
        }
    }

    private func getCurrentDevotionalVerse(_ groupId: String) -> ScriptureReference? {
        guard let group = devotionalGroups.first(where: { $0.id == groupId }) else {
            return nil
        }

        let calendar = Calendar.current
        let daysSinceStart = calendar.dateComponents([.day], from: group.schedule.startDate, to: Date()).day ?? 0

        if daysSinceStart < group.devotional.dailyReadings.count {
            return group.devotional.dailyReadings[daysSinceStart].scripture
        }

        return nil
    }

    private func establishMentorshipConnection(_ requestId: String) async {
        // Create the connection record
        let connection = MentorshipConnection(
            id: UUID().uuidString,
            mentorId: userProfile.userId,
            menteeId: "", // Would get from the request
            area: .biblical, // Would get from the request
            establishedAt: Date(),
            status: .active
        )

        mentorships.append(connection)
    }

    private func trackPrayerActivity(_ requestId: String) async {
        userProfile.reputation += 2 // Points for praying for others
        await saveUserProfile()

        let activity = CommunityActivity(
            id: UUID().uuidString,
            userId: userProfile.userId,
            activityType: .prayerOffered,
            timestamp: Date(),
            details: ["requestId": requestId]
        )

        recentActivity.insert(activity, at: 0)
    }

    private func filterBlockedUserContent() async {
        communityPosts.removeAll { userProfile.blockedUsers.contains($0.authorId) }
    }

    private func filterContentForSafeMode() async {
        // Apply stricter content filtering for safe mode
        await loadCommunityContent()
    }

    private func loadPendingPosts() -> [CommunityPost] {
        // Load posts that were created while offline
        return []
    }

    private func removePendingPost(_ postId: String) {
        // Remove post from pending queue
    }

    private func syncPendingInteractions() async {
        // Sync likes, comments, etc. that were made while offline
    }

    private func calculateActiveDays() -> Int {
        // Calculate number of days user has been active
        return 30 // Placeholder
    }

    private func calculatePrayersOffered() -> Int {
        return recentActivity.filter { $0.activityType == .prayerOffered }.count
    }

    private func calculateCommunityRanking() -> CommunityRank {
        let points = userProfile.reputation

        let levels = [
            (0, "Seeker"),
            (100, "Believer"),
            (500, "Disciple"),
            (1000, "Teacher"),
            (2500, "Elder"),
            (5000, "Shepherd")
        ]

        for i in levels.indices.reversed() {
            if points >= levels[i].0 {
                let nextIndex = i + 1
                let nextLevel = nextIndex < levels.count ? levels[nextIndex] : ("Master", Int.max)

                return CommunityRank(
                    level: levels[i].1,
                    points: points,
                    nextLevel: nextLevel.1,
                    pointsToNext: nextLevel.0 - points
                )
            }
        }

        return CommunityRank(level: "Seeker", points: points, nextLevel: "Believer", pointsToNext: 100 - points)
    }

    private func startNetworkMonitoring() async {
        // Monitor network status and sync when connection is restored
    }
}

struct CircleInvitation: Codable {
    let id: String
    let circleId: String
    let invitedUserId: String
    let inviterId: String
    let timestamp: Date
    var status: InvitationStatus = .pending
}

enum InvitationStatus: String, Codable {
    case pending, accepted, declined, expired
}

extension CloudKitCommunityService {
    func sendCircleInvitation(_ invitation: CircleInvitation) async -> Bool {
        // Implementation for sending circle invitations
        return true
    }
}
package com.keystoneai.health

import android.content.Context
import com.google.android.gms.auth.api.signin.GoogleSignIn
import com.google.android.gms.fitness.Fitness
import com.google.android.gms.fitness.FitnessOptions
import com.google.android.gms.fitness.data.*
import com.google.android.gms.fitness.request.DataInsertRequest
import com.google.android.gms.fitness.request.DataReadRequest
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.tasks.await
import java.util.*
import java.util.concurrent.TimeUnit
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class GoogleFitService @Inject constructor(
    @ApplicationContext private val context: Context
) {
    private val _isAuthorized = MutableStateFlow(false)
    val isAuthorized: StateFlow<Boolean> = _isAuthorized.asStateFlow()

    private val _dailyStats = MutableStateFlow(DailyMindfulnessStats())
    val dailyStats: StateFlow<DailyMindfulnessStats> = _dailyStats.asStateFlow()

    private val _mindfulSessions = MutableStateFlow<List<MindfulSession>>(emptyList())
    val mindfulSessions: StateFlow<List<MindfulSession>> = _mindfulSessions.asStateFlow()

    private val fitnessOptions = FitnessOptions.builder()
        .addDataType(DataType.TYPE_ACTIVITY_SEGMENT, FitnessOptions.ACCESS_READ)
        .addDataType(DataType.TYPE_ACTIVITY_SEGMENT, FitnessOptions.ACCESS_WRITE)
        .addDataType(DataType.AGGREGATE_ACTIVITY_SUMMARY, FitnessOptions.ACCESS_READ)
        .build()

    init {
        checkAuthorizationStatus()
    }

    fun hasPermissions(): Boolean {
        val account = GoogleSignIn.getLastSignedInAccount(context)
        return account != null && GoogleSignIn.hasPermissions(account, fitnessOptions)
    }

    suspend fun requestAuthorization(): Boolean {
        return try {
            val account = GoogleSignIn.getAccountForExtension(context, fitnessOptions)
            _isAuthorized.value = true
            loadMindfulSessions()
            updateDailyStats()
            true
        } catch (e: Exception) {
            _isAuthorized.value = false
            false
        }
    }

    private fun checkAuthorizationStatus() {
        _isAuthorized.value = hasPermissions()
        if (_isAuthorized.value) {
            loadMindfulSessions()
            updateDailyStats()
        }
    }

    // MARK: - Recording Activities

    suspend fun recordKeystoneSession(
        duration: Long, // in minutes
        startTime: Long = System.currentTimeMillis()
    ): Boolean {
        if (!_isAuthorized.value) return false

        return try {
            val endTime = startTime + (duration * 60 * 1000) // Convert to milliseconds

            val dataSource = DataSource.Builder()
                .setAppPackageName(context.packageName)
                .setDataType(DataType.TYPE_ACTIVITY_SEGMENT)
                .setStreamName("keystone_mindfulness")
                .setType(DataSource.TYPE_RAW)
                .build()

            val activitySegment = DataPoint.builder(dataSource)
                .setTimeInterval(startTime, endTime, TimeUnit.MILLISECONDS)
                .setActivityField(Field.FIELD_ACTIVITY, FitnessActivities.MEDITATION)
                .build()

            val dataSet = DataSet.builder(dataSource)
                .add(activitySegment)
                .build()

            val request = DataInsertRequest.Builder()
                .setDataSet(dataSet)
                .build()

            val account = GoogleSignIn.getAccountForExtension(context, fitnessOptions)
            Fitness.getHistoryClient(context, account).insertData(request).await()

            loadMindfulSessions()
            updateDailyStats()
            true
        } catch (e: Exception) {
            false
        }
    }

    suspend fun recordWisdomReflection(
        question: String,
        reflectionTimeMinutes: Long
    ) {
        recordKeystoneSession(
            duration = reflectionTimeMinutes,
            startTime = System.currentTimeMillis() - (reflectionTimeMinutes * 60 * 1000)
        )
    }

    // MARK: - Reading Data

    private fun loadMindfulSessions() {
        if (!_isAuthorized.value) return

        try {
            val calendar = Calendar.getInstance()
            val endTime = calendar.timeInMillis
            calendar.add(Calendar.WEEK_OF_YEAR, -1)
            val startTime = calendar.timeInMillis

            val readRequest = DataReadRequest.Builder()
                .aggregate(DataType.TYPE_ACTIVITY_SEGMENT)
                .bucketByTime(1, TimeUnit.DAYS)
                .setTimeRange(startTime, endTime, TimeUnit.MILLISECONDS)
                .build()

            val account = GoogleSignIn.getAccountForExtension(context, fitnessOptions)

            Fitness.getHistoryClient(context, account).readData(readRequest)
                .addOnSuccessListener { response ->
                    val sessions = mutableListOf<MindfulSession>()

                    response.buckets.forEach { bucket ->
                        bucket.dataSets.forEach { dataSet ->
                            dataSet.dataPoints.forEach { dataPoint ->
                                val activity = dataPoint.getValue(Field.FIELD_ACTIVITY).asActivity()
                                if (activity == FitnessActivities.MEDITATION) {
                                    sessions.add(
                                        MindfulSession(
                                            id = dataPoint.getTimestamp(TimeUnit.MILLISECONDS).toString(),
                                            startDate = Date(dataPoint.getStartTime(TimeUnit.MILLISECONDS)),
                                            endDate = Date(dataPoint.getEndTime(TimeUnit.MILLISECONDS)),
                                            duration = dataPoint.getEndTime(TimeUnit.MILLISECONDS) - dataPoint.getStartTime(TimeUnit.MILLISECONDS),
                                            source = "Keystone AI",
                                            sessionType = "mindfulness"
                                        )
                                    )
                                }
                            }
                        }
                    }

                    _mindfulSessions.value = sessions.sortedByDescending { it.startDate }
                }
        } catch (e: Exception) {
            // Handle error
        }
    }

    private fun updateDailyStats() {
        if (!_isAuthorized.value) return

        try {
            val calendar = Calendar.getInstance()
            val endTime = calendar.timeInMillis
            calendar.set(Calendar.HOUR_OF_DAY, 0)
            calendar.set(Calendar.MINUTE, 0)
            calendar.set(Calendar.SECOND, 0)
            calendar.set(Calendar.MILLISECOND, 0)
            val startTime = calendar.timeInMillis

            val readRequest = DataReadRequest.Builder()
                .aggregate(DataType.TYPE_ACTIVITY_SEGMENT)
                .setTimeRange(startTime, endTime, TimeUnit.MILLISECONDS)
                .build()

            val account = GoogleSignIn.getAccountForExtension(context, fitnessOptions)

            Fitness.getHistoryClient(context, account).readData(readRequest)
                .addOnSuccessListener { response ->
                    var totalMinutes = 0
                    var sessionCount = 0

                    response.dataSets.forEach { dataSet ->
                        dataSet.dataPoints.forEach { dataPoint ->
                            val activity = dataPoint.getValue(Field.FIELD_ACTIVITY).asActivity()
                            if (activity == FitnessActivities.MEDITATION) {
                                val duration = dataPoint.getEndTime(TimeUnit.MINUTES) -
                                             dataPoint.getStartTime(TimeUnit.MINUTES)
                                totalMinutes += duration.toInt()
                                sessionCount++
                            }
                        }
                    }

                    _dailyStats.value = DailyMindfulnessStats(
                        totalMindfulMinutes = totalMinutes,
                        sessionCount = sessionCount,
                        date = Date()
                    )
                }
        } catch (e: Exception) {
            // Handle error
        }
    }

    // MARK: - Streak Tracking

    suspend fun getMindfulnessStreak(): Int {
        if (!_isAuthorized.value) return 0

        return try {
            val calendar = Calendar.getInstance()
            var streak = 0

            // Check each day going backwards for up to 30 days
            for (dayOffset in 0 until 30) {
                calendar.time = Date()
                calendar.add(Calendar.DAY_OF_YEAR, -dayOffset)
                calendar.set(Calendar.HOUR_OF_DAY, 0)
                calendar.set(Calendar.MINUTE, 0)
                calendar.set(Calendar.SECOND, 0)
                calendar.set(Calendar.MILLISECOND, 0)
                val startTime = calendar.timeInMillis

                calendar.add(Calendar.DAY_OF_YEAR, 1)
                val endTime = calendar.timeInMillis

                val readRequest = DataReadRequest.Builder()
                    .aggregate(DataType.TYPE_ACTIVITY_SEGMENT)
                    .setTimeRange(startTime, endTime, TimeUnit.MILLISECONDS)
                    .build()

                val account = GoogleSignIn.getAccountForExtension(context, fitnessOptions)
                val response = Fitness.getHistoryClient(context, account).readData(readRequest).await()

                val hasMindfulSession = response.dataSets.any { dataSet ->
                    dataSet.dataPoints.any { dataPoint ->
                        dataPoint.getValue(Field.FIELD_ACTIVITY).asActivity() == FitnessActivities.MEDITATION
                    }
                }

                if (hasMindfulSession) {
                    streak++
                } else {
                    break
                }
            }

            streak
        } catch (e: Exception) {
            0
        }
    }

    // MARK: - Goals and Progress

    suspend fun checkDailyGoal(targetMinutes: Int = 10): Boolean {
        return _dailyStats.value.totalMindfulMinutes >= targetMinutes
    }

    suspend fun getWeeklyProgress(): WeeklyMindfulnessProgress {
        if (!_isAuthorized.value) return WeeklyMindfulnessProgress()

        return try {
            val calendar = Calendar.getInstance()
            calendar.firstDayOfWeek = Calendar.SUNDAY
            calendar.set(Calendar.DAY_OF_WEEK, calendar.firstDayOfWeek)
            calendar.set(Calendar.HOUR_OF_DAY, 0)
            calendar.set(Calendar.MINUTE, 0)
            calendar.set(Calendar.SECOND, 0)
            calendar.set(Calendar.MILLISECOND, 0)
            val weekStart = calendar.time

            calendar.add(Calendar.WEEK_OF_YEAR, 1)
            val weekEnd = calendar.timeInMillis

            val readRequest = DataReadRequest.Builder()
                .aggregate(DataType.TYPE_ACTIVITY_SEGMENT)
                .bucketByTime(1, TimeUnit.DAYS)
                .setTimeRange(weekStart.time, weekEnd, TimeUnit.MILLISECONDS)
                .build()

            val account = GoogleSignIn.getAccountForExtension(context, fitnessOptions)
            val response = Fitness.getHistoryClient(context, account).readData(readRequest).await()

            val dailyMinutes = IntArray(7) { 0 }

            response.buckets.forEachIndexed { dayIndex, bucket ->
                if (dayIndex < 7) {
                    bucket.dataSets.forEach { dataSet ->
                        dataSet.dataPoints.forEach { dataPoint ->
                            val activity = dataPoint.getValue(Field.FIELD_ACTIVITY).asActivity()
                            if (activity == FitnessActivities.MEDITATION) {
                                val duration = dataPoint.getEndTime(TimeUnit.MINUTES) -
                                             dataPoint.getStartTime(TimeUnit.MINUTES)
                                dailyMinutes[dayIndex] += duration.toInt()
                            }
                        }
                    }
                }
            }

            WeeklyMindfulnessProgress(
                dailyMinutes = dailyMinutes.toList(),
                weekStart = weekStart,
                totalWeeklyMinutes = dailyMinutes.sum()
            )
        } catch (e: Exception) {
            WeeklyMindfulnessProgress()
        }
    }

    // MARK: - Achievements

    suspend fun getAchievements(): List<MindfulnessAchievement> {
        val achievements = mutableListOf<MindfulnessAchievement>()
        val streak = getMindfulnessStreak()
        val weeklyProgress = getWeeklyProgress()

        // Streak achievements
        when {
            streak >= 30 -> achievements.add(
                MindfulnessAchievement(
                    "Wisdom Seeker",
                    "30-day mindfulness streak",
                    true
                )
            )
            streak >= 7 -> achievements.add(
                MindfulnessAchievement(
                    "Faithful Reflector",
                    "7-day mindfulness streak",
                    true
                )
            )
            streak >= 3 -> achievements.add(
                MindfulnessAchievement(
                    "Consistent Seeker",
                    "3-day mindfulness streak",
                    true
                )
            )
        }

        // Weekly achievements
        if (weeklyProgress.totalWeeklyMinutes >= 70) { // 10 min * 7 days
            achievements.add(
                MindfulnessAchievement(
                    "Weekly Warrior",
                    "Completed weekly mindfulness goal",
                    true
                )
            )
        }

        return achievements
    }
}

// MARK: - Data Models

data class MindfulSession(
    val id: String,
    val startDate: Date,
    val endDate: Date,
    val duration: Long, // in milliseconds
    val source: String,
    val sessionType: String,
    val question: String? = null
) {
    val durationMinutes: Int
        get() = (duration / (60 * 1000)).toInt()

    val formattedDuration: String
        get() {
            val minutes = durationMinutes
            return if (minutes == 1) "1 minute" else "$minutes minutes"
        }
}

data class DailyMindfulnessStats(
    val totalMindfulMinutes: Int = 0,
    val sessionCount: Int = 0,
    val date: Date = Date()
) {
    val hasMetGoal: Boolean
        get() = totalMindfulMinutes >= 10 // Default 10 minutes daily goal

    val formattedStats: String
        get() {
            val minuteText = if (totalMindfulMinutes == 1) "minute" else "minutes"
            val sessionText = if (sessionCount == 1) "session" else "sessions"
            return "$totalMindfulMinutes $minuteText in $sessionCount $sessionText"
        }
}

data class WeeklyMindfulnessProgress(
    val dailyMinutes: List<Int> = List(7) { 0 },
    val weekStart: Date = Date(),
    val totalWeeklyMinutes: Int = 0
) {
    val averageDailyMinutes: Double
        get() = if (dailyMinutes.isNotEmpty()) totalWeeklyMinutes.toDouble() / dailyMinutes.size else 0.0

    val daysWithSessions: Int
        get() = dailyMinutes.count { it > 0 }
}

data class MindfulnessAchievement(
    val title: String,
    val description: String,
    val isUnlocked: Boolean
)
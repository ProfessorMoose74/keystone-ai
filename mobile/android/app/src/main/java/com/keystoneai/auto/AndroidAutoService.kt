package com.keystoneai.auto

import android.content.Intent
import androidx.car.app.CarAppService
import androidx.car.app.R
import androidx.car.app.Session
import androidx.car.app.validation.HostValidator

class KeystoneAutoService : CarAppService() {

    override fun createHostValidator(): HostValidator {
        return if (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE != 0) {
            HostValidator.ALLOW_ALL_HOSTS_VALIDATOR
        } else {
            HostValidator.createAllowlistValidator(
                R.array.hosts_allowlist_sample
            )
        }
    }

    override fun onCreateSession(): Session {
        return KeystoneAutoSession()
    }
}

class KeystoneAutoSession : Session() {

    override fun onCreateScreen(intent: Intent): androidx.car.app.Screen {
        return when (intent.action) {
            "com.keystoneai.DAILY_WISDOM" -> DailyWisdomScreen(carContext)
            "com.keystoneai.QUICK_WISDOM" -> QuickWisdomScreen(carContext)
            else -> MainScreen(carContext)
        }
    }
}

// Main Screen for Android Auto
class MainScreen(carContext: androidx.car.app.CarContext) : androidx.car.app.Screen(carContext) {

    override fun onGetTemplate(): androidx.car.app.model.Template {
        return androidx.car.app.model.ListTemplate.Builder()
            .setSingleList(createMainMenuList())
            .setTitle("Keystone AI")
            .setHeaderAction(androidx.car.app.model.Action.APP_ICON)
            .build()
    }

    private fun createMainMenuList(): androidx.car.app.model.ItemList {
        return androidx.car.app.model.ItemList.Builder()
            .addItem(
                androidx.car.app.model.Row.Builder()
                    .setTitle("Daily Wisdom")
                    .setBrowsable(true)
                    .setOnClickListener {
                        screenManager.push(DailyWisdomScreen(carContext))
                    }
                    .build()
            )
            .addItem(
                androidx.car.app.model.Row.Builder()
                    .setTitle("Quick Topics")
                    .setBrowsable(true)
                    .setOnClickListener {
                        screenManager.push(QuickWisdomScreen(carContext))
                    }
                    .build()
            )
            .addItem(
                androidx.car.app.model.Row.Builder()
                    .setTitle("Voice Question")
                    .setOnClickListener {
                        // Trigger voice input
                        handleVoiceQuestion()
                    }
                    .build()
            )
            .addItem(
                androidx.car.app.model.Row.Builder()
                    .setTitle("Favorites")
                    .setBrowsable(true)
                    .setOnClickListener {
                        screenManager.push(FavoritesScreen(carContext))
                    }
                    .build()
            )
            .build()
    }

    private fun handleVoiceQuestion() {
        // Use Android Auto's voice input capability
        val voiceTemplate = androidx.car.app.model.MessageTemplate.Builder("Ask me anything about biblical wisdom, constitutional principles, or economic freedom.")
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Speak")
                    .setOnClickListener {
                        // This would integrate with voice recognition
                        startVoiceRecognition()
                    }
                    .build()
            )
            .addAction(androidx.car.app.model.Action.BACK)
            .build()

        screenManager.push(VoiceInputScreen(carContext))
    }

    private fun startVoiceRecognition() {
        // Integration with Android Auto voice recognition
        // This requires special permissions and Android Auto SDK integration
    }
}

// Daily Wisdom Screen
class DailyWisdomScreen(carContext: androidx.car.app.CarContext) : androidx.car.app.Screen(carContext) {

    private val autoManager = AndroidAutoManager()

    override fun onGetTemplate(): androidx.car.app.model.Template {
        val dailyWisdom = autoManager.getDailyWisdom()

        return androidx.car.app.model.MessageTemplate.Builder(dailyWisdom.wisdom)
            .setTitle("Today's Wisdom")
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Listen")
                    .setOnClickListener {
                        autoManager.speakText("${dailyWisdom.wisdom} From ${dailyWisdom.reference}")
                    }
                    .build()
            )
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Reflect")
                    .setOnClickListener {
                        screenManager.push(ReflectionScreen(carContext))
                    }
                    .build()
            )
            .addAction(androidx.car.app.model.Action.BACK)
            .build()
    }
}

// Quick Wisdom Screen
class QuickWisdomScreen(carContext: androidx.car.app.CarContext) : androidx.car.app.Screen(carContext) {

    private val autoManager = AndroidAutoManager()

    override fun onGetTemplate(): androidx.car.app.model.Template {
        return androidx.car.app.model.ListTemplate.Builder()
            .setSingleList(createQuickTopicsList())
            .setTitle("Quick Wisdom Topics")
            .setHeaderAction(androidx.car.app.model.Action.BACK)
            .build()
    }

    private fun createQuickTopicsList(): androidx.car.app.model.ItemList {
        val quickTopics = listOf(
            "Biblical Decision Making" to "How should I make important decisions?",
            "Work Ethics" to "What does the Bible say about work?",
            "Family Values" to "How should I treat my family?",
            "Money Management" to "What are biblical principles for finances?",
            "Leadership" to "How should I lead others?",
            "Patience & Peace" to "How can I find peace in difficult times?",
            "Government & Authority" to "What do the founders say about government?",
            "Economic Freedom" to "What is true economic liberty?"
        )

        val listBuilder = androidx.car.app.model.ItemList.Builder()

        quickTopics.forEach { (title, question) ->
            listBuilder.addItem(
                androidx.car.app.model.Row.Builder()
                    .setTitle(title)
                    .setOnClickListener {
                        showWisdomFor(question)
                    }
                    .build()
            )
        }

        return listBuilder.build()
    }

    private fun showWisdomFor(question: String) {
        val wisdom = autoManager.getWisdomFor(question)
        val wisdomScreen = WisdomResponseScreen(carContext, wisdom, question)
        screenManager.push(wisdomScreen)
    }
}

// Wisdom Response Screen
class WisdomResponseScreen(
    carContext: androidx.car.app.CarContext,
    private val wisdom: String,
    private val question: String
) : androidx.car.app.Screen(carContext) {

    private val autoManager = AndroidAutoManager()

    override fun onGetTemplate(): androidx.car.app.model.Template {
        return androidx.car.app.model.MessageTemplate.Builder(wisdom)
            .setTitle("Biblical Wisdom")
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Listen")
                    .setOnClickListener {
                        autoManager.speakText(wisdom)
                    }
                    .build()
            )
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Save")
                    .setOnClickListener {
                        // Save to favorites
                        autoManager.saveToFavorites(question, wisdom)
                        showToast("Saved to favorites")
                    }
                    .build()
            )
            .addAction(androidx.car.app.model.Action.BACK)
            .build()
    }

    private fun showToast(message: String) {
        carContext.getCarService(androidx.car.app.CarToast::class.java).showToast(message, androidx.car.app.CarToast.LENGTH_SHORT)
    }
}

// Favorites Screen
class FavoritesScreen(carContext: androidx.car.app.CarContext) : androidx.car.app.Screen(carContext) {

    private val autoManager = AndroidAutoManager()

    override fun onGetTemplate(): androidx.car.app.model.Template {
        return androidx.car.app.model.ListTemplate.Builder()
            .setSingleList(createFavoritesList())
            .setTitle("Favorite Wisdom")
            .setHeaderAction(androidx.car.app.model.Action.BACK)
            .build()
    }

    private fun createFavoritesList(): androidx.car.app.model.ItemList {
        val favorites = autoManager.getFavorites()
        val listBuilder = androidx.car.app.model.ItemList.Builder()

        if (favorites.isEmpty()) {
            listBuilder.addItem(
                androidx.car.app.model.Row.Builder()
                    .setTitle("No favorites yet")
                    .build()
            )
        } else {
            favorites.forEach { favorite ->
                listBuilder.addItem(
                    androidx.car.app.model.Row.Builder()
                        .setTitle(favorite.title)
                        .setOnClickListener {
                            showFavoriteWisdom(favorite)
                        }
                        .build()
                )
            }
        }

        return listBuilder.build()
    }

    private fun showFavoriteWisdom(favorite: FavoriteWisdom) {
        val wisdomScreen = WisdomResponseScreen(carContext, favorite.wisdom, favorite.title)
        screenManager.push(wisdomScreen)
    }
}

// Reflection Screen
class ReflectionScreen(carContext: androidx.car.app.CarContext) : androidx.car.app.Screen(carContext) {

    private val autoManager = AndroidAutoManager()

    override fun onGetTemplate(): androidx.car.app.model.Template {
        val reflection = autoManager.getReflectionPrompt()

        return androidx.car.app.model.MessageTemplate.Builder(reflection)
            .setTitle("Reflection")
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Listen")
                    .setOnClickListener {
                        autoManager.speakText(reflection)
                    }
                    .build()
            )
            .addAction(androidx.car.app.model.Action.BACK)
            .build()
    }
}

// Voice Input Screen
class VoiceInputScreen(carContext: androidx.car.app.CarContext) : androidx.car.app.Screen(carContext) {

    override fun onGetTemplate(): androidx.car.app.model.Template {
        return androidx.car.app.model.MessageTemplate.Builder("Ask me about biblical wisdom, constitutional principles, or economic freedom.")
            .setTitle("Voice Question")
            .addAction(
                androidx.car.app.model.Action.Builder()
                    .setTitle("Speak Now")
                    .setOnClickListener {
                        // This would integrate with car's voice system
                        handleVoiceInput()
                    }
                    .build()
            )
            .addAction(androidx.car.app.model.Action.BACK)
            .build()
    }

    private fun handleVoiceInput() {
        // Integration with Android Auto's voice capabilities
        // This requires proper Android Auto voice integration
    }
}

// Android Auto Manager
class AndroidAutoManager {
    private val speechSynthesizer = android.speech.tts.TextToSpeech(
        androidx.car.app.CarContext.getApplicationContext(),
        android.speech.tts.TextToSpeech.OnInitListener { status ->
            if (status == android.speech.tts.TextToSpeech.SUCCESS) {
                speechSynthesizer.language = java.util.Locale.US
                speechSynthesizer.setSpeechRate(0.8f) // Slower for driving safety
            }
        }
    )

    fun getDailyWisdom(): DailyWisdom {
        val calendar = java.util.Calendar.getInstance()
        val dayOfYear = calendar.get(java.util.Calendar.DAY_OF_YEAR)

        val dailyWisdomList = listOf(
            DailyWisdom("Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.", "Proverbs 3:5-6"),
            DailyWisdom("The fear of the Lord is the beginning of wisdom, and knowledge of the Holy One is understanding.", "Proverbs 9:10"),
            DailyWisdom("For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, to give you hope and a future.", "Jeremiah 29:11"),
            DailyWisdom("Cast all your anxiety on him because he cares for you.", "1 Peter 5:7"),
            DailyWisdom("And we know that in all things God works for the good of those who love him, who have been called according to his purpose.", "Romans 8:28")
        )

        val index = (dayOfYear - 1) % dailyWisdomList.size
        return dailyWisdomList[index]
    }

    fun getWisdomFor(question: String): String {
        return when {
            question.contains("decision", ignoreCase = true) ->
                "Trust in the Lord with all your heart and lean not on your own understanding. In all your ways submit to him, and he will make your paths straight. - Proverbs 3:5-6"

            question.contains("work", ignoreCase = true) ->
                "Whatever you do, work heartily, as for the Lord and not for men, knowing that from the Lord you will receive the inheritance as your reward. - Colossians 3:23-24"

            question.contains("family", ignoreCase = true) ->
                "Honor your father and mother, and love your neighbor as yourself. - Matthew 22:37-39"

            question.contains("money", ignoreCase = true) ->
                "For the love of money is a root of all kinds of evils. Be content with what you have. - 1 Timothy 6:10"

            question.contains("government", ignoreCase = true) ->
                "The government that governs least, governs best. Power should remain with the people. - Thomas Jefferson"

            question.contains("freedom", ignoreCase = true) ->
                "Where the Spirit of the Lord is, there is freedom. True liberty requires personal responsibility. - 2 Corinthians 3:17"

            else ->
                "The Lord is my shepherd; I shall not want. He makes me lie down in green pastures. - Psalm 23:1-2"
        }
    }

    fun getReflectionPrompt(): String {
        val prompts = listOf(
            "How can I show God's love in my driving and interactions today?",
            "What am I truly grateful for in this moment?",
            "How can I be a blessing to others I encounter?",
            "What would it look like to trust God more fully?",
            "How can I use my time wisely today?"
        )

        return prompts.random()
    }

    fun speakText(text: String) {
        if (speechSynthesizer.isSpeaking) {
            speechSynthesizer.stop()
        }
        speechSynthesizer.speak(text, android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, null)
    }

    fun saveToFavorites(question: String, wisdom: String) {
        // Save to local preferences or database
        val prefs = androidx.car.app.CarContext.getApplicationContext()
            .getSharedPreferences("auto_favorites", android.content.Context.MODE_PRIVATE)

        val favorites = getFavorites().toMutableList()
        favorites.add(FavoriteWisdom(question, wisdom))

        // Save as JSON string (simplified)
        prefs.edit().putString("favorites_json", favorites.toString()).apply()
    }

    fun getFavorites(): List<FavoriteWisdom> {
        // Load from local preferences
        return listOf(
            FavoriteWisdom("Trust in the Lord", "Trust in the Lord with all your heart - Proverbs 3:5"),
            FavoriteWisdom("God's Plans", "For I know the plans I have for you - Jeremiah 29:11"),
            FavoriteWisdom("Finding Strength", "I can do all things through Christ - Philippians 4:13")
        )
    }
}

data class DailyWisdom(val wisdom: String, val reference: String)
data class FavoriteWisdom(val title: String, val wisdom: String)
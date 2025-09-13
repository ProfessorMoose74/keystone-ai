package com.keystoneai.assistant

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.annotation.Keep
import com.google.assistant.appactions.capabilities.AppActionsCapability
import com.google.assistant.appactions.capabilities.BuiltinIntentCapability
import com.google.assistant.appactions.capabilities.CapabilityRegistry
import com.google.assistant.appactions.interaction.request.AppActionRequest
import com.google.assistant.appactions.interaction.response.AppActionResponse
import com.google.assistant.appactions.interaction.response.prompt.Prompt
import com.google.assistant.appactions.interaction.response.prompt.SimplePrompt
import com.keystoneai.data.model.ChatRequest
import com.keystoneai.data.model.ContextType
import com.keystoneai.data.repository.ChatRepository
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class GoogleAssistantService @Inject constructor(
    @ApplicationContext private val context: Context,
    private val chatRepository: ChatRepository
) {

    fun registerCapabilities(): CapabilityRegistry {
        return CapabilityRegistry.Builder()
            .addCapability(createAskKeystoneCapability())
            .addCapability(createDailyWisdomCapability())
            .addCapability(createQuickAnswerCapability())
            .build()
    }

    private fun createAskKeystoneCapability(): AppActionsCapability {
        return BuiltinIntentCapability.builder()
            .setIntentName("actions.intent.GET_THING")
            .setQueryPatterns(
                listOf(
                    "ask keystone about \$thing",
                    "get wisdom about \$thing",
                    "what does keystone say about \$thing",
                    "biblical guidance on \$thing",
                    "constitutional wisdom about \$thing",
                    "economic principles for \$thing"
                )
            )
            .setExecutionCallback { request ->
                handleAskKeystoneRequest(request)
            }
            .build()
    }

    private fun createDailyWisdomCapability(): AppActionsCapability {
        return BuiltinIntentCapability.builder()
            .setIntentName("actions.intent.OPEN_APP_FEATURE")
            .setQueryPatterns(
                listOf(
                    "get my daily wisdom",
                    "daily keystone wisdom",
                    "today's biblical wisdom",
                    "morning wisdom from keystone",
                    "daily scripture insight"
                )
            )
            .setExecutionCallback { request ->
                handleDailyWisdomRequest(request)
            }
            .build()
    }

    private fun createQuickAnswerCapability(): AppActionsCapability {
        return BuiltinIntentCapability.builder()
            .setIntentName("actions.intent.ANSWER_QUESTION")
            .setQueryPatterns(
                listOf(
                    "what does the bible say about \$question",
                    "constitutional view on \$question",
                    "austrian economics on \$question",
                    "keystone wisdom for \$question"
                )
            )
            .setExecutionCallback { request ->
                handleQuickAnswerRequest(request)
            }
            .build()
    }

    private fun handleAskKeystoneRequest(request: AppActionRequest): AppActionResponse {
        val thing = request.getParameter("thing")?.asString() ?: ""

        if (thing.isEmpty()) {
            return createPromptResponse("What would you like to ask Keystone AI about?")
        }

        return processQuestion("Tell me about $thing", ContextType.GENERAL)
    }

    private fun handleDailyWisdomRequest(request: AppActionRequest): AppActionResponse {
        val dailyWisdom = getDailyWisdom()

        val responseText = "${dailyWisdom.wisdom}\n\n— ${dailyWisdom.reference}"

        return AppActionResponse.builder()
            .setPrompt(
                Prompt.builder()
                    .appendSpeechText(responseText)
                    .appendDisplayText(responseText)
                    .build()
            )
            .build()
    }

    private fun handleQuickAnswerRequest(request: AppActionRequest): AppActionResponse {
        val question = request.getParameter("question")?.asString() ?: ""

        if (question.isEmpty()) {
            return createPromptResponse("What question do you have for Keystone AI?")
        }

        val context = when {
            question.contains("bible", ignoreCase = true) -> ContextType.PERSONAL
            question.contains("constitution", ignoreCase = true) -> ContextType.POLICY
            question.contains("economics", ignoreCase = true) -> ContextType.GENERAL
            else -> ContextType.GENERAL
        }

        return processQuestion(question, context)
    }

    private fun processQuestion(question: String, contextType: ContextType): AppActionResponse {
        // For Assistant responses, we need to provide immediate feedback
        // We'll use the local model for quick responses
        val coroutineScope = CoroutineScope(Dispatchers.IO)

        return try {
            // This is a simplified synchronous approach for Assistant
            // In production, you might want to use a callback-based approach
            val quickResponse = getQuickWisdom(question, contextType)

            AppActionResponse.builder()
                .setPrompt(
                    Prompt.builder()
                        .appendSpeechText(quickResponse)
                        .appendDisplayText(quickResponse)
                        .build()
                )
                .build()
        } catch (e: Exception) {
            createErrorResponse("I'm having trouble accessing my wisdom right now. Please try asking in the Keystone AI app.")
        }
    }

    private fun getQuickWisdom(question: String, contextType: ContextType): String {
        // Quick wisdom responses based on common patterns
        return when {
            question.contains("forgiveness", ignoreCase = true) ->
                "\"Be kind to one another, tenderhearted, forgiving one another, as God in Christ forgave you.\" (Ephesians 4:32) Remember that forgiveness is both a command and a gift from God that frees us from bitterness."

            question.contains("money", ignoreCase = true) || question.contains("wealth", ignoreCase = true) ->
                "\"For the love of money is a root of all kinds of evils.\" (1 Timothy 6:10) The Bible teaches us to be content with what we have and to use wealth as a tool for serving God and others."

            question.contains("government", ignoreCase = true) ->
                "The founders believed government should be limited and derive its power from the consent of the governed. As Jefferson said, \"The government that governs least, governs best.\""

            question.contains("freedom", ignoreCase = true) ->
                "True freedom comes from God and requires personal responsibility. As the founders understood, liberty without virtue leads to chaos. \"Where the Spirit of the Lord is, there is freedom.\" (2 Corinthians 3:17)"

            question.contains("work", ignoreCase = true) || question.contains("job", ignoreCase = true) ->
                "\"Whatever you do, work heartily, as for the Lord and not for men.\" (Colossians 3:23) Our work should glorify God and serve others."

            question.contains("leadership", ignoreCase = true) ->
                "Biblical leadership is servant leadership. \"Whoever wants to become great among you must be your servant.\" (Mark 10:43) Lead with humility, wisdom, and love."

            question.contains("decision", ignoreCase = true) ->
                "\"Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.\" (Proverbs 3:5-6)"

            else ->
                "That's a thoughtful question. For deeper wisdom on this topic, I recommend opening the Keystone AI app where I can provide more comprehensive guidance with full source citations."
        }
    }

    private fun getDailyWisdom(): DailyWisdom {
        val calendar = java.util.Calendar.getInstance()
        val dayOfYear = calendar.get(java.util.Calendar.DAY_OF_YEAR)

        val dailyWisdomList = listOf(
            DailyWisdom("Trust in the Lord with all your heart and lean not on your own understanding; in all your ways submit to him, and he will make your paths straight.", "Proverbs 3:5-6"),
            DailyWisdom("The fear of the Lord is the beginning of wisdom, and knowledge of the Holy One is understanding.", "Proverbs 9:10"),
            DailyWisdom("For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, to give you hope and a future.", "Jeremiah 29:11"),
            DailyWisdom("Cast all your anxiety on him because he cares for you.", "1 Peter 5:7"),
            DailyWisdom("And we know that in all things God works for the good of those who love him, who have been called according to his purpose.", "Romans 8:28"),
            DailyWisdom("Be strong and courageous. Do not be afraid or terrified because of them, for the Lord your God goes with you; he will never leave you nor forsake you.", "Deuteronomy 31:6"),
            DailyWisdom("The Lord is my shepherd, I lack nothing. He makes me lie down in green pastures, he leads me beside quiet waters, he refreshes my soul.", "Psalm 23:1-3"),
            DailyWisdom("Rejoice always, pray continually, give thanks in all circumstances; for this is God's will for you in Christ Jesus.", "1 Thessalonians 5:16-18"),
            DailyWisdom("But seek first his kingdom and his righteousness, and all these things will be given to you as well.", "Matthew 6:33"),
            DailyWisdom("I can do all this through him who gives me strength.", "Philippians 4:13")
        )

        val index = (dayOfYear - 1) % dailyWisdomList.size
        return dailyWisdomList[index]
    }

    private fun createPromptResponse(text: String): AppActionResponse {
        return AppActionResponse.builder()
            .setPrompt(
                Prompt.builder()
                    .appendSpeechText(text)
                    .appendDisplayText(text)
                    .build()
            )
            .build()
    }

    private fun createErrorResponse(text: String): AppActionResponse {
        return AppActionResponse.builder()
            .setPrompt(
                Prompt.builder()
                    .appendSpeechText(text)
                    .appendDisplayText(text)
                    .build()
            )
            .build()
    }
}

data class DailyWisdom(
    val wisdom: String,
    val reference: String
)

// Assistant Action Handler Activity
class AssistantActionHandler : android.app.Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val action = intent.action
        val query = intent.getStringExtra("query") ?: ""

        when (action) {
            "com.keystoneai.ASK_KEYSTONE" -> {
                handleAskKeystoneAction(query)
            }
            "com.keystoneai.DAILY_WISDOM" -> {
                handleDailyWisdomAction()
            }
            else -> {
                // Open main app
                val mainIntent = Intent(this, com.keystoneai.MainActivity::class.java)
                startActivity(mainIntent)
            }
        }

        finish()
    }

    private fun handleAskKeystoneAction(query: String) {
        val intent = Intent(this, com.keystoneai.MainActivity::class.java).apply {
            putExtra("auto_query", query)
            putExtra("source", "assistant")
        }
        startActivity(intent)
    }

    private fun handleDailyWisdomAction() {
        val intent = Intent(this, com.keystoneai.MainActivity::class.java).apply {
            putExtra("show_daily_wisdom", true)
            putExtra("source", "assistant")
        }
        startActivity(intent)
    }
}

// Common voice patterns for Google Assistant
object AssistantPatterns {
    val askPatterns = listOf(
        "ask keystone about {query}",
        "get wisdom about {query}",
        "what does keystone say about {query}",
        "biblical guidance on {query}",
        "constitutional wisdom about {query}",
        "economic principles for {query}",
        "keystone ai {query}",
        "tell me about {query} from keystone"
    )

    val dailyWisdomPatterns = listOf(
        "get my daily wisdom",
        "daily keystone wisdom",
        "today's biblical wisdom",
        "morning wisdom from keystone",
        "daily scripture insight",
        "keystone daily verse"
    )

    val quickAnswerPatterns = listOf(
        "what does the bible say about {topic}",
        "constitutional view on {topic}",
        "austrian economics on {topic}",
        "keystone wisdom for {topic}",
        "biblical perspective on {topic}",
        "founding fathers view on {topic}"
    )
}
import SwiftUI

struct ContentView: View {
    @StateObject private var authManager = AuthManager()
    @StateObject private var chatManager = ChatManager()
    @State private var showEducationalPopup = false
    
    var body: some View {
        Group {
            if authManager.isAuthenticated {
                MainTabView()
                    .environmentObject(authManager)
                    .environmentObject(chatManager)
                    .onAppear {
                        checkEducationalPopup()
                    }
            } else {
                LoginView()
                    .environmentObject(authManager)
            }
        }
        .sheet(isPresented: $showEducationalPopup) {
            EducationalPopupView(isPresented: $showEducationalPopup)
        }
    }
    
    private func checkEducationalPopup() {
        let viewCount = UserDefaults.standard.integer(forKey: "educationalPopupViewCount")
        if viewCount < 3 {
            showEducationalPopup = true
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var chatManager: ChatManager
    
    var body: some View {
        TabView {
            ChatView()
                .tabItem {
                    Image(systemName: "message")
                    Text("Chat")
                }
            
            ConversationsView()
                .tabItem {
                    Image(systemName: "list.bullet")
                    Text("History")
                }
            
            SourcesView()
                .tabItem {
                    Image(systemName: "book")
                    Text("Sources")
                }
            
            SettingsView()
                .tabItem {
                    Image(systemName: "gear")
                    Text("Settings")
                }
        }
        .accentColor(.blue)
    }
}

struct ChatView: View {
    @EnvironmentObject var chatManager: ChatManager
    @StateObject private var voiceService = VoiceService()
    @StateObject private var personalizationService = PersonalizationService()
    @State private var messageText = ""
    @State private var contextType: ContextType = .general
    @State private var showCitations = false
    @State private var showSuggestions = true
    @State private var showContextMenu = false
    @FocusState private var isInputFocused: Bool

    private let suggestedQuestions = [
        "What does the Bible say about leadership?",
        "Explain the First Amendment",
        "What is Austrian economics?",
        "How do I apply biblical wisdom daily?",
        "Constitutional principles for today",
        "Economic freedom and free markets"
    ]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Modern header with context selector
                headerView

                // Chat messages area
                chatMessagesView

                // Suggestions (when no messages)
                if chatManager.messages.isEmpty && showSuggestions {
                    suggestionsView
                }

                // Input area
                inputAreaView
            }
            .navigationBarHidden(true)
            .background(Color(.systemGroupedBackground))
            .sheet(isPresented: $showCitations) {
                CitationsView(citations: chatManager.lastCitations, isPresented: $showCitations)
            }
            .alert("Error", isPresented: .constant(!chatManager.errorMessage.isEmpty)) {
                Button("OK") {
                    chatManager.errorMessage = ""
                }
            } message: {
                Text(chatManager.errorMessage)
            }
        }
    }

    private var headerView: some View {
        VStack(spacing: 0) {
            HStack {
                // App logo and title
                HStack(spacing: 12) {
                    Image(systemName: "key.horizontal.fill")
                        .font(.title2)
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keystone AI")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text("Biblical • Constitutional • Economic")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                // Context menu button
                Button(action: { showContextMenu = true }) {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
                .contextMenu {
                    Button("New Chat") {
                        chatManager.startNewChat()
                    }
                    Button("Clear History") {
                        chatManager.clearHistory()
                    }
                    Button("Settings") {
                        // Navigate to settings
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            // Context type selector - modern pill style
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ContextType.allCases, id: \.self) { type in
                        Button(action: { contextType = type }) {
                            Text(type.displayName)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(contextType == type ? Color.blue : Color.gray.opacity(0.2))
                                )
                                .foregroundColor(contextType == type ? .white : .primary)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 8)

            Divider()
                .opacity(0.3)
        }
        .background(.ultraThinMaterial)
    }

    private var chatMessagesView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(chatManager.messages) { message in
                        ModernMessageView(message: message)
                            .id(message.id)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }

                    if chatManager.isLoading {
                        TypingIndicatorView()
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                }
                .padding(.top, 16)
            }
            .onChange(of: chatManager.messages.count) { _ in
                withAnimation(.easeOut(duration: 0.3)) {
                    if let lastMessage = chatManager.messages.last {
                        proxy.scrollTo(lastMessage.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var suggestionsView: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text("Welcome to Keystone AI")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Ask me anything about biblical wisdom, constitutional principles, or economic theory")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(suggestedQuestions.prefix(6), id: \.self) { question in
                    Button(action: {
                        messageText = question
                        sendMessage()
                        showSuggestions = false
                    }) {
                        Text(question)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.gray.opacity(0.1))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                                    )
                            )
                            .foregroundColor(.primary)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
        .padding(20)
    }

    private var inputAreaView: some View {
        VStack(spacing: 0) {
            // Citations bar (if any)
            if !chatManager.lastCitations.isEmpty {
                HStack {
                    Button(action: { showCitations = true }) {
                        HStack(spacing: 8) {
                            Image(systemName: "quote.bubble.fill")
                                .font(.caption)
                            Text("\(chatManager.lastCitations.count) sources cited")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(Color.blue.opacity(0.1))
                        )
                        .foregroundColor(.blue)
                    }

                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }

            // Main input area
            HStack(alignment: .bottom, spacing: 12) {
                // Voice input button
                Button(action: handleVoiceInput) {
                    Image(systemName: voiceService.isListening ? "mic.fill" : "mic")
                        .font(.title3)
                        .foregroundColor(voiceService.isListening ? .red : .blue)
                        .frame(width: 40, height: 40)
                        .background(
                            Circle()
                                .fill(voiceService.isListening ? Color.red.opacity(0.1) : Color.blue.opacity(0.1))
                        )
                }
                .buttonStyle(PlainButtonStyle())

                // Text input field
                HStack {
                    TextField("Message Keystone AI...", text: $messageText, axis: .vertical)
                        .textFieldStyle(PlainTextFieldStyle())
                        .lineLimit(1...6)
                        .focused($isInputFocused)
                        .onSubmit {
                            sendMessage()
                        }

                    // Send button
                    Button(action: sendMessage) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || chatManager.isLoading ? Color.gray : Color.blue)
                            )
                    }
                    .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || chatManager.isLoading)
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.gray.opacity(0.1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24)
                                .stroke(isInputFocused ? Color.blue : Color.gray.opacity(0.2), lineWidth: 1)
                        )
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
        }
    }
    
    private func sendMessage() {
        let message = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        
        messageText = ""
        chatManager.sendMessage(message, contextType: contextType.rawValue)
    }
    
    private func handleVoiceInput() {
        if voiceService.isListening {
            voiceService.stopListening()
            messageText = voiceService.transcribedText
        } else {
            Task {
                let hasPermissions = await voiceService.requestPermissions()
                if hasPermissions {
                    voiceService.startListening()
                }
            }
        }
    }
}

// MARK: - Modern Message Views

struct ModernMessageView: View {
    let message: Message
    @State private var showCopyConfirmation = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if message.role == .user {
                Spacer(minLength: 60)
                userMessageView
            } else {
                assistantMessageView
                Spacer(minLength: 60)
            }
        }
    }

    private var userMessageView: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack {
                Spacer()
                Text(message.content)
                    .font(.system(.body, design: .default))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.blue)
                    )
                    .foregroundColor(.white)
                    .contextMenu {
                        Button(action: copyMessage) {
                            Label("Copy", systemImage: "doc.on.doc")
                        }
                    }
            }

            Text(formatTimestamp(message.timestamp))
                .font(.caption2)
                .foregroundColor(.secondary)
                .padding(.trailing, 16)
        }
    }

    private var assistantMessageView: some View {
        HStack(alignment: .top, spacing: 12) {
            // Avatar
            Image(systemName: "key.horizontal.fill")
                .font(.title3)
                .foregroundColor(.white)
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )

            VStack(alignment: .leading, spacing: 8) {
                Text("Keystone AI")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)

                Text(message.content)
                    .font(.system(.body, design: .default))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.gray.opacity(0.1))
                    )
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .contextMenu {
                        Button(action: copyMessage) {
                            Label("Copy", systemImage: "doc.on.doc")
                        }
                        if let citations = message.citations, !citations.isEmpty {
                            Button("View Sources") {
                                // Handle sources view
                            }
                        }
                    }

                // Citations and actions
                HStack(spacing: 12) {
                    if let citations = message.citations, !citations.isEmpty {
                        Button(action: {}) {
                            HStack(spacing: 4) {
                                Image(systemName: "link")
                                    .font(.caption)
                                Text("\(citations.count)")
                                    .font(.caption)
                                    .fontWeight(.medium)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(Color.blue.opacity(0.1))
                            )
                            .foregroundColor(.blue)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }

                    Text(formatTimestamp(message.timestamp))
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Spacer()

                    // Action buttons
                    HStack(spacing: 8) {
                        Button(action: copyMessage) {
                            Image(systemName: showCopyConfirmation ? "checkmark" : "doc.on.doc")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(PlainButtonStyle())

                        Button(action: {}) {
                            Image(systemName: "arrow.turn.up.left")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(PlainButtonStyle())

                        Button(action: {}) {
                            Image(systemName: "ellipsis")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.leading, 16)
            }
        }
    }

    private func copyMessage() {
        UIPasteboard.general.string = message.content
        showCopyConfirmation = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            showCopyConfirmation = false
        }
    }

    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct TypingIndicatorView: View {
    @State private var animationPhase = 0

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Avatar
            Image(systemName: "key.horizontal.fill")
                .font(.title3)
                .foregroundColor(.white)
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )

            VStack(alignment: .leading, spacing: 8) {
                Text("Keystone AI")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)

                HStack(spacing: 4) {
                    ForEach(0..<3) { index in
                        Circle()
                            .fill(Color.secondary.opacity(0.5))
                            .frame(width: 8, height: 8)
                            .scaleEffect(animationPhase == index ? 1.2 : 0.8)
                            .animation(
                                Animation.easeInOut(duration: 0.6)
                                    .repeatForever()
                                    .delay(Double(index) * 0.2),
                                value: animationPhase
                            )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.gray.opacity(0.1))
                )
            }
        }
        .onAppear {
            animationPhase = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                animationPhase = 1
            }
        }
    }
}

#Preview {
    ContentView()
}
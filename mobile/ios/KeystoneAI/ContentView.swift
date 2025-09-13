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
    @State private var messageText = ""
    @State private var contextType: ContextType = .general
    @State private var showCitations = false
    @State private var isListening = false
    
    var body: some View {
        NavigationView {
            VStack {
                // Context Type Picker
                Picker("Context Type", selection: $contextType) {
                    ForEach(ContextType.allCases, id: \.self) { type in
                        Text(type.displayName).tag(type)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()
                
                // Messages List
                ScrollViewReader { proxy in
                    List {
                        ForEach(chatManager.messages) { message in
                            MessageBubbleView(message: message)
                                .listRowSeparator(.hidden)
                        }
                        
                        if chatManager.isLoading {
                            HStack {
                                Spacer()
                                ProgressView()
                                    .scaleEffect(0.8)
                                Spacer()
                            }
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(PlainListStyle())
                    .onChange(of: chatManager.messages.count) { _ in
                        if let lastMessage = chatManager.messages.last {
                            proxy.scrollTo(lastMessage.id, anchor: .bottom)
                        }
                    }
                }
                
                // Input Area
                VStack {
                    if !chatManager.lastCitations.isEmpty {
                        Button(action: { showCitations = true }) {
                            HStack {
                                Image(systemName: "quote.bubble")
                                Text("View \(chatManager.lastCitations.count) Citations")
                            }
                        }
                        .buttonStyle(BorderedButtonStyle())
                        .padding(.bottom, 5)
                    }
                    
                    HStack {
                        TextField("Ask a question...", text: $messageText, axis: .vertical)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .lineLimit(1...4)
                        
                        Button(action: startVoiceInput) {
                            Image(systemName: isListening ? "mic.fill" : "mic")
                                .foregroundColor(isListening ? .red : .blue)
                        }
                        .buttonStyle(BorderedButtonStyle())
                        
                        Button(action: sendMessage) {
                            Image(systemName: "paperplane.fill")
                        }
                        .buttonStyle(BorderedProminentButtonStyle())
                        .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || chatManager.isLoading)
                    }
                    .padding()
                }
            }
            .navigationTitle("Keystone AI")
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
    
    private func sendMessage() {
        let message = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        
        messageText = ""
        chatManager.sendMessage(message, contextType: contextType.rawValue)
    }
    
    private func startVoiceInput() {
        // Implement voice input using Speech framework
        isListening.toggle()
    }
}

struct MessageBubbleView: View {
    let message: Message
    
    var body: some View {
        HStack {
            if message.role == .user {
                Spacer()
            }
            
            VStack(alignment: message.role == .user ? .trailing : .leading) {
                Text(message.role == .user ? "You" : "Keystone AI")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(message.content)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(message.role == .user ? Color.blue : Color.gray.opacity(0.2))
                    )
                    .foregroundColor(message.role == .user ? .white : .primary)
                
                if let citations = message.citations, !citations.isEmpty {
                    Text("\(citations.count) source\(citations.count > 1 ? "s" : "") cited")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            if message.role == .assistant {
                Spacer()
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
    }
}

#Preview {
    ContentView()
}
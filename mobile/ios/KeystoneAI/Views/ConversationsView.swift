import SwiftUI

struct ConversationsView: View {
    @EnvironmentObject var chatManager: ChatManager
    @State private var showingNewConversation = false

    var body: some View {
        NavigationView {
            List {
                ForEach(chatManager.conversations) { conversation in
                    ConversationRowView(conversation: conversation)
                        .onTapGesture {
                            chatManager.loadMessages(for: conversation.id)
                        }
                }
                .onDelete(perform: deleteConversations)
            }
            .navigationTitle("Conversations")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingNewConversation = true }) {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
            }
            .refreshable {
                chatManager.loadConversations()
            }
            .onAppear {
                chatManager.loadConversations()
            }
            .alert("New Conversation", isPresented: $showingNewConversation) {
                Button("Start") {
                    chatManager.startNewConversation()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Start a new conversation? This will clear your current chat.")
            }
        }
    }

    private func deleteConversations(offsets: IndexSet) {
        // TODO: Implement conversation deletion
        // chatManager.deleteConversations(at: offsets)
    }
}

struct ConversationRowView: View {
    let conversation: Conversation

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(conversation.title)
                .font(.headline)
                .lineLimit(2)

            HStack {
                Text(conversation.createdAt, style: .date)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                Text(conversation.updatedAt, style: .relative)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    ConversationsView()
        .environmentObject(ChatManager())
}
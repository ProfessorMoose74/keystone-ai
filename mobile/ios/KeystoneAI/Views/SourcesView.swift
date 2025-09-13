import SwiftUI

struct SourcesView: View {
    @State private var sources: [Source] = []
    @State private var selectedCategory = "All"
    @State private var searchText = ""
    @State private var isLoading = false

    private let categories = ["All", "Biblical", "Constitutional", "Economic", "Philosophical"]

    var filteredSources: [Source] {
        let filtered = selectedCategory == "All" ? sources : sources.filter { $0.category == selectedCategory.lowercased() }

        if searchText.isEmpty {
            return filtered
        } else {
            return filtered.filter { source in
                source.title.localizedCaseInsensitiveContains(searchText) ||
                source.author?.localizedCaseInsensitiveContains(searchText) == true ||
                source.content.localizedCaseInsensitiveContains(searchText)
            }
        }
    }

    var body: some View {
        NavigationView {
            VStack {
                // Category Picker
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(categories, id: \.self) { category in
                            CategoryChip(
                                title: category,
                                isSelected: selectedCategory == category
                            ) {
                                selectedCategory = category
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical, 8)

                // Sources List
                if isLoading {
                    Spacer()
                    ProgressView("Loading sources...")
                    Spacer()
                } else {
                    List {
                        ForEach(filteredSources) { source in
                            NavigationLink(destination: SourceDetailView(source: source)) {
                                SourceRowView(source: source)
                            }
                        }
                    }
                    .searchable(text: $searchText, prompt: "Search sources...")
                    .refreshable {
                        await loadSources()
                    }
                }
            }
            .navigationTitle("Sources")
            .onAppear {
                Task {
                    await loadSources()
                }
            }
        }
    }

    private func loadSources() async {
        isLoading = true

        // TODO: Load actual sources from API
        // For now, create sample sources
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        sources = [
            Source(
                id: 1,
                title: "Book of Proverbs",
                author: "King Solomon",
                category: "biblical",
                content: "The beginning of wisdom is the fear of the Lord...",
                metadata: ["translation": "Ethiopian Orthodox", "books": "81"],
                createdAt: Date()
            ),
            Source(
                id: 2,
                title: "Constitution of the United States",
                author: "Founding Fathers",
                category: "constitutional",
                content: "We the People of the United States...",
                metadata: ["ratified": "1788", "amendments": "27"],
                createdAt: Date()
            ),
            Source(
                id: 3,
                title: "Human Action",
                author: "Ludwig von Mises",
                category: "economic",
                content: "Human action is purposeful behavior...",
                metadata: ["school": "Austrian", "year": "1949"],
                createdAt: Date()
            )
        ]

        isLoading = false
    }
}

struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Color.blue : Color(.systemGray5))
                .foregroundColor(isSelected ? .white : .primary)
                .cornerRadius(20)
        }
    }
}

struct SourceRowView: View {
    let source: Source

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(source.title)
                .font(.headline)
                .lineLimit(1)

            if let author = source.author {
                Text("by \(author)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Text(source.content.prefix(100) + "...")
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)

            HStack {
                Text(source.category.capitalized)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(4)

                Spacer()
            }
        }
        .padding(.vertical, 4)
    }
}

struct SourceDetailView: View {
    let source: Source

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(source.title)
                    .font(.largeTitle)
                    .fontWeight(.bold)

                if let author = source.author {
                    Text("by \(author)")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }

                Text(source.category.capitalized)
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(6)

                Divider()

                Text(source.content)
                    .font(.body)
                    .lineSpacing(2)

                if !source.metadata.isEmpty {
                    Divider()

                    Text("Metadata")
                        .font(.headline)

                    ForEach(Array(source.metadata.keys), id: \.self) { key in
                        HStack {
                            Text(key.capitalized + ":")
                                .fontWeight(.medium)
                            Spacer()
                            Text(source.metadata[key] ?? "")
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: shareSource) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
    }

    private func shareSource() {
        let shareText = "\(source.title)\n\(source.author ?? "")\n\n\(source.content)\n\nShared from Keystone AI"

        let activityController = UIActivityViewController(
            activityItems: [shareText],
            applicationActivities: nil
        )

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityController, animated: true)
        }
    }
}

#Preview {
    SourcesView()
}
import SwiftUI

struct EducationalPopupView: View {
    @Binding var isPresented: Bool
    @State private var currentPage = 0

    private let pages = [
        PopupPage(
            title: "Welcome to Keystone AI",
            content: "Your guide to biblical wisdom, constitutional principles, and economic freedom.",
            icon: "key.horizontal"
        ),
        PopupPage(
            title: "Ethiopian Orthodox Bible",
            content: "We use the complete 81-book Ethiopian Orthodox Bible, preserving the full canonical tradition including 1 Enoch, Jubilees, and other texts excluded from Western canons.",
            icon: "book.closed"
        ),
        PopupPage(
            title: "Principled AI",
            content: "Every response is weighted by biblical truth (40%), natural rights (30%), economic wisdom (20%), and prudential judgment (10%).",
            icon: "scalemass"
        ),
        PopupPage(
            title: "Complete Sources",
            content: "All guidance includes full citations from the Ethiopian Orthodox Bible, American founding documents, and classical conservative economic theory.",
            icon: "quote.bubble"
        )
    ]

    var body: some View {
        NavigationView {
            VStack {
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        PopupPageView(page: pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
                .indexViewStyle(PageIndexViewStyle(backgroundDisplayMode: .always))

                HStack(spacing: 20) {
                    if currentPage > 0 {
                        Button("Previous") {
                            withAnimation {
                                currentPage -= 1
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    } else {
                        Spacer()
                    }

                    Spacer()

                    if currentPage < pages.count - 1 {
                        Button("Next") {
                            withAnimation {
                                currentPage += 1
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    } else {
                        Button("Get Started") {
                            incrementViewCount()
                            isPresented = false
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Skip") {
                        incrementViewCount()
                        isPresented = false
                    }
                }
            }
        }
    }

    private func incrementViewCount() {
        let currentCount = UserDefaults.standard.integer(forKey: "educationalPopupViewCount")
        UserDefaults.standard.set(currentCount + 1, forKey: "educationalPopupViewCount")
    }
}

struct PopupPage {
    let title: String
    let content: String
    let icon: String
}

struct PopupPageView: View {
    let page: PopupPage

    var body: some View {
        VStack(spacing: 30) {
            Spacer()

            Image(systemName: page.icon)
                .font(.system(size: 80))
                .foregroundColor(.blue)

            VStack(spacing: 15) {
                Text(page.title)
                    .font(.title)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text(page.content)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)
                    .lineLimit(nil)
            }
            .padding(.horizontal, 30)

            Spacer()
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color(.systemGray5))
            .foregroundColor(.primary)
            .cornerRadius(8)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

#Preview {
    EducationalPopupView(isPresented: .constant(true))
}
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var authManager: AuthManager
    @State private var showingEducationalPopup = false
    @State private var notificationsEnabled = true
    @State private var voiceEnabled = true
    @State private var darkModeEnabled = false
    @State private var showingLogoutAlert = false

    var body: some View {
        NavigationView {
            List {
                // User Section
                Section("Account") {
                    if let user = authManager.currentUser {
                        HStack {
                            Image(systemName: "person.circle")
                                .font(.title2)
                                .foregroundColor(.blue)

                            VStack(alignment: .leading) {
                                Text(user.username)
                                    .font(.headline)
                                Text(user.email)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }

                    Button(action: { showingLogoutAlert = true }) {
                        HStack {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundColor(.red)
                            Text("Sign Out")
                                .foregroundColor(.red)
                        }
                    }
                }

                // App Settings
                Section("Preferences") {
                    HStack {
                        Image(systemName: "bell")
                        Toggle("Notifications", isOn: $notificationsEnabled)
                    }

                    HStack {
                        Image(systemName: "mic")
                        Toggle("Voice Input", isOn: $voiceEnabled)
                    }

                    HStack {
                        Image(systemName: "moon")
                        Toggle("Dark Mode", isOn: $darkModeEnabled)
                    }
                }

                // Information Section
                Section("Information") {
                    Button(action: { showingEducationalPopup = true }) {
                        HStack {
                            Image(systemName: "info.circle")
                            Text("About Keystone AI")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    NavigationLink(destination: PrincipleWeightsView()) {
                        HStack {
                            Image(systemName: "scalemass")
                            Text("Principle Weights")
                        }
                    }

                    NavigationLink(destination: SourcesInfoView()) {
                        HStack {
                            Image(systemName: "book.closed")
                            Text("Source Information")
                        }
                    }

                    Button(action: openPrivacyPolicy) {
                        HStack {
                            Image(systemName: "hand.raised")
                            Text("Privacy Policy")
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // App Info
                Section("App") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Text("Model Status")
                        Spacer()
                        Text("Online")
                            .foregroundColor(.green)
                    }
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingEducationalPopup) {
                EducationalPopupView(isPresented: $showingEducationalPopup)
            }
            .alert("Sign Out", isPresented: $showingLogoutAlert) {
                Button("Sign Out", role: .destructive) {
                    authManager.logout()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to sign out?")
            }
        }
    }

    private func openPrivacyPolicy() {
        // TODO: Open privacy policy URL
    }
}

struct PrincipleWeightsView: View {
    var body: some View {
        List {
            PrincipleWeightRow(
                title: "Divine Law",
                weight: 0.4,
                description: "Biblical principles and moral foundations from Ethiopian Orthodox tradition",
                color: .purple
            )

            PrincipleWeightRow(
                title: "Natural Rights",
                weight: 0.3,
                description: "Individual liberty and constitutional principles",
                color: .blue
            )

            PrincipleWeightRow(
                title: "Economic Wisdom",
                weight: 0.2,
                description: "Austrian/Chicago school market principles",
                color: .green
            )

            PrincipleWeightRow(
                title: "Prudential Judgment",
                weight: 0.1,
                description: "Practical wisdom and historical precedent",
                color: .orange
            )
        }
        .navigationTitle("Principle Weights")
        .navigationBarTitleDisplayMode(.large)
    }
}

struct PrincipleWeightRow: View {
    let title: String
    let weight: Double
    let description: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                Text("\(Int(weight * 100))%")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(color)
            }

            ProgressView(value: weight)
                .progressViewStyle(LinearProgressViewStyle(tint: color))

            Text(description)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 8)
    }
}

struct SourcesInfoView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Ethiopian Orthodox Bible")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("The complete 81-book canonical text preserving pre-Nicaea Christianity, including 1 Enoch, Jubilees, Kebra Nagast, and other texts excluded from Western canons.")
                    .font(.body)

                Divider()

                Text("American Founding Framework")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Declaration of Independence, Constitution, Bill of Rights, Federalist Papers, Anti-Federalist Papers, and writings from key founders including Washington, Jefferson, Madison, Hamilton, and others.")
                    .font(.body)

                Divider()

                Text("Classical Liberal Philosophy")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Works from John Locke, Montesquieu, Edmund Burke, Alexis de Tocqueville, Frédéric Bastiat, and other foundational thinkers in the classical liberal tradition.")
                    .font(.body)

                Divider()

                Text("Economic Theory")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Austrian School (Mises, Hayek, Rothbard), Chicago School (Friedman, Sowell), and Public Choice Theory (Buchanan, Hazlitt) perspectives on free markets and economic freedom.")
                    .font(.body)
            }
            .padding()
        }
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.large)
    }
}

#Preview {
    SettingsView()
        .environmentObject(AuthManager())
}
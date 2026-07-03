import SwiftUI

struct HomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var isSyncing = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        // Header
                        HStack(spacing: 12) {
                            Image("iah-logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("IAH Comply")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.white)
                                Text("Document Management Portal")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.55))
                            }
                            Spacer()
                            Button { startSync() } label: {
                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: isSyncing ? "arrow.triangle.2.circlepath" : "arrow.clockwise")
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundColor(.white)
                                        .frame(width: 40, height: 40)
                                        .background(Color.white.opacity(0.1))
                                        .cornerRadius(12)
                                    if appState.needsSync {
                                        Text(syncBadgeText)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.white)
                                            .frame(minWidth: 18, minHeight: 18)
                                            .background(Capsule().fill(Color.red))
                                            .overlay(Capsule().stroke(Color.black, lineWidth: 2))
                                            .offset(x: 5, y: -5)
                                    }
                                }
                            }
                            .disabled(isSyncing)
                            .accessibilityLabel("Sync updates")
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 16)

                        SharePointStatusBanner(
                            isSignedIn: appState.graphAccessToken != nil,
                            syncSucceeded: appState.lastSharePointSyncSucceeded,
                            message: appState.microsoftAuthMessage,
                            lastSyncedAt: appState.lastSyncedAt
                        )
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)

                        // Pending Banner
                        if appState.pendingCircularsCount > 0 {
                            NavigationLink(destination: CircularsListView()) {
                                HStack(spacing: 10) {
                                    Circle()
                                        .fill(Color.orange)
                                        .frame(width: 8, height: 8)
                                    Text("\(appState.pendingCircularsCount) circular\(appState.pendingCircularsCount == 1 ? "" : "s") pending your signature")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(.white)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.5))
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.07))
                                .cornerRadius(12)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 16)
                            }
                        }

                        // Section Label
                        HStack {
                            Text("DOCUMENT LIBRARY")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.45))
                                .tracking(1.2)
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)

                        // Folder Cards
                        VStack(spacing: 14) {
                            NavigationLink(destination: ManualsView()) {
                                FolderCard(
                                    title: "Manuals",
                                    subtitle: "Aircraft technical & maintenance documents",
                                    icon: "book.fill",
                                    color: Color(hex: "2564AA"),
                                    count: appState.documents.count,
                                    badge: nil
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink(destination: CircularsListView()) {
                                FolderCard(
                                    title: "Circulars & Bulletins",
                                    subtitle: "Compliance documents requiring your signature",
                                    icon: "bell.fill",
                                    color: Color(hex: "5D2BAE"),
                                    count: appState.circulars.count,
                                    badge: appState.pendingCircularsCount > 0 ? appState.pendingCircularsCount : nil
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink(destination: CompanyDocsView()) {
                                FolderCard(
                                    title: "Company Documents",
                                    subtitle: "Policies, handbooks & regulatory documents",
                                    icon: "briefcase.fill",
                                    color: Color(hex: "3A59AA"),
                                    count: appState.companyDocs.count,
                                    badge: nil
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 32)
                    }
                }
            }
            .navigationBarHidden(true)
        }
    }

    private func startSync() {
        guard !isSyncing else { return }
        isSyncing = true
        Task {
            _ = await appState.syncSharePointReadOnly()
            await MainActor.run {
                isSyncing = false
            }
        }
    }

    private var syncBadgeText: String {
        guard appState.pendingSyncUpdates > 0 else { return "!" }
        return appState.pendingSyncUpdates > 99 ? "99+" : "\(appState.pendingSyncUpdates)"
    }
}

struct SharePointStatusBanner: View {
    let isSignedIn: Bool
    let syncSucceeded: Bool
    let message: String?
    let lastSyncedAt: Date?

    private var dateText: String? {
        guard let lastSyncedAt else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: lastSyncedAt)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(iconColor)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))

            VStack(alignment: .leading, spacing: 3) {
                Text(titleText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)

                Text(detailText)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.55))
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        )
    }

    private var titleText: String {
        if syncSucceeded { return "SharePoint Synced" }
        if isSignedIn { return "SharePoint Sync Error" }
        return "SharePoint Sign In"
    }

    private var iconName: String {
        if syncSucceeded { return "checkmark.icloud.fill" }
        if isSignedIn { return "exclamationmark.icloud.fill" }
        return "icloud.and.arrow.down"
    }

    private var iconColor: Color {
        if syncSucceeded { return Color(hex: "86EFAC") }
        if isSignedIn { return Color(hex: "FCA5A5") }
        return Color(hex: "7BB4E8")
    }

    private var detailText: String {
        if let dateText {
            if let message, !message.isEmpty {
                return "\(message) Last synced \(dateText)."
            }
            return "Last synced \(dateText)."
        }

        if let message, !message.isEmpty {
            return message
        }

        return "Tap the sync button to sign in and check SharePoint updates."
    }
}

// MARK: - Folder Card
struct FolderCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let count: Int
    let badge: Int?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                // Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 54, height: 54)
                    Image(systemName: icon)
                        .font(.system(size: 24))
                        .foregroundColor(.white)
                }
                .padding(.bottom, 16)

                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.bottom, 4)

                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.75))
                    .padding(.bottom, 20)

                HStack {
                    Text("\(count) document\(count == 1 ? "" : "s")")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(8)
                        .background(Circle().fill(Color.white.opacity(0.2)))
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [color, color.opacity(0.8)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(20)

            // Badge
            if let badge = badge {
                Text("\(badge)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(minWidth: 26, minHeight: 26)
                    .background(Circle().fill(Color.red))
                    .padding(14)
            }
        }
    }
}

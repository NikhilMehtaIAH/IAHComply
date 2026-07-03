import SwiftUI

struct AdminAction: Identifiable {
    let id = UUID()
    let label: String
    let subtitle: String
    let icon: String
    let color: Color
    let bg: Color
}

struct AdminDashboardView: View {
    @EnvironmentObject var appState: AppState

    private let actions: [AdminAction] = [
        AdminAction(label: "Upload Manual",      subtitle: "Add a new document to a fleet folder",       icon: "arrow.up.doc.fill",      color: Color(hex: "2564AA"), bg: Color(hex: "1C2B4A")),
        AdminAction(label: "Issue Circular",     subtitle: "Create a new circular or bulletin",          icon: "bell.badge.fill",         color: Color(hex: "5D2BAE"), bg: Color(hex: "261244")),
        AdminAction(label: "Manage Documents",   subtitle: "View, edit or remove existing documents",    icon: "folder.fill",             color: Color(hex: "484CAA"), bg: Color(hex: "1E204A")),
        AdminAction(label: "Manage Aircraft",    subtitle: "Add future aircraft to Manuals",             icon: "airplane.circle.fill",    color: Color(hex: "2564AA"), bg: Color(hex: "1C2B4A")),
        AdminAction(label: "Add Company Doc",    subtitle: "Publish a new company document",             icon: "doc.badge.plus",          color: Color(hex: "16A34A"), bg: Color(hex: "0D2B16")),
        AdminAction(label: "Manage Company Docs", subtitle: "View or remove company documents",           icon: "doc.richtext.fill",       color: Color(hex: "16A34A"), bg: Color(hex: "0D2B16")),
        AdminAction(label: "Manage Categories",  subtitle: "Add, rename or remove document categories",  icon: "tag.fill",                color: Color(hex: "484CAA"), bg: Color(hex: "1E204A")),
        AdminAction(label: "Compliance Report",  subtitle: "Track employee signature statuses",          icon: "chart.bar.doc.horizontal",color: Color(hex: "3A59AA"), bg: Color(hex: "1A2545")),
        AdminAction(label: "SharePoint Storage", subtitle: "Link the app to your document library",       icon: "externaldrive.connected.to.line.below", color: Color(hex: "2564AA"), bg: Color(hex: "1C2B4A")),
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // Stats
                    HStack(spacing: 10) {
                        AdminStat(label: "Documents", value: appState.documents.count,  accent: "FFFFFF")
                        AdminStat(label: "Circulars",  value: appState.circulars.count,  accent: "FFFFFF")
                        AdminStat(label: "Unsigned",
                                  value: appState.circulars.filter { $0.signatures.isEmpty }.count,
                                  accent: "FCA5A5")
                    }

                    // Actions
                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader("ACTIONS")
                        VStack(spacing: 12) {
                            ForEach(actions) { action in
                                NavigationLink(destination: adminDestination(for: action.label)) {
                                    AdminActionRow(action: action)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Hint
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundColor(.white.opacity(0.4))
                        Text("Admin actions update the connected SharePoint library. Upload and delete require Graph write permissions.")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.4))
                            .lineSpacing(3)
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.04))
                    .cornerRadius(10)

                    // Sign out
                    Button {
                        Task { await appState.signOutOfMicrosoft() }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.right.square")
                            Text("Sign Out of Microsoft")
                                .font(.system(size: 15, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.06))
                        .cornerRadius(12)
                    }
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Admin Panel")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await appState.signOutOfMicrosoft() }
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .foregroundColor(.white.opacity(0.8))
            }
        }
    }

    @ViewBuilder
    func adminDestination(for label: String) -> some View {
        switch label {
        case "Upload Manual":      AdminUploadManualView()
        case "Issue Circular":     AdminIssueCircularView()
        case "Manage Documents":   AdminManageDocsView()
        case "Manage Aircraft":    AdminManageAircraftView()
        case "Add Company Doc":    AdminUploadCompanyDocView()
        case "Manage Company Docs": AdminManageCompanyDocsView()
        case "Manage Categories":  AdminManageCategoriesView()
        case "Compliance Report":  AdminComplianceView()
        case "SharePoint Storage": AdminSharePointSettingsView()
        default:                   EmptyView()
        }
    }
}

// MARK: - Subviews
struct AdminStat: View {
    let label: String
    let value: Int
    let accent: String

    var body: some View {
        VStack(spacing: 3) {
            Text("\(value)").font(.system(size: 22, weight: .bold)).foregroundColor(Color(hex: accent))
            Text(label).font(.system(size: 11)).foregroundColor(Color(hex: accent).opacity(0.7))
        }
        .frame(maxWidth: .infinity).padding(10)
        .background(Color.white.opacity(0.08)).cornerRadius(10)
    }
}

struct SectionHeader: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.white.opacity(0.4))
            .tracking(1.2)
            .padding(.bottom, 10)
    }
}

struct AdminActionRow: View {
    let action: AdminAction
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(action.bg).frame(width: 50, height: 50)
                Image(systemName: action.icon).font(.system(size: 20)).foregroundColor(action.color)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(action.label).font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                Text(action.subtitle).font(.system(size: 12)).foregroundColor(.white.opacity(0.5))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 13)).foregroundColor(.white.opacity(0.3))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        )
    }
}

struct ChangeAccessCodeSheet: View {
    let currentCode: String
    let onSave: (String) -> Void
    @State private var code = ""
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "0A0A0A").ignoresSafeArea()
                VStack(spacing: 20) {
                    VStack(spacing: 6) {
                        Image(systemName: "key.fill").font(.system(size: 36)).foregroundColor(Color(hex: "2564AA"))
                        Text("Change Access Code").font(.system(size: 20, weight: .bold)).foregroundColor(.white)
                        Text("The new code will be required for all new app logins.")
                            .font(.system(size: 13)).foregroundColor(.white.opacity(0.55)).multilineTextAlignment(.center)
                    }.padding(.top, 12)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("New Access Code").font(.system(size: 13, weight: .medium)).foregroundColor(.white.opacity(0.6))
                        TextField("", text: $code)
                            .placeholder(when: code.isEmpty) { Text(currentCode).foregroundColor(.white.opacity(0.35)) }
                            .font(.system(size: 18, weight: .bold)).foregroundColor(.white)
                            .multilineTextAlignment(.center).tracking(4)
                            .autocorrectionDisabled().textInputAutocapitalization(.characters)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08))
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.12), lineWidth: 1)))
                    }

                    Button {
                        let trimmed = code.trimmingCharacters(in: .whitespaces)
                        if !trimmed.isEmpty { onSave(trimmed.uppercased()) }
                        dismiss()
                    } label: {
                        Text("Save Code")
                            .font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: "2564AA")))
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.foregroundColor(.white.opacity(0.7))
            }}
        }
    }
}

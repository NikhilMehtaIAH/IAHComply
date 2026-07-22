import SwiftUI

struct AdminSharePointSettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var config = SharePointConfig()
    @State private var showSaved = false
    @State private var isSigningIn = false
    @State private var isCheckingComplianceSetup = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    FormCard {
                        FormField(label: "Tenant ID", required: true) {
                            AdminTextField(text: $config.tenantId, placeholder: "Microsoft Entra tenant ID")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Client ID", required: true) {
                            AdminTextField(text: $config.clientId, placeholder: "App registration client ID")
                        }
                    }

                    FormCard {
                        FormField(label: "SharePoint Hostname", required: true) {
                            AdminTextField(text: $config.siteHostname, placeholder: "company.sharepoint.com")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Site Path", required: true) {
                            AdminTextField(text: $config.sitePath, placeholder: "/sites/IAHComply")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Site ID") {
                            AdminTextField(text: $config.siteId, placeholder: "Optional if hostname/path is set")
                        }
                    }

                    FormCard {
                        FormField(label: "Document Library Drive ID", required: true) {
                            AdminTextField(text: $config.driveId, placeholder: "Graph drive ID for the document library")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Library Name") {
                            AdminTextField(text: $config.libraryName, placeholder: "Documents")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Root Folder Path") {
                            AdminTextField(
                                text: Binding(
                                    get: { config.rootFolderPath ?? "" },
                                    set: { config.rootFolderPath = $0 }
                                ),
                                placeholder: "IAH Comply"
                            )
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: config.isConfigured ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                                .foregroundColor(config.isConfigured ? Color(hex: "86EFAC") : Color(hex: "FCA5A5"))
                            Text(config.isConfigured ? "SharePoint link details saved" : "Missing required SharePoint details")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white.opacity(0.82))
                        }

                        Text("The Entra app registration must have delegated Sites.Selected consent and a write grant to this SharePoint site. After Microsoft sign-in, the app can sync only with the selected site through Microsoft Graph.")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.48))
                            .lineSpacing(3)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.05)))

                    FormCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 10) {
                                Image(systemName: appState.graphAccessToken == nil ? "person.crop.circle.badge.plus" : "person.crop.circle.badge.checkmark")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundColor(appState.graphAccessToken == nil ? Color(hex: "7BB4E8") : Color(hex: "86EFAC"))

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(appState.graphAccessToken == nil ? "Microsoft Sign In" : "Microsoft Connected")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(appState.microsoftAuthMessage ?? "Sign in to get a Microsoft Graph access token for SharePoint sync.")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.5))
                                        .lineLimit(3)
                                }
                            }

                            HStack(spacing: 10) {
                                Button {
                                    signIn()
                                } label: {
                                    HStack(spacing: 8) {
                                        if isSigningIn {
                                            ProgressView()
                                                .tint(.white)
                                        } else {
                                            Image(systemName: "key.fill")
                                        }
                                        Text(isSigningIn ? "Signing In..." : "Sign In With Microsoft")
                                            .font(.system(size: 14, weight: .semibold))
                                    }
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "2564AA")))
                                }
                                .disabled(isSigningIn)

                                if appState.graphAccessToken != nil {
                                    Button {
                                        signOut()
                                    } label: {
                                        Image(systemName: "rectangle.portrait.and.arrow.right")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(Color(hex: "FCA5A5"))
                                            .frame(width: 44, height: 44)
                                            .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "7F1D1D").opacity(0.25)))
                                    }
                                    .disabled(isSigningIn)
                                    .accessibilityLabel("Sign out of Microsoft")
                                }
                            }
                        }
                    }

                    FormCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 10) {
                                Image(systemName: "checklist.checked")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundColor(Color(hex: "86EFAC"))

                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Compliance Excel Check")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(appState.complianceSetupCheckMessage ?? "Checks SharePoint write access and confirms the Circular Compliance workbook can be opened through Microsoft Graph.")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.5))
                                        .lineLimit(5)
                                }
                            }

                            Button {
                                checkComplianceSetup()
                            } label: {
                                HStack(spacing: 8) {
                                    if isCheckingComplianceSetup {
                                        ProgressView()
                                            .tint(.white)
                                    } else {
                                        Image(systemName: "doc.badge.gearshape")
                                    }
                                    Text(isCheckingComplianceSetup ? "Checking..." : "Check Compliance Setup")
                                        .font(.system(size: 14, weight: .semibold))
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "2564AA")))
                            }
                            .disabled(isCheckingComplianceSetup)
                        }
                    }

                    Button { save() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: showSaved ? "checkmark" : "externaldrive.connected.to.line.below")
                            Text(showSaved ? "Saved" : "Save SharePoint Link")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: "2564AA")))
                    }
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("SharePoint Storage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "2564AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear { config = appState.sharePointConfig }
    }

    private func save() {
        normalizeConfig()
        appState.updateSharePointConfig(config)
        withAnimation { showSaved = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            showSaved = false
        }
    }

    private func signIn() {
        normalizeConfig()
        appState.updateSharePointConfig(config)
        isSigningIn = true
        Task {
            await appState.signInToMicrosoft()
            await MainActor.run {
                isSigningIn = false
            }
        }
    }

    private func signOut() {
        isSigningIn = true
        Task {
            await appState.signOutOfMicrosoft()
            await MainActor.run {
                isSigningIn = false
            }
        }
    }

    private func checkComplianceSetup() {
        normalizeConfig()
        appState.updateSharePointConfig(config)
        isCheckingComplianceSetup = true
        Task {
            await appState.checkComplianceSetup()
            await MainActor.run {
                isCheckingComplianceSetup = false
            }
        }
    }

    private func normalizeConfig() {
        config.tenantId = config.tenantId.trimmingCharacters(in: .whitespacesAndNewlines)
        config.clientId = config.clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        config.siteHostname = config.siteHostname
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        config.sitePath = config.sitePath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !config.sitePath.hasPrefix("/") {
            config.sitePath = "/\(config.sitePath)"
        }
        config.siteId = config.siteId.trimmingCharacters(in: .whitespacesAndNewlines)
        config.driveId = config.driveId.trimmingCharacters(in: .whitespacesAndNewlines)
        config.libraryName = config.libraryName.trimmingCharacters(in: .whitespacesAndNewlines)
        if config.libraryName.contains("/") {
            let parts = config.libraryName
                .split(separator: "/", maxSplits: 1)
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            config.libraryName = parts.first ?? "Documents"
            config.rootFolderPath = parts.count > 1 ? parts[1] : config.rootFolderPath
        }
        config.rootFolderPath = config.rootFolderPath?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

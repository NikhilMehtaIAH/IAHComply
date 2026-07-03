import Foundation
import UIKit

#if canImport(MSAL)
import MSAL
#endif

struct MicrosoftAuthResult {
    let accessToken: String
    let accountName: String?
    let accountIdentifier: String?
}

enum MicrosoftAuthServiceError: LocalizedError {
    case msalPackageMissing
    case missingSharePointConfig
    case missingPresentationContext
    case missingTokenResult

    var errorDescription: String? {
        switch self {
        case .msalPackageMissing:
            return "MSAL is not installed. Add the Microsoft Authentication Library package in Xcode first."
        case .missingSharePointConfig:
            return "Tenant ID and Client ID are required before signing in."
        case .missingPresentationContext:
            return "Unable to find a window to present Microsoft sign-in."
        case .missingTokenResult:
            return "Microsoft sign-in completed without returning a Graph access token."
        }
    }
}

@MainActor
final class MicrosoftAuthService {
    static let graphScopes = [
        "User.Read",
        "Files.Read.All",
        "Files.ReadWrite.All",
        "Sites.Read.All",
        "Sites.ReadWrite.All"
    ]

    private let config: SharePointConfig

    init(config: SharePointConfig) {
        self.config = config
    }

    var isMSALAvailable: Bool {
        #if canImport(MSAL)
        return true
        #else
        return false
        #endif
    }

    func acquireGraphToken() async throws -> MicrosoftAuthResult {
        guard !config.tenantId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !config.clientId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw MicrosoftAuthServiceError.missingSharePointConfig
        }

        #if canImport(MSAL)
        let application = try makeApplication()
        if let silentResult = try? await acquireTokenSilently(application: application) {
            return silentResult
        }
        return try await acquireTokenInteractively(application: application)
        #else
        throw MicrosoftAuthServiceError.msalPackageMissing
        #endif
    }

    func signOut() async throws {
        #if canImport(MSAL)
        let application = try makeApplication()
        let accounts = try application.allAccounts()
        for account in accounts {
            try application.remove(account)
        }
        #else
        throw MicrosoftAuthServiceError.msalPackageMissing
        #endif
    }

    static func handleOpenURL(_ url: URL) -> Bool {
        #if canImport(MSAL)
        return MSALPublicClientApplication.handleMSALResponse(url, sourceApplication: nil)
        #else
        return false
        #endif
    }

    #if canImport(MSAL)
    private func makeApplication() throws -> MSALPublicClientApplication {
        guard let authorityURL = URL(string: "https://login.microsoftonline.com/\(config.tenantId)") else {
            throw SharePointServiceError.invalidURL
        }

        let authority = try MSALAADAuthority(url: authorityURL)
        let applicationConfig = MSALPublicClientApplicationConfig(
            clientId: config.clientId,
            redirectUri: nil,
            authority: authority
        )
        return try MSALPublicClientApplication(configuration: applicationConfig)
    }

    private func acquireTokenSilently(application: MSALPublicClientApplication) async throws -> MicrosoftAuthResult {
        let accounts = try application.allAccounts()
        guard let account = accounts.first else {
            throw MicrosoftAuthServiceError.missingTokenResult
        }

        let parameters = MSALSilentTokenParameters(scopes: Self.graphScopes, account: account)
        return try await withCheckedThrowingContinuation { continuation in
            application.acquireTokenSilent(with: parameters) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let result, !result.accessToken.isEmpty else {
                    continuation.resume(throwing: MicrosoftAuthServiceError.missingTokenResult)
                    return
                }
                continuation.resume(returning: MicrosoftAuthResult(
                    accessToken: result.accessToken,
                    accountName: result.account.username,
                    accountIdentifier: result.account.identifier
                ))
            }
        }
    }

    private func acquireTokenInteractively(application: MSALPublicClientApplication) async throws -> MicrosoftAuthResult {
        let viewController = try presentationViewController()
        let webParameters = MSALWebviewParameters(authPresentationViewController: viewController)
        let parameters = MSALInteractiveTokenParameters(scopes: Self.graphScopes, webviewParameters: webParameters)
        parameters.promptType = .selectAccount

        return try await withCheckedThrowingContinuation { continuation in
            application.acquireToken(with: parameters) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let result, !result.accessToken.isEmpty else {
                    continuation.resume(throwing: MicrosoftAuthServiceError.missingTokenResult)
                    return
                }
                continuation.resume(returning: MicrosoftAuthResult(
                    accessToken: result.accessToken,
                    accountName: result.account.username,
                    accountIdentifier: result.account.identifier
                ))
            }
        }
    }
    #endif

    private func presentationViewController() throws -> UIViewController {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              let rootViewController = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController ?? scene.windows.first?.rootViewController else {
            throw MicrosoftAuthServiceError.missingPresentationContext
        }

        return topViewController(from: rootViewController)
    }

    private func topViewController(from rootViewController: UIViewController) -> UIViewController {
        if let presented = rootViewController.presentedViewController {
            return topViewController(from: presented)
        }

        if let navigationController = rootViewController as? UINavigationController,
           let visibleViewController = navigationController.visibleViewController {
            return topViewController(from: visibleViewController)
        }

        if let tabController = rootViewController as? UITabBarController,
           let selectedViewController = tabController.selectedViewController {
            return topViewController(from: selectedViewController)
        }

        return rootViewController
    }
}

import Foundation
import Combine

class AdminState: ObservableObject {
    
    private let adminPIN          = "1234"
    private let sessionKey        = "iahcomply_admin_session"
    private let accessGrantedKey  = "iahcomply_access_granted"
    private let accessCodeKey     = "iahcomply_access_code"

    @Published var isAdminLoggedIn: Bool  = false
    @Published var isAccessGranted: Bool  = false
    @Published var accessCode: String     = "IAH2026"

    init() {
        isAdminLoggedIn = UserDefaults.standard.bool(forKey: sessionKey)
        isAccessGranted = UserDefaults.standard.bool(forKey: accessGrantedKey)
        if let saved = UserDefaults.standard.string(forKey: accessCodeKey) {
            accessCode = saved
        }
    }

    // MARK: - Access Gate
    func grantAccess(code: String) -> Bool {
        guard code.trimmingCharacters(in: .whitespaces).uppercased()
              == accessCode.trimmingCharacters(in: .whitespaces).uppercased() else { return false }
        isAccessGranted = true
        UserDefaults.standard.set(true, forKey: accessGrantedKey)
        return true
    }

    func revokeAccess() {
        isAccessGranted = false
        UserDefaults.standard.removeObject(forKey: accessGrantedKey)
    }

    func changeAccessCode(_ newCode: String) {
        let trimmed = newCode.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        accessCode = trimmed
        UserDefaults.standard.set(trimmed, forKey: accessCodeKey)
    }

    // MARK: - Admin PIN
    func loginAdmin(pin: String) -> Bool {
        guard pin == adminPIN else { return false }
        isAdminLoggedIn = true
        UserDefaults.standard.set(true, forKey: sessionKey)
        return true
    }

    func logoutAdmin() {
        isAdminLoggedIn = false
        UserDefaults.standard.removeObject(forKey: sessionKey)
    }
}


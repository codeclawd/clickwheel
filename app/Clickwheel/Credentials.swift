import Foundation
import Security

/// Server URL in UserDefaults, owner token in the Keychain. Never in the bundle or in git.
/// Provisioning: a one-shot Documents/provision.json {"url": "...", "token": "..."} pushed over SSH is
/// imported on launch and deleted, so the owner never types a 32-character token on a 4-inch screen.
enum Credentials {
    static let defaultURL = "http://192.168.1.176:4540"
    private static let service = "com.ak.clickwheel.tapedeck"

    static var serverURL: String {
        get { UserDefaults.standard.string(forKey: "serverURL") ?? defaultURL }
        set { UserDefaults.standard.set(newValue, forKey: "serverURL") }
    }

    static var token: String? {
        get {
            var out: AnyObject?
            let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
            return String(data: d, encoding: .utf8)
        }
        set {
            let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
            SecItemDelete(base as CFDictionary)
            guard let v = newValue, !v.isEmpty else { return }
            var add = base
            add[kSecValueData as String] = Data(v.utf8)
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock  // background playback after a reboot
            let status = SecItemAdd(add as CFDictionary, nil)
            if status != errSecSuccess { NSLog("clickwheel: keychain add failed %d", status) }
        }
    }

    /// Returns true when a provision file was found and imported.
    @discardableResult
    static func importProvisionFile() -> Bool {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return false }
        let f = docs.appendingPathComponent("provision.json")
        guard let d = try? Data(contentsOf: f),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: String] else { return false }
        if let u = obj["url"], !u.isEmpty { serverURL = u }
        if let t = obj["token"], !t.isEmpty { token = t }
        try? FileManager.default.removeItem(at: f)
        return true
    }

    static func apply() {
        Tapedeck.shared.baseURL = URL(string: serverURL)
        Tapedeck.shared.token = token
    }
}

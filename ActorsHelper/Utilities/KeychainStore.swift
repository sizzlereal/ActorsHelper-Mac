import Foundation
import Security

/// Secrets in the user's login keychain (never in preferences or files).
public enum KeychainStore {
    private static let service = "com.sizzlereal.ActorsHelper"

    public static func string(for account: String) -> String? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public static func set(_ value: String, for account: String) -> Bool {
        let data = Data(value.utf8)
        let update = [kSecValueData as String: data] as CFDictionary
        if SecItemUpdate(baseQuery(account) as CFDictionary, update) == errSecSuccess { return true }
        var query = baseQuery(account)
        query[kSecValueData as String] = data
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    public static func remove(_ account: String) {
        SecItemDelete(baseQuery(account) as CFDictionary)
    }

    private static func baseQuery(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}

/// The ElevenLabs API key the user pasted into Settings › Voices.
public enum ElevenLabsKey {
    static let account = "ElevenLabs API Key"

    public static var current: String? {
        KeychainStore.string(for: account).flatMap { $0.isEmpty ? nil : $0 }
    }

    public static func save(_ key: String) {
        KeychainStore.set(key.trimmingCharacters(in: .whitespacesAndNewlines), for: account)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    public static func remove() {
        KeychainStore.remove(account)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    public static let didChange = Notification.Name("ElevenLabsKeyDidChange")
}

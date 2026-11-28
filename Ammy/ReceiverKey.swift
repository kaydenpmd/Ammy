import Foundation
import os
import Security

private let log = Logger(subsystem: "com.local.ammy", category: "key")

/// Keeps the Key field's value between launches, in the Keychain, as a
/// generic password that only this phone can decrypt, once it has been
/// unlocked after starting up. A backup doesn't reveal it, and a new phone
/// restored from one doesn't get it.
///
/// Builds before this one kept the key in UserDefaults, under `relay_key`, or
/// under `relay_secret` before the rename. `load()` moves that copy into the
/// Keychain, and `save(_:)` removes it only after the Keychain holds the key.
/// When the Keychain refuses a write, `save(_:)` keeps the key in UserDefaults
/// instead, so a copy there is never older than the Keychain's, and the next
/// launch moves it again.
enum ReceiverKey {

    /// The UserDefaults names older builds kept the key under.
    private static let defaultsName = "relay_key"
    private static let oldDefaultsName = "relay_secret"

    /// Names the Keychain item.
    private static var item: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.local.ammy",
            kSecAttrAccount as String: "key",
        ]
    }

    /// The saved key, or "" when there is none.
    static func load() -> String {
        let defaults = UserDefaults.standard
        if let old = defaults.string(forKey: defaultsName) ?? defaults.string(forKey: oldDefaultsName) {
            log.notice("moving the key from UserDefaults to the Keychain (\(old.count, privacy: .public) characters)")
            save(old)
            return old
        }

        var query = item
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            log.notice("no key saved")
            return ""
        }
        guard status == errSecSuccess,
              let data = result as? Data,
              let key = String(data: data, encoding: .utf8)
        else {
            let why = describe(status)
            log.error("couldn't read the key from the Keychain: \(why, privacy: .public)")
            return ""
        }
        log.notice("read the key from the Keychain (\(key.count, privacy: .public) characters)")
        return key
    }

    /// Saves `key`, or removes the saved one when `key` is empty.
    static func save(_ key: String) {
        var status: OSStatus
        if key.isEmpty {
            status = SecItemDelete(item as CFDictionary)
            if status == errSecItemNotFound { status = errSecSuccess }
        } else {
            let data = Data(key.utf8)
            status = SecItemUpdate(item as CFDictionary, [kSecValueData as String: data] as CFDictionary)
            if status == errSecItemNotFound {
                var add = item
                add[kSecValueData as String] = data
                add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                status = SecItemAdd(add as CFDictionary, nil)
            }
        }
        guard status == errSecSuccess else {
            let why = describe(status)
            log.error("couldn't save the key in the Keychain, so UserDefaults keeps it: \(why, privacy: .public)")
            UserDefaults.standard.set(key, forKey: defaultsName)
            return
        }
        UserDefaults.standard.removeObject(forKey: defaultsName)
        UserDefaults.standard.removeObject(forKey: oldDefaultsName)
        if key.isEmpty {
            log.notice("removed the key from the Keychain")
        } else {
            log.notice("saved the key in the Keychain (\(key.count, privacy: .public) characters)")
        }
    }

    /// A Keychain result code with the system's words for it.
    private static func describe(_ status: OSStatus) -> String {
        let words = SecCopyErrorMessageString(status, nil) as String? ?? "no description"
        return "\(status), \(words)"
    }
}

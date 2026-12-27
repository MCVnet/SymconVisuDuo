import Foundation
import Security

/// Zugangsdaten im macOS-Schlüsselbund.
nonisolated struct Keychain: Sendable {
    let service: String

    enum Item: Hashable, Sendable {
        case visualization(String), http(String)
        var account: String {
            switch self {
            case .visualization(let kind): "\(kind).passwort"
            case .http(let kind): "\(kind).http"
            }
        }
    }

    /// Liest abseits des Hauptthreads. Ein gesperrter Schlüsselbund wartet auf
    /// den Nutzer und würde sonst die Oberfläche einfrieren.
    @concurrent func readAll(_ items: [Item]) async -> [Item: String] {
        Dictionary(uniqueKeysWithValues: items.map { ($0, read($0)) })
    }

    private func read(_ item: Item) -> String {
        var query = base(item)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Leerer Text entfernt den Eintrag. Liefert eine Fehlermeldung oder `nil`.
    @discardableResult
    func write(_ value: String, for item: Item) -> String? {
        let query = base(item)
        var status: OSStatus
        if value.isEmpty {
            status = SecItemDelete(query as CFDictionary)
            if status == errSecItemNotFound { status = errSecSuccess }
        } else {
            let data = [kSecValueData as String: Data(value.utf8)]
            status = SecItemUpdate(query as CFDictionary, data as CFDictionary)
            if status == errSecItemNotFound {
                var new = query.merging(data) { $1 }
                new[kSecAttrLabel as String] = "SymconVisuDuo"
                status = SecItemAdd(new as CFDictionary, nil)
            }
        }
        guard status != errSecSuccess else { return nil }
        return SecCopyErrorMessageString(status, nil) as String? ?? "Fehler \(status)"
    }

    private func base(_ item: Item) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: item.account]
    }
}

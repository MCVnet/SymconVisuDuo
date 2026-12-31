import Foundation

/// Verbindungsdaten eines Bereichs, ohne Passwörter (die liegen im Schlüsselbund).
public struct PaneConfig: Codable, Equatable, Sendable {
    /// Eigene Adresse. Leer: es gilt die gemeinsame Serveradresse.
    public var ownAddress = ""
    /// Abweichender Pfad. Leer: Standardpfad der Visualisierung.
    public var path = ""
    /// View-ID (IPSView) oder Instanz-ID der Visualisierung.
    public var objectID: Int?
    /// Benutzername für eine vorgeschaltete HTTP-Anmeldung (z. B. Reverse Proxy).
    public var httpUser = ""
    public var ipsAuth: Int?
    public var ipsUser: String?
    public var useClientSettings: Bool?
    public var zoom = 1.0

    public init() {}
}

public enum ServerAddress {
    /// Macht aus einer Eingabe wie „192.168.1.10“ eine vollständige Adresse.
    /// Ohne Schema gelten http und der Symcon-Standardport 3777.
    public static func normalize(_ input: String) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { return nil }
        let hasScheme = text.contains("://")
        guard var parts = URLComponents(string: hasScheme ? text : "http://" + text),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host, !host.isEmpty else { return nil }
        parts.scheme = scheme
        if !hasScheme && parts.port == nil { parts.port = 3777 }
        if let port = parts.port, !(1...65535).contains(port) { return nil }
        // Zugangsdaten gehören in den Schlüsselbund, nie in die gespeicherte Adresse.
        parts.user = nil
        parts.password = nil
        return parts.url
    }

    /// Nur Schema, Host und Port.
    public static func root(of url: URL) -> URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.path = ""
        parts.query = nil
        parts.fragment = nil
        return parts.url
    }
}

/// Alles, was ein Bereich zum Laden braucht.
public struct PaneTarget: Equatable, Sendable {
    public let ipsAuth: Int
    public let ipsUser: String
    public let useClientSettings: Bool
    public let kind: VisuKind
    /// Seitenadresse ohne Passwort.
    public let url: URL
    /// Schema, Host und Port.
    public let root: URL

    public init?(kind: VisuKind, config: PaneConfig, sharedAddress: String) {
        let own = config.ownAddress.trimmingCharacters(in: .whitespaces)
        guard let base = ServerAddress.normalize(own.isEmpty ? sharedAddress : own),
              let root = ServerAddress.root(of: base),
              var parts = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }

        // Reihenfolge: ausdrücklicher Pfad, Pfad aus der eigenen Adresse, Standardpfad.
        let path = config.path.trimmingCharacters(in: .whitespaces)
        let keepsOwnPath = !own.isEmpty && !["", "/"].contains(parts.path)
        if !path.isEmpty {
            parts.path = path.hasPrefix("/") ? path : "/" + path
        } else if !keepsOwnPath {
            parts.path = kind.defaultPath
        }
        useClientSettings = kind == .ipsview && config.useClientSettings == true
        ipsAuth = kind == .ipsview && !useClientSettings ? config.ipsAuth ?? 1 : 1
        ipsUser = ipsAuth == 1 ? "" : (config.ipsUser ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if own.isEmpty || useClientSettings {
            parts.query = nil
            parts.fragment = nil
        }
        if !useClientSettings, let id = config.objectID {
            switch kind {
            case .ipsview: parts.queryItems = [URLQueryItem(name: "View", value: String(id))]
            case .tiles, .webfront: parts.fragment = String(id)
            }
        }
        guard let url = parts.url else { return nil }
        self.kind = kind
        self.url = url
        self.root = root
    }

    /// Adresse für die Erreichbarkeitsprüfung: dieselbe Seite ohne Parameter.
    public var probeURL: URL {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        parts.query = nil
        parts.fragment = nil
        return parts.url!
    }

    /// Gehört die Adresse zum selben Server (Schema, Host, Port)?
    public func isSameOrigin(_ other: URL) -> Bool {
        func port(_ u: URL) -> Int { u.port ?? (u.scheme == "https" ? 443 : 80) }
        return other.scheme?.lowercased() == root.scheme
            && other.host?.lowercased() == root.host?.lowercased()
            && port(other) == port(root)
    }
}

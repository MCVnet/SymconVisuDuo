import Foundation

/// Ein Ladefehler in verständlichen Worten.
public struct PaneFailure: Equatable, Sendable {
    public let title: String
    public let message: String
    /// Lohnt ein automatischer neuer Versuch?
    public let retries: Bool
    public let isCertificateProblem: Bool

    init(_ title: String, _ message: String, retries: Bool, certificate: Bool = false) {
        self.title = title
        self.message = message
        self.retries = retries
        isCertificateProblem = certificate
    }

    public static func network(code: Int, host: String) -> PaneFailure {
        switch code {
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
            .init("Server nicht gefunden", "Der Name „\(host)“ ist im Netzwerk nicht bekannt. Prüfe die Adresse in den Einstellungen.", retries: true)
        case NSURLErrorTimedOut:
            .init("Server antwortet nicht", "„\(host)“ hat nicht rechtzeitig geantwortet. Läuft der Symcon-Server, und bist du im richtigen Netzwerk?", retries: true)
        case NSURLErrorCannotConnectToHost:
            .init("Keine Verbindung zum Server", "„\(host)“ nimmt keine Verbindung an. Prüfe, ob Symcon läuft und der Port stimmt (Standard: 3777).", retries: true)
        case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorInternationalRoamingOff:
            .init("Keine Netzwerkverbindung", "Prüfe WLAN oder Netzwerkkabel. Erlaube SymconVisuDuo außerdem den Zugriff unter Systemeinstellungen › Datenschutz & Sicherheit › Lokales Netzwerk.", retries: true)
        case NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot,
             NSURLErrorServerCertificateHasBadDate, NSURLErrorServerCertificateNotYetValid:
            .init("Zertifikat nicht vertrauenswürdig", "Das Zertifikat von „\(host)“ lässt sich nicht prüfen. Das ist bei selbst erstellten Zertifikaten normal. Vertraue ihm nur, wenn es dein eigener Server ist.", retries: false, certificate: true)
        case NSURLErrorSecureConnectionFailed:
            .init("Sichere Verbindung nicht möglich", "„\(host)“ bietet auf diesem Port vermutlich kein https an. Prüfe, ob die Adresse mit http:// beginnen muss.", retries: false)
        default:
            .init("Verbindung nicht verfügbar", "Die Visualisierung auf „\(host)“ konnte nicht geladen werden (Fehler \(code)).", retries: true)
        }
    }

    public static let crashed = PaneFailure("Die Seite stürzt wiederholt ab", "Sie wurde mehrmals neu geladen. Prüfe, ob sie im Browser funktioniert, und versuche es dann erneut.", retries: false)

    /// `nil`, wenn der Statuscode in Ordnung ist.
    public static func http(status: Int, kind: VisuKind) -> PaneFailure? {
        switch status {
        case ..<400: return nil
        case 401, 403:
            return .init("Anmeldung abgelehnt", "Der Server verlangt eine Anmeldung. Prüfe Benutzername und Passwort der HTTP-Anmeldung in den Einstellungen.", retries: false)
        case 404 where kind == .ipsview:
            return .init("IPSView WebClient nicht gefunden", "Installiere auf deinem Symcon-Server das Modul „IPSViewConnect“ aus dem Module Store. Der WebClient gehört zu IPSView Professional.", retries: false)
        case 404 where kind == .webfront:
            return .init("WebFront nicht gefunden", "Unter dieser Adresse gibt es kein klassisches WebFront. Bei älteren Symcon-Versionen lautet der Pfad „/“. Du kannst ihn in den Einstellungen ändern.", retries: false)
        case 404:
            return .init("Kachel-Visualisierung nicht gefunden", "Unter dieser Adresse gibt es keine Kachel-Visualisierung. Sie benötigt Symcon 7.0 oder neuer.", retries: false)
        default:
            return .init("Server meldet einen Fehler", "Der Symcon-Server ist erreichbar, antwortet aber mit Fehler \(status). Er startet möglicherweise gerade.", retries: true)
        }
    }
}

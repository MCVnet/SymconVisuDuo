import Foundation

/// Die drei Visualisierungen, in Tab-Reihenfolge.
public enum VisuKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case ipsview, tiles, webfront

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ipsview: "IPSView"
        case .tiles: "Symcon Kacheln"
        case .webfront: "WebFront"
        }
    }

    public var symbol: String {
        switch self {
        case .ipsview: "house"
        case .tiles: "square.grid.2x2"
        case .webfront: "macwindow"
        }
    }

    /// Pfad auf dem Symcon-Server.
    public var defaultPath: String {
        switch self {
        case .ipsview: "/hook/ipsviewconnect/index.html"
        case .tiles: "/tile/"
        case .webfront: "/legacy/"
        }
    }

    /// Eigener, dauerhafter Web-Speicher je Bereich. Das klassische WebFront leert
    /// beim ersten Start den localStorage seiner Adresse und würde sonst die
    /// Einstellungen von IPSView und den Kacheln löschen.
    public var dataStoreID: UUID {
        switch self {
        case .ipsview: UUID(uuidString: "6E0F6C52-6A0E-4B7E-9A43-0A5B1C1D0001")!
        case .tiles: UUID(uuidString: "6E0F6C52-6A0E-4B7E-9A43-0A5B1C1D0002")!
        case .webfront: UUID(uuidString: "6E0F6C52-6A0E-4B7E-9A43-0A5B1C1D0003")!
        }
    }
}

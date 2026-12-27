import Foundation

/// Welche Bereiche sichtbar sind und wie sie sich den Platz teilen.
public struct ViewLayout: Codable, Equatable, Sendable {
    public private(set) var visible: [VisuKind] = [.ipsview]
    public private(set) var active: VisuKind = .ipsview
    public var isStacked = false
    private var weights: [String: Double] = [:]
    private var lastSplit: [VisuKind] = [.ipsview, .tiles]

    public static let minimumShare = 0.15

    public init() {}

    public var isSplit: Bool { visible.count > 1 }

    /// Tab gewählt: ein sichtbarer Bereich wird aktiv, sonst ersetzt er den aktiven.
    public mutating func select(_ kind: VisuKind) {
        if !visible.contains(kind) {
            let index = visible.firstIndex(of: active) ?? 0
            move(weightFrom: visible[index], to: kind)
            visible[index] = kind
            rememberSplit()
        }
        active = kind
    }

    /// Bereich in der geteilten Ansicht ein- oder ausblenden.
    public mutating func toggle(_ kind: VisuKind) {
        if visible.contains(kind) { close(kind) } else {
            weights[kind.rawValue] = visible.map(weight).reduce(0, +) / Double(visible.count)
            visible = VisuKind.allCases.filter { visible.contains($0) || $0 == kind }
            active = kind
            rememberSplit()
        }
    }

    public mutating func close(_ kind: VisuKind) {
        guard isSplit else { return }
        visible.removeAll { $0 == kind }
        if active == kind { active = visible[0] }
        rememberSplit()
    }

    public mutating func show(_ kinds: [VisuKind]) {
        guard !kinds.isEmpty else { return }
        visible = kinds
        weights = [:]
        if !kinds.contains(active) { active = kinds[0] }
        rememberSplit()
    }

    /// Wechselt zwischen Einzelansicht und der zuletzt genutzten geteilten Ansicht.
    public mutating func toggleSplit() {
        if isSplit { visible = [active]; return }
        if lastSplit.contains(active) {
            visible = lastSplit
        } else {
            visible = VisuKind.allCases.filter { $0 == active || $0 == lastSplit[0] }
            rememberSplit()
        }
    }

    /// Zwei Bereiche tauschen den Platz (Auswahl im Kopf eines Bereichs).
    public mutating func replace(_ old: VisuKind, with new: VisuKind) {
        guard old != new, let index = visible.firstIndex(of: old) else { return }
        if let other = visible.firstIndex(of: new) {
            visible.swapAt(index, other)
        } else {
            move(weightFrom: old, to: new)
            visible[index] = new
        }
        active = new
        rememberSplit()
    }

    /// Anteile der sichtbaren Bereiche, Summe 1.
    public var shares: [Double] {
        let raw = visible.map(weight)
        let sum = raw.reduce(0, +)
        return raw.map { $0 / sum }
    }

    /// Verschiebt die Trennlinie hinter `index` ausgehend von den Anteilen beim Greifen.
    public mutating func moveDivider(after index: Int, by delta: Double, from start: [Double]) {
        guard start.count == visible.count, start.indices.contains(index + 1) else { return }
        let pair = start[index] + start[index + 1]
        let low = min(Self.minimumShare, pair / 2)
        var next = start
        next[index] = min(max(start[index] + delta, low), pair - low)
        next[index + 1] = pair - next[index]
        for (kind, share) in zip(visible, next) { weights[kind.rawValue] = share }
    }

    public mutating func evenOut() { weights = [:] }

    private func weight(_ kind: VisuKind) -> Double { max(weights[kind.rawValue] ?? 1, 0.01) }

    private mutating func move(weightFrom old: VisuKind, to new: VisuKind) {
        weights[new.rawValue] = weights[old.rawValue]
    }

    private mutating func rememberSplit() { if isSplit { lastSplit = visible } }

    /// Korrigiert unbrauchbare gespeicherte Werte.
    public func validated() -> ViewLayout {
        let unique = visible.reduce(into: [VisuKind]()) { if !$0.contains($1) { $0.append($1) } }
        guard !unique.isEmpty else { return ViewLayout() }
        var fixed = self
        fixed.visible = unique
        if !unique.contains(active) { fixed.active = unique[0] }
        if Set(lastSplit).count < 2 { fixed.lastSplit = [.ipsview, .tiles] }
        return fixed
    }
}

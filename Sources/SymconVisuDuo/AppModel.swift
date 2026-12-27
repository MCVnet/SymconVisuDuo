import AppKit
import Combine
import Network
import Observation
import VisuKit

/// Spiegelt das Layout für die Menüleiste. SwiftUI-Menüs beobachten
/// `@Observable`-Modelle nicht zuverlässig.
final class MenuState: ObservableObject {
    static let shared = MenuState()
    @Published private(set) var layout = ViewLayout()
    func update(_ new: ViewLayout) { if layout != new { layout = new } }
}

@Observable
final class AppModel {
    static let shared = AppModel()
    static let ipsViewBundleID = "Brownson.IPSView"

    var sharedAddress: String { didSet { save(sharedAddress, "sharedAddress"); refreshTargets() } }
    private(set) var configs: [VisuKind: PaneConfig]
    var layout: ViewLayout {
        didSet {
            MenuState.shared.update(layout)
            if let data = try? JSONEncoder().encode(layout) { save(data, "layout") }
            loadVisible()
        }
    }
    var reloadsAfterSleep: Bool { didSet { save(reloadsAfterSleep, "reloadsAfterSleep") } }
    var wasFullScreen: Bool { didSet { save(wasFullScreen, "wasFullScreen") } }
    var settingsTab: String { didSet { save(settingsTab, "settingsTab") } }
    var keychainError: String?
    /// Passwörter aus dem Schlüsselbund, `nil` solange er noch gelesen wird.
    private(set) var secrets: [Keychain.Item: String]?

    @ObservationIgnored private(set) var panes: [VisuKind: PaneController] = [:]
    @ObservationIgnored let trust: ServerTrust
    @ObservationIgnored let client: ServerClient
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let keychain: Keychain
    @ObservationIgnored private let pathMonitor = NWPathMonitor()
    @ObservationIgnored private var sleptAt: Date?

    private init() {
        // Eigener Speicherbereich für Tests, damit echte Einstellungen unberührt bleiben.
        #if DEBUG
        let testSuite = ProcessInfo.processInfo.environment["SVD_TEST_SUITE"]
        #else
        let testSuite: String? = nil
        #endif
        defaults = testSuite.flatMap(UserDefaults.init(suiteName:)) ?? .standard
        keychain = Keychain(service: testSuite ?? "de.mcvnet.symconvisuduo")
        trust = ServerTrust(defaults: defaults)
        client = ServerClient(trust: trust)

        sharedAddress = defaults.string(forKey: "sharedAddress") ?? ""
        reloadsAfterSleep = defaults.object(forKey: "reloadsAfterSleep") as? Bool ?? true
        wasFullScreen = defaults.bool(forKey: "wasFullScreen")
        settingsTab = defaults.string(forKey: "settingsTab") ?? "server"
        layout = defaults.data(forKey: "layout")
            .flatMap { try? JSONDecoder().decode(ViewLayout.self, from: $0) }?.validated() ?? ViewLayout()
        configs = Dictionary(uniqueKeysWithValues: VisuKind.allCases.map { [defaults] kind in
            let stored = defaults.data(forKey: "pane.\(kind.rawValue)")
            return (kind, stored.flatMap { try? JSONDecoder().decode(PaneConfig.self, from: $0) } ?? PaneConfig())
        })

        for kind in VisuKind.allCases { panes[kind] = PaneController(kind: kind, model: self) }
        MenuState.shared.update(layout)
        refreshTargets()
        observeSystem()
        Task {
            let items = VisuKind.allCases.flatMap { [Keychain.Item.visualization($0.rawValue), .http($0.rawValue)] }
            let stored = await keychain.readAll(items)
            secrets = stored.merging(secrets ?? [:]) { $1 }
            loadVisible()
        }
    }

    // MARK: Einstellungen

    func config(_ kind: VisuKind) -> PaneConfig { configs[kind] ?? PaneConfig() }

    func update(_ kind: VisuKind, _ change: (inout PaneConfig) -> Void) {
        var config = config(kind)
        change(&config)
        guard config != configs[kind] else { return }
        configs[kind] = config
        if let data = try? JSONEncoder().encode(config) { save(data, "pane.\(kind.rawValue)") }
        refreshTargets()
    }

    func target(_ kind: VisuKind) -> PaneTarget? {
        PaneTarget(kind: kind, config: config(kind), sharedAddress: sharedAddress)
    }

    func password(_ kind: VisuKind) -> String { secrets?[.visualization(kind.rawValue)] ?? "" }
    func httpPassword(_ kind: VisuKind) -> String { secrets?[.http(kind.rawValue)] ?? "" }

    func setPassword(_ value: String, for kind: VisuKind) {
        store(value, .visualization(kind.rawValue), kind)
    }

    func setHTTPPassword(_ value: String, for kind: VisuKind) {
        store(value, .http(kind.rawValue), kind)
    }

    func credential(_ kind: VisuKind) -> URLCredential? {
        let user = config(kind).httpUser
        guard !user.isEmpty else { return nil }
        return URLCredential(user: user, password: httpPassword(kind), persistence: .forSession)
    }

    private func store(_ value: String, _ item: Keychain.Item, _ kind: VisuKind) {
        guard secrets?[item] ?? "" != value else { return }
        keychainError = keychain.write(value, for: item)
        secrets = (secrets ?? [:]).merging([item: value]) { $1 }
        panes[kind]?.reloadIfStarted()
    }

    private func save(_ value: Any, _ key: String) { defaults.set(value, forKey: key) }

    // MARK: Bereiche

    var activePane: PaneController { panes[layout.active]! }
    var hasServer: Bool { VisuKind.allCases.contains { target($0) != nil } }

    private func refreshTargets() {
        for kind in VisuKind.allCases { panes[kind]?.setTarget(target(kind)) }
        loadVisible()
    }

    func loadVisible() {
        guard secrets != nil else { return }
        for kind in layout.visible { panes[kind]?.startIfNeeded() }
    }

    func reloadAll() { for kind in layout.visible { panes[kind]?.reload() } }

    // MARK: IPSView-App

    var ipsViewAppURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.ipsViewBundleID) }

    func openIPSViewApp() {
        guard let url = ipsViewAppURL else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }

    // MARK: Netzwerk und Ruhezustand

    private func observeSystem() {
        pathMonitor.pathUpdateHandler = { @Sendable path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard online else { return }
                for pane in AppModel.shared.panes.values { pane.checkNow() }
            }
        }
        // Erst nach dem Aufbau starten, der Handler greift auf `shared` zu.
        DispatchQueue.main.async { [pathMonitor] in pathMonitor.start(queue: .global(qos: .utility)) }

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppModel.shared.sleptAt = Date() }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppModel.shared.wokeUp() }
        }
    }

    private func wokeUp() {
        let slept = sleptAt.map { Date().timeIntervalSince($0) } ?? 0
        sleptAt = nil
        for pane in panes.values {
            // Nach längerem Schlaf sind die Live-Verbindungen der Seiten tot.
            if reloadsAfterSleep && slept > 60 { pane.reloadWhenReachable() } else { pane.checkNow() }
        }
    }
}

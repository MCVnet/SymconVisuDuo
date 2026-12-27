import SwiftUI
import VisuKit

@main
struct SymconVisuDuoApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @ObservedObject private var menu = MenuState.shared
    private let model = AppModel.shared

    var body: some Scene {
        Window("SymconVisuDuo", id: "main") {
            ContentView()
                .environment(model)
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1280, height: 820)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands { VisuCommands(model: model, layout: menu.layout) }

        Settings {
            SettingsView().environment(model)
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Der eigene Menüpunkt ersetzt den automatisch eingefügten.
        UserDefaults.standard.register(defaults: ["NSFullScreenMenuItemEverywhere": false])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if AppModel.shared.wasFullScreen {
            DispatchQueue.main.async { Self.mainWindow?.toggleFullScreen(nil) }
        }
        let center = NotificationCenter.default
        for (name, value) in [(NSWindow.didEnterFullScreenNotification, true), (NSWindow.didExitFullScreenNotification, false)] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    // Beim Beenden verlässt das Fenster das Vollbild, das zählt nicht.
                    if !Self.isTerminating { AppModel.shared.wasFullScreen = value }
                }
            }
        }
        #if DEBUG
        TestDriver.start()
        #endif
    }

    private static var isTerminating = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Self.isTerminating = true
        return .terminateNow
    }

    static var mainWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct VisuCommands: Commands {
    let model: AppModel
    let layout: ViewLayout

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}
        CommandGroup(before: .toolbar) {
            ForEach(Array(VisuKind.allCases.enumerated()), id: \.element) { index, kind in
                Toggle(kind.title, isOn: Binding(get: { layout.active == kind }, set: { _ in model.layout.select(kind) }))
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
            }
            Divider()
            Toggle("Geteilte Ansicht", isOn: Binding(get: { layout.isSplit }, set: { _ in model.layout.toggleSplit() }))
                .keyboardShortcut("d")
            Menu("Sichtbare Bereiche") {
                ForEach(Array(VisuKind.allCases.enumerated()), id: \.element) { index, kind in
                    Toggle(kind.title, isOn: Binding(get: { layout.visible.contains(kind) }, set: { _ in model.layout.toggle(kind) }))
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                        .disabled(layout.visible == [kind])
                }
            }
            Toggle("Bereiche übereinander anordnen", isOn: Binding(get: { layout.isStacked }, set: { model.layout.isStacked = $0 }))
                .disabled(!layout.isSplit)
            Button("Bereiche gleich groß") { model.layout.evenOut() }
                .disabled(!layout.isSplit)
            Divider()
            Button("Vergrößern") { zoom(+0.1) }.keyboardShortcut("+")
            Button("Verkleinern") { zoom(-0.1) }.keyboardShortcut("-")
            Button("Originalgröße") { model.activePane.setZoom(1) }.keyboardShortcut("0")
            Divider()
            Button("Vollbild ein/aus") { AppDelegate.mainWindow?.toggleFullScreen(nil) }
                .keyboardShortcut("f", modifiers: [.command, .control])
            Divider()
        }
        CommandMenu("Verbindung") {
            Button("Neu verbinden") { model.activePane.reload() }.keyboardShortcut("r")
            Button("Alle sichtbaren neu verbinden") { model.reloadAll() }.keyboardShortcut("r", modifiers: [.command, .shift])
            Divider()
            Button("Im Browser öffnen") { model.activePane.openInBrowser() }
            Button("IPSView-App öffnen") { model.openIPSViewApp() }
                .keyboardShortcut("i", modifiers: [.command, .shift])
                .disabled(model.ipsViewAppURL == nil)
        }
        CommandGroup(replacing: .help) {
            Link("Symcon-Dokumentation", destination: URL(string: "https://www.symcon.de/de/service/dokumentation/")!)
            Link("IPSView-Website", destination: URL(string: "https://ipsview.brownson.at/")!)
        }
    }

    private func zoom(_ delta: Double) {
        let pane = model.activePane
        pane.setZoom(model.config(pane.kind).zoom + delta)
    }
}

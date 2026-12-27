#if DEBUG
import AppKit
import WebKit
import VisuKit

/// Bedient die App für automatische Tests über echte Menüpunkte und Mausereignisse.
/// Nur in Debug-Builds enthalten und nur aktiv, wenn SVD_TEST_COMMANDS gesetzt ist.
/// Jede Zeile der Datei ist ein Befehl, Antworten stehen in „<Datei>.out“.
enum TestDriver {
    static var isActive: Bool { ProcessInfo.processInfo.environment["SVD_TEST_COMMANDS"] != nil }

    /// Adressen, die sonst im Browser geöffnet würden.
    static var opened: [String] = []

    static func start() {
        guard let path = ProcessInfo.processInfo.environment["SVD_TEST_COMMANDS"] else { return }
        Task {
            var done = 0
            while true {
                try? await Task.sleep(for: .milliseconds(100))
                let lines = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "").split(separator: "\n")
                guard lines.count > done else { continue }
                let answer = await run(String(lines[done]))
                done += 1
                let out = FileHandle(forWritingAtPath: path + ".out")
                out?.seekToEndOfFile()
                out?.write(Data("\(lines[done - 1]) => \(answer)\n".utf8))
                try? out?.close()
            }
        }
    }

    private static var window: NSWindow? { NSApp.windows.first { $0.isVisible && $0.styleMask.contains(.titled) && $0.frame.width >= 600 } }

    private static func run(_ line: String) async -> String {
        let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
        let argument = parts.count > 1 ? parts[1] : ""
        let numbers = argument.split(separator: " ").compactMap { Double($0) }
        switch parts[0] {
        case "wait":
            try? await Task.sleep(for: .seconds(numbers[0]))
            return "ok"
        case "menu":
            guard let (menu, index) = find(argument, in: NSApp.mainMenu) else { return "FEHLT" }
            guard menu.items[index].isEnabled else { return "deaktiviert" }
            menu.performActionForItem(at: index)
            return "ok"
        case "menustate":
            guard let (menu, index) = find(argument, in: NSApp.mainMenu) else { return "FEHLT" }
            return "an=\(menu.items[index].state == .on) aktiv=\(menu.items[index].isEnabled) taste=\(menu.items[index].keyEquivalent)"
        case "state":
            let model = AppModel.shared
            let panes = VisuKind.allCases.map { "\($0.rawValue):\(String(describing: model.panes[$0]!.state).prefix(60))" }
            let web = model.layout.visible.map { model.panes[$0]!.webView.frame.size }.map { "\(Int($0.width))x\(Int($0.height))" }
            return "sichtbar=\(model.layout.visible.map(\.rawValue)) aktiv=\(model.layout.active.rawValue) anteile=\(model.layout.shares.map { ($0 * 100).rounded() / 100 }) web=\(web) vollbild=\(window?.styleMask.contains(.fullScreen) ?? false) \(panes)"
        case "size":
            window?.setContentSize(NSSize(width: numbers[0], height: numbers[1]))
            return "\(window?.frame.size ?? .zero)"
        case "click", "drag":
            // Punkte ab der linken oberen Fensterecke.
            guard let window else { return "kein Fenster" }
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            let height = window.frame.height
            let from = NSPoint(x: numbers[0], y: height - numbers[1])
            let to = numbers.count > 3 ? NSPoint(x: numbers[2], y: height - numbers[3]) : from
            var steps: [(NSEvent.EventType, NSPoint)] = [(.leftMouseDown, from)]
            if to != from { for i in 1...8 { steps.append((.leftMouseDragged, NSPoint(x: from.x + (to.x - from.x) * Double(i) / 8, y: from.y + (to.y - from.y) * Double(i) / 8))) } }
            steps.append((.leftMouseUp, to))
            for (number, (type, point)) in steps.enumerated() {
                if let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                  windowNumber: window.windowNumber, context: nil, eventNumber: number, clickCount: 1, pressure: 1) {
                    NSApp.postEvent(event, atStart: false)
                }
                try? await Task.sleep(for: .milliseconds(30))
            }
            return "ok"
        case "tap":
            // Wie "click", aber direkt an die getroffene Ansicht: geht auch bei inaktivem Fenster.
            guard let window, let root = window.contentView?.superview else { return "kein Fenster" }
            let point = NSPoint(x: numbers[0], y: window.frame.height - numbers[1])
            guard let target = root.hitTest(point) else { return "nichts getroffen" }
            for type in [NSEvent.EventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { continue }
                switch type {
                case .leftMouseDown: target.mouseDown(with: event)
                case .leftMouseUp: target.mouseUp(with: event)
                default: target.mouseMoved(with: event)
                }
                try? await Task.sleep(for: .milliseconds(80))
            }
            return "\(Swift.type(of: target)) \((target as? WKWebView)?.url?.absoluteString.prefix(50) ?? "")"
        case "opened":
            return "\(opened)"
        case "windows":
            return NSApp.windows.map { "\($0.identifier?.rawValue ?? "-") \($0.isVisible) mini=\($0.isMiniaturized) \($0.frame)" }.joined(separator: " | ") + " aktiv=\(NSApp.isActive) versteckt=\(NSApp.isHidden) schirme=\(NSScreen.screens.count)"
        case "show":
            NSApp.unhide(nil)
            NSApp.activate()
            NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true }?.makeKeyAndOrderFront(nil)
            return "ok"
        case "js":
            let kind = VisuKind(rawValue: String(argument.prefix { $0 != " " }))!
            let code = argument.drop { $0 != " " }
            do {
                let value = try await AppModel.shared.panes[kind]!.webView.callAsyncJavaScript("return await (" + code + ")", contentWorld: .page)
                return "\(value ?? "nil")"
            } catch { return "Fehler: \(error)" }
        case "embedded":
            return AppModel.shared.panes[.ipsview]!.embeddedPages!.debugViews
                .map { "\($0.url?.absoluteString ?? "-") \($0.title ?? "") \($0.frame) zoom=\($0.pageZoom) versteckt=\($0.isHidden)" }.joined(separator: " ; ")
        case "embeddedjs":
            var answers: [String] = []
            for view in AppModel.shared.panes[.ipsview]!.embeddedPages!.debugViews {
                answers.append("\((try? await view.evaluateJavaScript(argument)) ?? "nil")")
            }
            return "\(answers)"
        case "trust":
            AppModel.shared.panes[VisuKind(rawValue: argument)!]!.trustCertificate()
            return "ok"
        case "settings":
            AppModel.shared.settingsTab = argument
            guard let (menu, index) = find(nil, in: NSApp.mainMenu) else { return "FEHLT" }
            menu.performActionForItem(at: index)
            return "ok"
        case "password":
            let bits = argument.split(separator: " ", maxSplits: 1).map(String.init)
            AppModel.shared.setPassword(bits.count > 1 ? bits[1] : "", for: VisuKind(rawValue: bits[0])!)
            return AppModel.shared.keychainError ?? "ok"
        case "menus":
            return NSApp.mainMenu?.items.map { "\($0.title): \($0.submenu?.items.map(\.title).filter { !$0.isEmpty } ?? [])" }.joined(separator: " | ") ?? ""
        case "fullscreen":
            window?.toggleFullScreen(nil)
            return "ok"
        case "list":
            let kind = VisuKind(rawValue: argument)!, model = AppModel.shared
            do {
                let (data, _) = try await model.client.send(SymconAPI.listRequest(kind: kind, root: model.target(kind)!.root), credential: nil)
                return try SymconAPI.parseList(kind: kind, data: data).prefix(3).map { "\($0.name)=\($0.id)" }.joined(separator: ", ")
            } catch { return "\(error)" }
        case "quit":
            NSApp.terminate(nil)
            return "ok"
        default: return "unbekannt"
        }
    }

    /// Sucht nach Titel, ohne Titel nach dem Einstellungsbefehl (⌘,).
    private static func find(_ title: String?, in menu: NSMenu?) -> (NSMenu, Int)? {
        guard let menu else { return nil }
        menu.delegate?.menuNeedsUpdate?(menu)
        menu.update()
        for (index, item) in menu.items.enumerated() {
            if title.map({ item.title == $0 }) ?? (item.keyEquivalent == ",") { if item.submenu == nil { return (menu, index) } }
            if let hit = find(title, in: item.submenu) { return hit }
        }
        return nil
    }
}
#endif

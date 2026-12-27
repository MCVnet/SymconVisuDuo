import AppKit
import WebKit

/// Dialoge, die eine Webseite auslösen kann.
enum WebDialogs {
    static func alert(_ message: String, title: String, in view: WKWebView) async {
        _ = await present(make(message, title: title, buttons: ["OK"]), in: view)
    }

    static func confirm(_ message: String, title: String, in view: WKWebView) async -> Bool {
        await present(make(message, title: title, buttons: ["OK", "Abbrechen"]), in: view) == .alertFirstButtonReturn
    }

    static func prompt(_ message: String, title: String, text: String?, in view: WKWebView) async -> String? {
        let box = make(message, title: title, buttons: ["OK", "Abbrechen"])
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = text ?? ""
        box.accessoryView = field
        return await present(box, in: view) == .alertFirstButtonReturn ? field.stringValue : nil
    }

    static func chooseFiles(_ parameters: WKOpenPanelParameters) async -> [URL]? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        return await panel.begin() == .OK ? panel.urls : nil
    }

    private static func make(_ message: String, title: String, buttons: [String]) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        for button in buttons { alert.addButton(withTitle: button) }
        return alert
    }

    private static func present(_ alert: NSAlert, in view: WKWebView) async -> NSApplication.ModalResponse {
        guard let window = view.window else { return alert.runModal() }
        return await alert.beginSheetModal(for: window)
    }
}

/// Öffnet eine Adresse im Standardprogramm.
func openExternally(_ url: URL) {
    #if DEBUG
    if TestDriver.isActive { TestDriver.opened.append(url.absoluteString); return }
    #endif
    NSWorkspace.shared.open(url)
}

/// Downloads aus allen Web-Ansichten, mit Sichern-Dialog.
final class Downloads: NSObject, WKDownloadDelegate {
    static let shared = Downloads()
    private var active: [WKDownload] = []

    func keep(_ download: WKDownload) {
        download.delegate = self
        active.append(download)
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedFilename
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        guard await panel.begin() == .OK, let url = panel.url else { return nil }
        // Das Überschreiben hat der Sichern-Dialog bereits bestätigt.
        try? FileManager.default.removeItem(at: url)
        return url
    }

    func downloadDidFinish(_ download: WKDownload) { active.removeAll { $0 === download } }
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) { active.removeAll { $0 === download } }
}

/// Erkennt eine Seite, die immer wieder abstürzt.
struct CrashGuard {
    private var times: [Date] = []

    /// `true`, wenn ein sofortiger neuer Versuch vertretbar ist (höchstens drei je Minute).
    mutating func allowsReload(now: Date = Date()) -> Bool {
        times = times.filter { now.timeIntervalSince($0) < 60 } + [now]
        return times.count <= 3
    }
}

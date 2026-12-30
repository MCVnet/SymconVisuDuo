import AppKit
import Observation
import VisuKit
import WebKit

/// Eine Visualisierung: Web-Ansicht, Anmeldung, Überwachung und Wiederverbindung.
@Observable
final class PaneController: NSObject {
    enum State: Equatable {
        case unconfigured
        case loading
        case ready
        /// Seite steht noch, der Server antwortet aber nicht mehr.
        case interrupted
        case failed(PaneFailure)
    }

    let kind: VisuKind
    private(set) var state: State = .unconfigured
    private(set) var target: PaneTarget?

    @ObservationIgnored private unowned let model: AppModel
    @ObservationIgnored private var started = false
    @ObservationIgnored private var misses = 0
    @ObservationIgnored private var monitor: Task<Void, Never>?
    @ObservationIgnored private var check: Task<Void, Never>?
    @ObservationIgnored private var mustReload = false
    @ObservationIgnored private var pendingCertificate: (print: String, host: String, port: Int)?
    @ObservationIgnored private var crashes = CrashGuard()

    @ObservationIgnored private(set) lazy var webView: WKWebView = makeWebView()

    /// Nur IPSView: WebView-Elemente der View als eigenständige Web-Ansichten.
    @ObservationIgnored private(set) lazy var embeddedPages = kind == .ipsview ? EmbeddedPages(host: webView, trust: model.trust) : nil

    init(kind: VisuKind, model: AppModel) {
        self.kind = kind
        self.model = model
    }

    // MARK: Laden

    func setTarget(_ new: PaneTarget?) {
        guard new != target else { return }
        target = new
        if new == nil {
            stop()
            state = .unconfigured
        } else if started {
            load()
        } else {
            state = .loading
        }
    }

    func startIfNeeded() {
        guard !started, target != nil else { return }
        load()
    }

    func reload() { if target != nil { load() } }
    func reloadIfStarted() { if started { load() } }

    private func load() {
        guard let target else { return }
        started = true
        mustReload = false
        misses = 0
        state = .loading
        embeddedPages?.removeAll()
        installScripts(for: target)
        var request = URLRequest(url: target.url, timeoutInterval: 20)
        request.cachePolicy = .reloadRevalidatingCacheData
        // Adressen, die sich nur hinter # unterscheiden, lösen sonst kein Laden aus.
        webView.stopLoading()
        if let current = webView.url, Self.isSamePage(current, target.url) {
            webView.loadHTMLString("", baseURL: nil)
        }
        webView.load(request)
        webView.pageZoom = model.config(kind).zoom
        startMonitor()
    }

    private func stop() {
        started = false
        monitor?.cancel()
        check?.cancel()
        webView.stopLoading()
    }

    private static func isSamePage(_ a: URL, _ b: URL) -> Bool {
        a.host() == b.host() && a.port == b.port && a.path() == b.path()
    }

    private func installScripts(for target: PaneTarget) {
        let scripts = webView.configuration.userContentController
        scripts.removeAllUserScripts()
        if embeddedPages != nil { scripts.addUserScript(EmbeddedPages.script) }
        if let widgets = LoginScript.widgetScript(for: target) {
            scripts.addUserScript(WKUserScript(source: widgets, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        }
        guard let source = LoginScript.source(for: target, password: model.password(kind)) else { return }
        scripts.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
    }

    private func fail(_ error: Error) {
        let error = error as NSError
        // Abgebrochene oder ersetzte Ladevorgänge sind keine Fehler.
        if error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled { return }
        if error.domain == "WebKitErrorDomain" && error.code == 102 { return }
        state = .failed(.network(code: error.code, host: target?.root.host() ?? "Server"))
    }

    // MARK: Überwachung

    private func startMonitor() {
        monitor?.cancel()
        monitor = Task { [weak self] in
            var retryDelay = 3.0
            while !Task.isCancelled {
                guard let self else { return }
                let isHealthy = state == .ready || state == .loading
                // Im Normalfall alle 15 Sekunden, bei einer Störung zügig und dann seltener.
                try? await Task.sleep(for: .seconds(isHealthy ? 15 : retryDelay))
                retryDelay = isHealthy ? 3 : min(retryDelay * 1.5, 30)
                if !Task.isCancelled { await checkReachability() }
            }
        }
    }

    func checkNow() {
        guard started else { return }
        check?.cancel()
        check = Task { [weak self] in await self?.checkReachability() }
    }

    func reloadWhenReachable() {
        guard started else { return }
        mustReload = true
        checkNow()
        startMonitor()
    }

    private func checkReachability() async {
        guard started, let target else { return }
        if case .failed(let failure) = state, !failure.retries { return }
        let status = try? await model.client.status(of: target.probeURL, credential: model.credential(kind))
        guard !Task.isCancelled, target == self.target else { return }
        let reachable = status.map { $0 < 500 } ?? false

        if reachable {
            misses = 0
            switch state {
            case .interrupted, .failed: load()
            case .ready where mustReload: load()
            default: break
            }
        } else {
            misses += 1
            guard state == .ready else { return }
            // Ein einzelner Aussetzer ist noch keine Störung.
            if misses >= 2 { state = .interrupted; return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { await checkReachability() }
        }
    }

    // MARK: Bedienung

    func setZoom(_ zoom: Double) {
        let value = min(max((zoom * 100).rounded() / 100, 0.5), 3)
        model.update(kind) { $0.zoom = value }
        webView.pageZoom = value
    }

    func openInBrowser() {
        if let target { openExternally(target.url) }
    }

    func trustCertificate() {
        guard let pendingCertificate else { return }
        model.trust.trust(pendingCertificate.print, host: pendingCertificate.host, port: pendingCertificate.port)
        reload()
    }

    var certificateFingerprint: String? { pendingCertificate?.print }

    /// Löscht gespeicherte Anmeldungen und Seitendaten dieses Bereichs.
    func clearWebsiteData() async {
        let store = webView.configuration.websiteDataStore
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        reloadIfStarted()
    }

    // MARK: Aufbau

    private func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: kind.dataStoreID)
        #if DEBUG
        // Testinstanzen dürfen den Web-Speicher der echten App nicht berühren.
        if TestDriver.isActive { config.websiteDataStore = .nonPersistent() }
        #endif
        // Ausgeblendete Bereiche laufen weiter, damit Werte beim Wechsel aktuell sind.
        config.preferences.inactiveSchedulingPolicy = .none
        config.preferences.isElementFullscreenEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: 1024, height: 700), configuration: config)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsMagnification = false
        view.setAccessibilityLabel(kind.title)
        #if DEBUG
        view.isInspectable = true
        #endif
        return view
    }
}

// MARK: - Navigation

extension PaneController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url, let target else { return .allow }
        guard action.targetFrame?.isMainFrame == true else { return .allow }
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            if url.scheme == "about" { return .allow }
            if action.navigationType == .linkActivated { openExternally(url) }
            return .cancel
        }
        // Fremde Seiten gehören in den Browser, nicht in die Visualisierung.
        if !target.isSameOrigin(url) {
            if action.navigationType == .linkActivated {
                openExternally(url)
                return .cancel
            }
            return .allow
        }
        // Neuladen durch die Seite selbst: ohne Passwort in der Anfrage neu beginnen.
        if LoginScript.carriesSecret(url, kind: kind), action.navigationType != .backForward,
           url.fragment == nil || action.navigationType == .reload || !Self.isSamePage(webView.url ?? url, url) {
            Task { self.reload() }
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if response.isForMainFrame, let http = response.response as? HTTPURLResponse,
           let failure = PaneFailure.http(status: http.statusCode, kind: kind) {
            state = .failed(failure)
            return .cancel
        }
        return response.canShowMIMEType ? .allow : .download
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView.url?.scheme != "about", state == .loading else { return }
        state = .ready
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail(error) }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if crashes.allowsReload() { reload() } else { state = .failed(.crashed) }
    }

    func webView(_ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        switch space.authenticationMethod {
        case NSURLAuthenticationMethodServerTrust:
            guard let trust = space.serverTrust, let print = ServerTrust.fingerprint(trust) else { return (.performDefaultHandling, nil) }
            if model.trust.isTrusted(print, host: space.host, port: space.port) {
                return (.useCredential, URLCredential(trust: trust))
            }
            if space.host == target?.root.host() { pendingCertificate = (print, space.host, space.port) }
            return (.performDefaultHandling, nil)
        case NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest:
            // Zugangsdaten nur an den eingerichteten Server, und nur einmal.
            guard challenge.previousFailureCount == 0, let target, space.host == target.root.host(),
                  space.port == target.root.port ?? (target.root.scheme == "https" ? 443 : 80),
                  let credential = model.credential(kind) else { return (.performDefaultHandling, nil) }
            return (.useCredential, credential)
        default:
            return (.performDefaultHandling, nil)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { Downloads.shared.keep(download) }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { Downloads.shared.keep(download) }
}

// MARK: - Dialoge und Fenster

extension PaneController: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, ["http", "https", "mailto", "tel"].contains(url.scheme?.lowercased() ?? "") {
            openExternally(url)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
        await WebDialogs.alert(message, title: kind.title, in: webView)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await WebDialogs.confirm(message, title: kind.title, in: webView)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo) async -> String? {
        await WebDialogs.prompt(prompt, title: kind.title, text: defaultText, in: webView)
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo) async -> [URL]? {
        await WebDialogs.chooseFiles(parameters)
    }
}

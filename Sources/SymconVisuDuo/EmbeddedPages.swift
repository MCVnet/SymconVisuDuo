import AppKit
import VisuKit
import WebKit

/// Zeigt die „WebView“-Elemente einer IPSView-View als eigenständige Web-Ansichten.
///
/// Der WebClient bettet sie als `iframe` ein. Fremde Seiten bekommen dort keine
/// Anmelde-Cookies, und manche verbieten die Einbettung ganz. Die IPSView-Mac-App
/// kennt das Problem nicht, weil sie eigene Web-Ansichten nutzt. Hier geschieht
/// dasselbe: Ein Skript meldet Lage und Adresse, darüber liegt eine native Ansicht.
final class EmbeddedPages: NSObject, WKScriptMessageHandler {
    static let messageName = "embeddedPages"
    private static let cacheLimit = 4

    private unowned let host: WKWebView
    private let trust: ServerTrust
    private var pages: [String: EmbeddedPage] = [:]
    /// Zuletzt gezeigte Seiten zuerst. Sie bleiben beim Seitenwechsel in der View geladen.
    private var recent: [String] = []

    init(host: WKWebView, trust: ServerTrust) {
        self.host = host
        self.trust = trust
        super.init()
        host.configuration.userContentController.add(self, contentWorld: .defaultClient, name: Self.messageName)
    }

    /// Meldet fremde http(s)-Seiten in iframes und stellt den iframe selbst still.
    static let script = WKUserScript(source: """
    (function () {
      if (window.top !== window) return;
      var addresses = new WeakMap(), last = '';
      function collect(root, found) {
        root.querySelectorAll('*').forEach(function (el) {
          if (el.tagName === 'IFRAME') found.push(el);
          if (el.shadowRoot) collect(el.shadowRoot, found);
        });
        return found;
      }
      setInterval(function () {
        var list = [];
        collect(document, []).forEach(function (frame) {
          var url = addresses.get(frame), source = frame.getAttribute('src') || '';
          // Eine neue Adresse kann auch später kommen, etwa aus einer Symcon-Variable.
          if (!url || source !== 'about:blank') {
            addresses.delete(frame);
            try { url = new URL(source, location.href); } catch (e) { return; }
            if (!/^https?:$/.test(url.protocol) || url.origin === location.origin) return;
            url = url.href;
            addresses.set(frame, url);
            frame.src = 'about:blank';
          }
          var box = frame.getBoundingClientRect(), style = getComputedStyle(frame);
          if (box.width < 2 || box.height < 2 || style.visibility === 'hidden') return;
          list.push({ url: url, x: box.left, y: box.top, width: box.width, height: box.height, scale: box.width / (frame.offsetWidth || box.width) });
        });
        var text = JSON.stringify(list);
        if (text !== last) { last = text; webkit.messageHandlers.\(messageName).postMessage(text); }
      }, 100);
    })();
    """, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient)

    private struct Item: Decodable { let url: String; let x, y, width, height, scale: Double }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let text = message.body as? String,
              let items = try? JSONDecoder().decode([Item].self, from: Data(text.utf8)) else { return }
        update(items)
    }

    private func update(_ items: [Item]) {
        var seen: [String: Int] = [:]
        var visible: Set<String> = []
        for item in items {
            guard let url = URL(string: item.url), ["http", "https"].contains(url.scheme ?? "") else { continue }
            // Dieselbe Adresse kann mehrfach vorkommen.
            let count = seen[item.url, default: 0]
            seen[item.url] = count + 1
            let key = "\(count)|\(item.url)"
            visible.insert(key)

            let page = pages[key] ?? EmbeddedPage(url: url, dataStore: host.configuration.websiteDataStore, trust: trust)
            pages[key] = page
            recent.removeAll { $0 == key }
            recent.insert(key, at: 0)

            let zoom = host.pageZoom
            var frame = NSRect(x: item.x * zoom, y: item.y * zoom, width: item.width * zoom, height: item.height * zoom)
            if !host.isFlipped { frame.origin.y = host.bounds.height - frame.maxY }
            if page.view.superview !== host { host.addSubview(page.view) }
            page.view.frame = frame
            // Auf ganze Prozent, sonst zeichnet WebKit durch Rundungsfehler unscharf.
            page.view.pageZoom = max((zoom * item.scale * 100).rounded() / 100, 0.1)
            page.view.isHidden = false
        }
        for (key, page) in pages where !visible.contains(key) { page.view.isHidden = true }
        for key in recent.dropFirst(max(Self.cacheLimit, visible.count)) { drop(key) }
        recent = recent.filter { pages[$0] != nil }
    }

    /// Beim Neuladen der View beginnen auch die eingebetteten Seiten neu.
    func removeAll() {
        for key in Array(pages.keys) { drop(key) }
        recent = []
    }

    private func drop(_ key: String) {
        pages[key]?.view.stopLoading()
        pages[key]?.view.removeFromSuperview()
        pages[key] = nil
    }

    #if DEBUG
    var debugViews: [WKWebView] { pages.values.map(\.view) }
    #endif
}

/// Eine einzelne eingebettete Seite.
final class EmbeddedPage: NSObject, WKNavigationDelegate, WKUIDelegate {
    let view: WKWebView
    private let url: URL
    private let trust: ServerTrust
    private var crashes = CrashGuard()

    init(url: URL, dataStore: WKWebsiteDataStore, trust: ServerTrust) {
        self.url = url
        self.trust = trust
        let config = WKWebViewConfiguration()
        // Derselbe dauerhafte Speicher: Eine Anmeldung bleibt über Neustarts erhalten.
        config.websiteDataStore = dataStore
        config.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        config.preferences.isElementFullscreenEnabled = true
        view = WKWebView(frame: .zero, configuration: config)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: url, timeoutInterval: 20))
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let error = error as NSError
        if error.code == NSURLErrorCancelled || error.domain == "WebKitErrorDomain" { return }
        show(.network(code: error.code, host: url.host() ?? "Server"), retryAfter: 30)
    }

    private func show(_ failure: PaneFailure, retryAfter seconds: Int?) {
        func escape(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let refresh = seconds.map { "<meta http-equiv=\"refresh\" content=\"\($0);url=\(escape(url.absoluteString))\">" } ?? ""
        view.loadHTMLString("""
        <meta name="color-scheme" content="light dark">\(refresh)
        <body style="font:15px -apple-system;display:grid;place-content:center;height:90vh;text-align:center;gap:8px">
        <b>\(escape(failure.title))</b><span>\(escape(url.host() ?? ""))</span><a href="\(escape(url.absoluteString))">Erneut verbinden</a>
        """, baseURL: nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if crashes.allowsReload() { webView.load(URLRequest(url: url)) } else { show(.crashed, retryAfter: nil) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let target = action.request.url, action.targetFrame?.isMainFrame == true else { return .allow }
        if action.shouldPerformDownload { return .download }
        guard ["mailto", "tel"].contains(target.scheme?.lowercased() ?? "") else { return .allow }
        if action.navigationType == .linkActivated { openExternally(target) }
        return .cancel
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        response.canShowMIMEType ? .allow : .download
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { Downloads.shared.keep(download) }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { Downloads.shared.keep(download) }

    func webView(_ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust, let serverTrust = space.serverTrust,
              let print = ServerTrust.fingerprint(serverTrust),
              trust.isTrusted(print, host: space.host, port: space.port) else { return (.performDefaultHandling, nil) }
        return (.useCredential, URLCredential(trust: serverTrust))
    }

    /// Angeklickte Links für ein neues Fenster gehen in den Browser, damit die Seite stehen bleibt.
    /// Per Skript geöffnete Fenster (oft Teil einer Anmeldung) öffnen in derselben Fläche.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let target = action.request.url, ["http", "https"].contains(target.scheme?.lowercased() ?? "") else { return nil }
        if action.navigationType == .linkActivated { openExternally(target) } else { webView.load(action.request) }
        return nil
    }

    private var title: String { url.host() ?? "Webseite" }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
        await WebDialogs.alert(message, title: title, in: webView)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await WebDialogs.confirm(message, title: title, in: webView)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo) async -> String? {
        await WebDialogs.prompt(prompt, title: title, text: defaultText, in: webView)
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo) async -> [URL]? {
        await WebDialogs.chooseFiles(parameters)
    }
}

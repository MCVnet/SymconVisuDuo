import Foundation
import WebKit
import Observation
#if os(iOS)
import UIKit
#endif

struct Profile: Codable, Equatable {
    var server = ""
    var panes: [VisuKind: PaneConfig] = [:]
    var names: [VisuKind: String] = [:]
    var widths: [VisuKind: Int] = [:]

    func target(_ kind: VisuKind) -> PaneTarget? {
        PaneTarget(kind: kind, config: panes[kind] ?? PaneConfig(), sharedAddress: server)
    }

    func credentialTarget(_ kind: VisuKind) -> PaneTarget? {
        var config = panes[kind] ?? PaneConfig()
        config.useClientSettings = false
        return PaneTarget(kind: kind, config: config, sharedAddress: server)
    }

    func validate() throws {
        for address in [server] + panes.values.map(\.ownAddress) where !address.isEmpty {
            guard ServerAddress.normalize(address) != nil,
                  let parts = URLComponents(string: address.contains("://") ? address : "http://" + address),
                  parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil else {
                throw SetupProblem("Bitte nur die Adresse ohne Passwort, ? oder # eintragen.")
            }
        }
        guard VisuKind.allCases.contains(where: { target($0) != nil }) else {
            throw SetupProblem("Bitte zuerst eine Serveradresse eintragen.")
        }
    }
}

struct SetupProblem: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

@MainActor @Observable final class PhoneModel {
    private(set) var profile: Profile
    var active: VisuKind {
        didSet { UserDefaults.standard.set(active.rawValue, forKey: "active") }
    }
    private(set) var pages: [VisuKind: PhonePage] = [:]
    private let vault = Keychain(service: "de.mcvnet.symconvisuduo.ios")
    private var secrets: [Keychain.Item: String] = [:]

    init() {
        let defaults = UserDefaults.standard
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--fresh-ui-test") {
            defaults.removeObject(forKey: "profile")
            defaults.removeObject(forKey: "active")
        }
        #endif
        profile = defaults.data(forKey: "profile").flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
        active = VisuKind(rawValue: defaults.string(forKey: "active") ?? "") ?? .ipsview
    }

    func start() async {
        secrets = await vault.readAll(VisuKind.allCases.map { .visualization($0.rawValue) })
        show(active)
    }

    func show(_ kind: VisuKind) {
        active = kind
        guard pages[kind] == nil, let target = profile.target(kind) else { return }
        let page = PhonePage(target: target, width: profile.widths[kind] ?? 0,
                             password: secrets[.visualization(kind.rawValue)] ?? "")
        pages[kind] = page
        page.load()
    }

    func hasPassword(_ kind: VisuKind) -> Bool {
        secrets[.visualization(kind.rawValue)]?.isEmpty == false
    }

    func save(_ draft: Profile, kind: VisuKind, replacements: [VisuKind: String]) throws {
        try draft.validate()
        let data = try JSONEncoder().encode(draft)
        var updates: [Keychain.Item: String] = [:]
        for tab in VisuKind.allCases {
            let item = Keychain.Item.visualization(tab.rawValue)
            if let target = draft.target(tab), target.ipsAuth != 1 {
                let unchanged = profile.credentialTarget(tab) == draft.credentialTarget(tab)
                let password = replacements[tab] ?? (unchanged ? secrets[item] ?? "" : "")
                guard !target.ipsUser.isEmpty, !password.isEmpty else {
                    throw SetupProblem("Bitte Benutzername und Passwort für IPSView eintragen.")
                }
            }
            if let value = replacements[tab] {
                guard value.isEmpty || draft.target(tab) != nil else { throw SetupProblem("Für \(tab.title) fehlt die Adresse.") }
                updates[item] = value
            } else if profile.credentialTarget(tab) != draft.credentialTarget(tab) {
                updates[item] = ""
            }
        }
        var written: [Keychain.Item] = []
        for (item, value) in updates {
            if let message = vault.write(value, for: item) {
                for old in written { vault.write(secrets[old] ?? "", for: old) }
                throw SetupProblem(message)
            }
            written.append(item)
        }
        for tab in VisuKind.allCases where profile.target(tab) != draft.target(tab)
            || profile.widths[tab] != draft.widths[tab] || replacements[tab] != nil {
            pages.removeValue(forKey: tab)?.stop()
        }
        secrets.merge(updates) { _, value in value }
        UserDefaults.standard.set(data, forKey: "profile")
        profile = draft
        show(kind)
    }
}

@MainActor @Observable final class PhonePage: NSObject, WKNavigationDelegate, WKUIDelegate {
    let target: PaneTarget
    let web: WKWebView
    var errorText: String?
    var loading = false
    private var retry: Task<Void, Never>?
    private var delay = 3
    private var crashes: [Date] = []

    init(target: PaneTarget, width: Int, password: String) {
        self.target = target
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: target.kind.dataStoreID)
        func inject(_ source: String) {
            config.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart,
                                                                   forMainFrameOnly: true, in: .defaultClient))
        }
        if target.kind == .ipsview {
            inject("""
            (() => {
              const style = document.createElement('style');
              style.textContent = 'html,body{background-color:#0b1829!important}';
              function attach() {
                if (!document.documentElement) return;
                document.documentElement.appendChild(style);
                observer.disconnect();
              }
              const observer = new MutationObserver(attach);
              observer.observe(document, {childList:true});
              attach();
              let ticks = 0;
              const timer = setInterval(() => {
                if (document.querySelector('flutter-view,flt-glass-pane,canvas') || ++ticks >= 100) {
                  clearInterval(timer);
                  setTimeout(() => style.remove(), 350);
                }
              }, 100);
            })();
            """)
        }
        if let widgets = LoginScript.widgetScript(for: target) {
            config.userContentController.addUserScript(WKUserScript(source: widgets, injectionTime: .atDocumentStart,
                                                                   forMainFrameOnly: true, in: .page))
        }
        if let source = LoginScript.source(for: target, password: password) {
            inject(source)
        }
        if width > 0, target.kind != .ipsview, let origin = LoginScript.originString(target.root) {
            inject("""
            (() => {
              if(location.origin !== \(LoginScript.js(origin))) return;
              const update = () => {
                if(!document.head) return;
                const content='width=\(width), user-scalable=yes';
                let tag=document.head.querySelector('meta[name=viewport i]');
                if(!tag){tag=document.createElement('meta');tag.name='viewport';document.head.appendChild(tag)}
                if(tag.content!==content) tag.content=content;
              };
              const observer=new MutationObserver(()=>{
                update();
                if(document.head){observer.disconnect();observer.observe(document.head,{childList:true,subtree:true,attributes:true,attributeFilter:['content','name']})}
              });
              observer.observe(document,{subtree:true,childList:true});update();
            })();
            """)
        }
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
        #if os(iOS)
        if target.kind == .ipsview {
            let navy = UIColor(red: 0.045, green: 0.095, blue: 0.16, alpha: 1)
            web.isOpaque = false
            web.backgroundColor = navy
            web.scrollView.backgroundColor = navy
            web.underPageBackgroundColor = navy
        }
        #endif
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
    }

    func stop() {
        retry?.cancel()
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.stopLoading()
    }

    func load() {
        retry?.cancel()
        errorText = nil
        loading = true
        web.load(URLRequest(url: target.url, cachePolicy: target.kind == .ipsview ? .useProtocolCachePolicy : .reloadIgnoringLocalCacheData, timeoutInterval: 25))
    }

    private func fail(_ message: String, again: Bool) {
        retry?.cancel()
        loading = false
        errorText = message
        guard again else { return }
        let seconds = delay
        delay = min(delay * 2, 60)
        retry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            self?.load()
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        delay = 3
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let code = (error as NSError).code
        guard code != NSURLErrorCancelled, code != 102 else { return }
        let issue = PaneFailure.network(code: code, host: target.url.host ?? "")
        fail(issue.title + ". Prüfe die Adresse, das WLAN und den Zugriff auf das lokale Netzwerk.", again: issue.retries)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFailProvisionalNavigation: navigation, withError: error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        crashes = crashes.filter { Date().timeIntervalSince($0) < 60 } + [Date()]
        if crashes.count < 3 { load() } else { fail(PaneFailure.crashed.title, again: false) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.isForMainFrame, let http = response.response as? HTTPURLResponse,
           let issue = PaneFailure.http(status: http.statusCode, kind: target.kind) {
            decisionHandler(.cancel)
            fail(issue.title + " (HTTP \(http.statusCode))", again: issue.retries || http.statusCode >= 500)
        } else { decisionHandler(.allow) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if action.targetFrame?.isMainFrame != false, LoginScript.carriesSecret(url, kind: target.kind),
           url.fragment == nil || action.navigationType == .reload || webView.url?.path != url.path || !target.isSameOrigin(url) {
            decisionHandler(.cancel)
            load()
            return
        }
        #if os(iOS)
        if action.targetFrame?.isMainFrame != false, action.navigationType == .linkActivated,
           !target.isSameOrigin(url), ["https","http","tel","mailto"].contains(url.scheme ?? "") {
            decisionHandler(.cancel)
            UIApplication.shared.open(url)
            return
        }
        #endif
        if action.targetFrame == nil {
            decisionHandler(.cancel)
            if target.isSameOrigin(url) { webView.load(action.request) }
            return
        }
        decisionHandler(.allow)
    }
}

#if os(iOS)
extension PhonePage {
    private func present(_ dialog: UIAlertController) -> Bool {
        guard let controller = web.window?.rootViewController, controller.presentedViewController == nil else { return false }
        controller.present(dialog, animated: true)
        return true
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let dialog = UIAlertController(title: frame.securityOrigin.host, message: message, preferredStyle: .alert)
        dialog.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        if !present(dialog) { completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let dialog = UIAlertController(title: frame.securityOrigin.host, message: message, preferredStyle: .alert)
        dialog.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in completionHandler(false) })
        dialog.addAction(UIAlertAction(title: "Bestätigen", style: .default) { _ in completionHandler(true) })
        if !present(dialog) { completionHandler(false) }
    }

    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard [NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest].contains(space.authenticationMethod)
        else { completionHandler(.performDefaultHandling, nil); return }
        guard challenge.previousFailureCount < 2 else { completionHandler(.cancelAuthenticationChallenge, nil); return }
        let dialog = UIAlertController(title: "HTTP-Anmeldung", message: space.host, preferredStyle: .alert)
        dialog.addTextField { field in
            field.placeholder = "Benutzername"
            field.autocapitalizationType = .none
            field.textContentType = .username
        }
        dialog.addTextField { field in
            field.placeholder = "Passwort"
            field.isSecureTextEntry = true
            field.textContentType = .password
        }
        dialog.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in
            completionHandler(.cancelAuthenticationChallenge, nil)
        })
        dialog.addAction(UIAlertAction(title: "Anmelden", style: .default) { [weak dialog] _ in
            guard let fields = dialog?.textFields else { completionHandler(.cancelAuthenticationChallenge, nil); return }
            completionHandler(.useCredential, URLCredential(user: fields[0].text ?? "", password: fields[1].text ?? "", persistence: .forSession))
        })
        if !present(dialog) { completionHandler(.cancelAuthenticationChallenge, nil) }
    }
}
#endif

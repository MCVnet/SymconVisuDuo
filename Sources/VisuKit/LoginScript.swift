import Foundation

/// JavaScript, das ein gespeichertes Passwort an die Visualisierung übergibt.
/// Es läuft in einer eigenen Skriptwelt, nur im Hauptfenster der Seite und nur
/// auf dem eingerichteten Server.
public enum LoginScript {
    /// Name des Parameters, der das Passwort trägt. Eine Seitenadresse mit diesem
    /// Parameter darf nie als Anfrage an den Server gehen.
    public static func secretParameter(for kind: VisuKind) -> String? {
        switch kind {
        case .ipsview: "Pwd64"      // IPSView WebClient, Base64
        case .webfront: "password"  // von Symcon dokumentiert
        case .tiles: nil            // kein Parameter vorhanden, daher Eingabefeld
        }
    }

    public static func source(for target: PaneTarget, password: String) -> String? {
        guard !target.useClientSettings, !password.isEmpty, let origin = originString(target.root) else { return nil }
        let guardLine = "if (window.top !== window || location.origin !== \(js(origin))) return;"

        guard let parameter = secretParameter(for: target.kind) else {
            return """
            (function () {
              \(guardLine)
              var done = false;
              function fill(el) {
                if (done || !el || el.tagName !== 'INPUT' || el.type !== 'password' || el.value) return;
                done = true;
                el.value = \(js(password));
                el.dispatchEvent(new InputEvent('input', { bubbles: true, composed: true }));
                setTimeout(function () {
                  ['keydown', 'keyup'].forEach(function (type) {
                    el.dispatchEvent(new KeyboardEvent(type, { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, composed: true, cancelable: true }));
                  });
                }, 250);
              }
              document.addEventListener('focusin', function (event) {
                var el = event.composedPath()[0];
                setTimeout(function () { fill(el); }, 150);
              }, true);
            })();
            """
        }

        // Der Parameter kommt erst im Browser dazu. So steht das Passwort weder in
        // der Anfrage noch im Protokoll des Servers.
        var account = ""
        if target.ipsAuth != 1 {
            guard [0, 2].contains(target.ipsAuth), !target.ipsUser.isEmpty else { return nil }
            account = "query += (query ? '&' : '') + 'Auth=\(target.ipsAuth)&User=' + encodeURIComponent(\(js(target.ipsUser)));"
        }
        let value = target.kind == .ipsview ? Data(password.utf8).base64EncodedString() : password
        return """
        (function () {
          \(guardLine)
          if (location.pathname !== \(js(target.url.path(percentEncoded: true)))) return;
          var meta = document.createElement('meta');
          meta.name = 'referrer';
          meta.content = 'origin';
          document.documentElement.appendChild(meta);
          var query = location.search.replace(/^\\?/, '');
          \(account)
          query += (query ? '&' : '') + \(js(parameter)) + '=' + encodeURIComponent(\(js(value)));
          history.replaceState(history.state, '', location.pathname + '?' + query + location.hash);
        })();
        """
    }

    public static func carriesSecret(_ url: URL, kind: VisuKind) -> Bool {
        guard let name = secretParameter(for: kind),
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return false }
        return items.contains { $0.name == name }
    }

    static func originString(_ url: URL) -> String? {
        guard let scheme = url.scheme, let host = url.host(percentEncoded: true) else { return nil }
        let isDefault = url.port == nil || url.port == (scheme == "https" ? 443 : 80)
        let shown = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
        return "\(scheme)://\(shown.lowercased())" + (isDefault ? "" : ":\(url.port!)")
    }

    /// Sicheres JavaScript-Zeichenkettenliteral.
    static func js(_ text: String) -> String {
        let data = try! JSONEncoder().encode(text)
        return String(decoding: data, as: UTF8.self)
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
}

extension LoginScript {
    /// IPSView erstellt für HTMLBox und TileHTML jeweils einen neuen, noch
    /// nicht eingehängten Frame und setzt zuerst src, danach webContentN.
    /// srcdoc vermeidet eine Navigation zu langen data-URLs. Der Sandbox
    /// fehlt bewusst allow-same-origin, wie beim ursprünglichen data-Dokument.
    public static func widgetScript(for target: PaneTarget) -> String? {
        guard target.kind == .ipsview, let origin = originString(target.root) else { return nil }
        return """
        (() => {
          if (window !== top || location.origin !== \(js(origin)) || location.pathname !== new URL(\(js(target.probeURL.absoluteString))).pathname) return;
          const proto = HTMLIFrameElement.prototype;
          const name = Object.getOwnPropertyDescriptor(proto, 'name');
          if (!name?.configurable || !name.set) return;
          Object.defineProperty(proto, 'name', { ...name, set(value) {
            name.set.call(this, value);
            if (this.isConnected || !/^webContent[0-9]+$/.test(this.name) ||
                this.hasAttribute('sandbox') || this.hasAttribute('srcdoc')) return;
            const src = this.getAttribute('src') || '';
            const header = /^data:text\\/html(?:;charset=utf-8)?(;base64)?,/i.exec(src);
            if (!header) return;
            try {
              const data = decodeURIComponent(src.slice(header[0].length));
              const html = header[1] ? new TextDecoder().decode(Uint8Array.from(atob(data), c => c.charCodeAt(0))) : data;
              this.setAttribute('sandbox', 'allow-scripts allow-forms');
              // Mitteilungszentrale treats every iframe as Tile Visu. Only
              // adjust its automatic fallback, after explicit profile checks.
              this.srcdoc = html.includes('<title>Mitteilungszentrale</title>') && html.includes('function colorProfile(appearance)')
                ? html.replace("return window.parent===window?'ipsview':'tile';", "return 'ipsview';")
                : html;
            } catch (_) { /* Ungültige Nutzdaten dem Browser überlassen. */ }
          }});
        })();
        """
    }
}

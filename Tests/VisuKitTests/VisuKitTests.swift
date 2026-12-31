import Foundation
import Testing
@testable import VisuKit

private func target(_ kind: VisuKind, shared: String = "192.168.1.10", _ change: (inout PaneConfig) -> Void = { _ in }) -> PaneTarget? {
    var config = PaneConfig()
    change(&config)
    return PaneTarget(kind: kind, config: config, sharedAddress: shared)
}

@Suite struct Adressen {
    @Test(arguments: [
        ("192.168.1.10", "http://192.168.1.10:3777"),
        (" symcon.local ", "http://symcon.local:3777"),
        ("symcon.local:82", "http://symcon.local:82"),
        ("http://symcon.local", "http://symcon.local"),
        ("HTTPS://abc.ipmagic.de/", "https://abc.ipmagic.de/"),
        ("http://user:geheim@symcon:3777", "http://symcon:3777"),
        ("[fd00::1]:3777", "http://[fd00::1]:3777"),
    ])
    func ergaenztSchemaUndPort(input: String, expected: String) {
        #expect(ServerAddress.normalize(input)?.absoluteString == expected)
    }

    @Test(arguments: ["", "   ", "ftp://symcon", "http://", "zwei worte", "symcon:99999"])
    func lehntUnbrauchbaresAb(input: String) { #expect(ServerAddress.normalize(input) == nil) }

    @Test func standardpfade() {
        #expect(target(.ipsview)?.url.absoluteString == "http://192.168.1.10:3777/hook/ipsviewconnect/index.html")
        #expect(target(.tiles)?.url.absoluteString == "http://192.168.1.10:3777/tile/")
        #expect(target(.webfront)?.url.absoluteString == "http://192.168.1.10:3777/legacy/")
    }

    @Test func objektwahl() {
        #expect(target(.ipsview) { $0.objectID = 12345 }?.url.query() == "View=12345")
        #expect(target(.tiles) { $0.objectID = 12345 }?.url.absoluteString == "http://192.168.1.10:3777/tile/#12345")
        #expect(target(.webfront) { $0.objectID = 9 }?.probeURL.absoluteString == "http://192.168.1.10:3777/legacy/")
    }

    @Test func eigeneAdresseUndPfad() {
        #expect(target(.tiles) { $0.ownAddress = "https://haus.example/visu/#5" }?.url.absoluteString == "https://haus.example/visu/#5")
        #expect(target(.webfront) { $0.path = "wf/" }?.url.path() == "/wf/")
        #expect(target(.webfront) { $0.path = "/" }?.url.absoluteString == "http://192.168.1.10:3777/")
        #expect(target(.webfront, shared: "") == nil)
    }

    @Test func gleicherServer() throws {
        let t = try #require(target(.tiles, shared: "https://haus.example"))
        #expect(t.isSameOrigin(URL(string: "https://haus.example:443/x")!))
        #expect(!t.isSameOrigin(URL(string: "http://haus.example/x")!))
        #expect(!t.isSameOrigin(URL(string: "https://haus.example.evil.com/")!))
    }
}

@Suite struct Anmeldung {
    @Test func passwortStehtNieInDerAdresse() throws {
        for kind in VisuKind.allCases {
            let t = try #require(target(kind) { $0.objectID = 7 })
            #expect(!LoginScript.carriesSecret(t.url, kind: kind))
        }
    }

    @Test func skriptIstAnDenServerGebunden() throws {
        let t = try #require(target(.webfront))
        let source = try #require(LoginScript.source(for: t, password: "ge\"heim</script>\\"))
        #expect(source.contains(#"location.origin !== "http:\/\/192.168.1.10:3777""#))
        #expect(source.contains(#""ge\"heim<\/script>\\""#))
        #expect(LoginScript.source(for: t, password: "") == nil)
    }

    @Test func ipsviewNutztBase64() throws {
        let t = try #require(target(.ipsview))
        let source = try #require(LoginScript.source(for: t, password: "Tür"))
        #expect(source.contains("Pwd64") && source.contains(Data("Tür".utf8).base64EncodedString()))
        #expect(LoginScript.carriesSecret(URL(string: "http://a/x?View=1&Pwd64=abc")!, kind: .ipsview))
    }
}

@Suite struct Layout {
    @Test func tabWechseltInEinzelansicht() {
        var l = ViewLayout()
        l.select(.webfront)
        #expect(l.visible == [.webfront] && l.active == .webfront && !l.isSplit)
    }

    @Test func geteilteAnsichtMerktSichDieAuswahl() {
        var l = ViewLayout()
        l.show([.webfront, .tiles])
        l.toggleSplit()
        #expect(!l.isSplit)
        l.toggleSplit()
        #expect(l.visible == [.webfront, .tiles])
    }

    @Test func teilungEnthaeltImmerDenAktivenBereich() {
        var l = ViewLayout()
        l.select(.webfront)
        l.toggleSplit()
        #expect(l.isSplit && l.visible.contains(.webfront))
    }

    @Test func tabErsetztDenAktivenBereich() {
        var l = ViewLayout()
        l.show([.ipsview, .tiles])
        l.select(.webfront)
        #expect(l.visible == [.webfront, .tiles] && l.active == .webfront)
        l.replace(.webfront, with: .tiles)
        #expect(l.visible == [.tiles, .webfront])
    }

    @Test func letzterBereichBleibt() {
        var l = ViewLayout()
        l.close(.ipsview)
        #expect(l.visible == [.ipsview])
        l.toggle(.tiles); l.toggle(.webfront)
        #expect(l.visible == VisuKind.allCases)
        l.close(.webfront)
        #expect(l.visible.contains(l.active))
    }

    @Test func trennlinieHatGrenzen() {
        var l = ViewLayout()
        l.show([.ipsview, .tiles])
        l.moveDivider(after: 0, by: 0.2, from: [0.5, 0.5])
        #expect(abs(l.shares[0] - 0.7) < 0.001)
        l.moveDivider(after: 0, by: 5, from: l.shares)
        #expect(abs(l.shares[1] - ViewLayout.minimumShare) < 0.001)
        l.moveDivider(after: 1, by: 0.1, from: l.shares) // gibt es nicht
        #expect(abs(l.shares.reduce(0, +) - 1) < 0.001)
    }

    @Test func uebersteltSpeichern() throws {
        var l = ViewLayout()
        l.show([.webfront, .tiles]); l.isStacked = true
        l.moveDivider(after: 0, by: 0.1, from: l.shares)
        let back = try JSONDecoder().decode(ViewLayout.self, from: JSONEncoder().encode(l))
        #expect(back.validated() == l)
    }
}

@Suite struct Symcon {
    @Test func liestIPSViewListe() throws {
        let data = Data(#"{"jsonrpc":"2.0","id":1,"result":[{"viewID":57892,"viewName":"Haus.ipsView","authType":1},{"viewID":0,"viewName":"x"},{"viewID":1,"viewName":"App"}]}"#.utf8)
        #expect(try SymconAPI.parseList(kind: .ipsview, data: data) == [VisuEntry(id: 1, name: "App"), VisuEntry(id: 57892, name: "Haus")])
    }

    @Test func meldetServerfehler() {
        let data = Data(#"{"error":{"code":-32601,"message":"Method not found"}}"#.utf8)
        #expect(throws: SymconAPI.Failure(message: "Method not found")) { try SymconAPI.parseList(kind: .tiles, data: data) }
        #expect(throws: SymconAPI.Failure.self) { try SymconAPI.parseList(kind: .tiles, data: Data("<html>".utf8)) }
    }

    @Test func fehlertexte() {
        #expect(PaneFailure.http(status: 200, kind: .tiles) == nil)
        #expect(PaneFailure.http(status: 404, kind: .ipsview)?.message.contains("IPSViewConnect") == true)
        #expect(PaneFailure.http(status: 503, kind: .tiles)?.retries == true)
        #expect(!PaneFailure.crashed.retries)
        #expect(PaneFailure.network(code: NSURLErrorServerCertificateUntrusted, host: "a").isCertificateProblem)
    }
}

@Test func clientSettingsPersist() throws {
    let old = try JSONDecoder().decode(PaneConfig.self, from: Data(#"{"ownAddress":"","path":"","objectID":42,"httpUser":"","zoom":1}"#.utf8))
    #expect(old.useClientSettings == nil)
    var config = old
    config.useClientSettings = true
    let restored = try JSONDecoder().decode(PaneConfig.self, from: JSONEncoder().encode(config))
    let page = try #require(PaneTarget(kind: .ipsview, config: restored, sharedAddress: "example.org"))
    #expect(page.url.query == nil)
    #expect(restored.objectID == 42)
    #expect(LoginScript.source(for: page, password: "example") == nil)
    #expect(LoginScript.widgetScript(for: page) != nil)
    let tiles = try #require(PaneTarget(kind: .tiles, config: restored, sharedAddress: "example.org"))
    #expect(tiles.url.fragment == "42")
    #expect(LoginScript.widgetScript(for: tiles) == nil)
}

@Test(arguments: [0, 2]) func ipsAccount(_ method: Int) throws {
    let page = try #require(target(.ipsview) { $0.objectID = 42; $0.ipsAuth = method; $0.ipsUser = "a+b@example.org" })
    #expect(page.url.query == "View=42")
    let script = try #require(LoginScript.source(for: page, password: "example"))
    #expect(script.contains("Auth=\(method)&User="))
    #expect(script.contains("a+b@example.org"))
    #expect(page != target(.ipsview) { $0.objectID = 42; $0.ipsAuth = method; $0.ipsUser = "other" })
}

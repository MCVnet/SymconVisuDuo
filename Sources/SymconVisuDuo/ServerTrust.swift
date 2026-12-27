import CryptoKit
import Foundation
import Security

/// Zertifikate, denen der Nutzer ausdrücklich vertraut, je Host und Port mit Fingerabdruck.
/// Ändert sich das Zertifikat, wird erneut gefragt.
nonisolated final class ServerTrust: @unchecked Sendable {
    // UserDefaults ist threadsicher, weiterer Zustand existiert nicht.
    private let defaults: UserDefaults
    private let key = "trustedCertificates"

    init(defaults: UserDefaults) { self.defaults = defaults }

    static func fingerprint(_ trust: SecTrust) -> String? {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first else { return nil }
        return SHA256.hash(data: SecCertificateCopyData(leaf) as Data).map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    func isTrusted(_ fingerprint: String, host: String, port: Int) -> Bool {
        (defaults.dictionary(forKey: key) as? [String: String])?["\(host):\(port)"] == fingerprint
    }

    func trust(_ fingerprint: String, host: String, port: Int) {
        var all = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        all["\(host):\(port)"] = fingerprint
        defaults.set(all, forKey: key)
    }

    var isEmpty: Bool { (defaults.dictionary(forKey: key) ?? [:]).isEmpty }

    func forgetAll() { defaults.removeObject(forKey: key) }
}

/// Netzwerkzugriffe außerhalb der Web-Ansicht: Erreichbarkeit und Listen.
nonisolated final class ServerClient: NSObject, URLSessionTaskDelegate {
    private let trust: ServerTrust

    init(trust: ServerTrust) { self.trust = trust }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    /// Liefert den Statuscode oder wirft den Netzwerkfehler.
    func status(of url: URL, credential: URLCredential?) async throws -> Int {
        let (_, status) = try await send(URLRequest(url: url), credential: credential)
        return status
    }

    func send(_ request: URLRequest, credential: URLCredential?) async throws -> (Data, Int) {
        var request = request
        if let user = credential?.user, let password = credential?.password, !user.isEmpty {
            request.setValue("Basic " + Data("\(user):\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await Self.session.data(for: request, delegate: self)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    /// Zugangsdaten gehen bei einer Umleitung nicht an einen anderen Server.
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        guard let old = task.originalRequest?.url, let new = request.url,
              (old.scheme, old.host(), old.port) != (new.scheme, new.host(), new.port) else { return request }
        var request = request
        request.setValue(nil, forHTTPHeaderField: "Authorization")
        return request
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust, let serverTrust = space.serverTrust,
              let print = ServerTrust.fingerprint(serverTrust),
              trust.isTrusted(print, host: space.host, port: space.port) else { return (.performDefaultHandling, nil) }
        return (.useCredential, URLCredential(trust: serverTrust))
    }
}

import Foundation

/// Eine auf dem Server vorhandene View oder Visualisierung.
public struct VisuEntry: Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public init(id: Int, name: String) { self.id = id; self.name = name }
}

/// Die Listen, die auch die offiziellen Clients vor der Anmeldung abrufen.
/// Es wird nur gelesen.
public enum SymconAPI {
    public struct Failure: Error, Equatable { public let message: String }

    public static func method(for kind: VisuKind) -> String {
        switch kind {
        case .ipsview: "IVC_ListViews"
        case .tiles: "WFC_GetVisualizations"
        case .webfront: "WFC_GetConfigurators"
        }
    }

    public static func listRequest(kind: VisuKind, root: URL) -> URLRequest {
        let path = kind == .ipsview ? "hook/ipsviewconnect/api/" : "api/"
        var request = URLRequest(url: root.appending(path: path), timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(#"{"jsonrpc":"2.0","id":"1","method":"\#(method(for: kind))","params":[]}"#.utf8)
        return request
    }

    public static func parseList(kind: VisuKind, data: Data) throws -> [VisuEntry] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure(message: "Der Server hat keine verwertbare Liste geliefert.")
        }
        if let error = json["error"] as? [String: Any] {
            throw Failure(message: error["message"] as? String ?? "Unbekannter Fehler")
        }
        let (idKey, nameKey) = kind == .ipsview ? ("viewID", "viewName") : ("id", "title")
        return (json["result"] as? [[String: Any]] ?? []).compactMap { item in
            guard let id = item[idKey] as? Int, id > 0 else { return nil }
            var name = item[nameKey] as? String ?? ""
            if name.hasSuffix(".ipsView") { name.removeLast(8) }
            return VisuEntry(id: id, name: name.isEmpty ? "Ohne Namen" : name)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

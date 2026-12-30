import SwiftUI
import VisuKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.settingsTab) {
            Tab("Server", systemImage: "server.rack", value: "server") { ServerSettings() }
            ForEach(VisuKind.allCases) { kind in
                Tab(kind.title, systemImage: kind.symbol, value: kind.rawValue) { PaneSettings(kind: kind) }
            }
        }
        .frame(width: 560)
        .alert("Passwort konnte nicht gesichert werden", isPresented: Binding(
            get: { model.keychainError != nil }, set: { if !$0 { model.keychainError = nil } })) {} message: {
            Text(model.keychainError ?? "")
        }
    }
}

private struct ServerSettings: View {
    @Environment(AppModel.self) private var model
    @State private var hasCertificates = false

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                CommitField(title: "Serveradresse", prompt: "192.168.1.10", value: model.sharedAddress) { model.sharedAddress = $0 }
                AddressHint(text: model.sharedAddress)
            } footer: {
                FooterText("Gilt für alle drei Visualisierungen. Ohne weitere Angabe werden http und Port 3777 verwendet. Auch eine Symcon-Connect-Adresse mit https:// ist möglich.")
            }
            Section("Erreichbarkeit") {
                ForEach(VisuKind.allCases) { ConnectionTestRow(kind: $0) }
            }
            Section("Verhalten") {
                Toggle("Nach dem Ruhezustand neu verbinden", isOn: $model.reloadsAfterSleep).controlSize(.mini)
            }
            if hasCertificates {
                Section("Sicherheit") {
                    LabeledContent("Selbst bestätigte Zertifikate") {
                        Button("Vertrauen widerrufen") {
                            model.trust.forgetAll()
                            hasCertificates = false
                            model.reloadAll()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { hasCertificates = !model.trust.isEmpty }
    }
}

private struct PaneSettings: View {
    @Environment(AppModel.self) private var model
    let kind: VisuKind
    @State private var entries: [VisuEntry] = []
    @State private var listError: String?
    @State private var isLoading = false

    var body: some View {
        let config = model.config(kind)
        Form {
            Section {
                if kind == .ipsview {
                    Toggle("Verbindung in IPSView verwalten", isOn: Binding(
                        get: { config.useClientSettings == true },
                        set: { value in model.update(kind) { $0.useClientSettings = value } }))
                }
                if kind != .ipsview || config.useClientSettings != true {
                    Picker(kind == .ipsview ? "View" : "Visualisierung", selection: Binding(
                        get: { config.objectID }, set: { id in model.update(kind) { $0.objectID = id } })) {
                        Text(kind == .ipsview ? "Im WebClient wählen" : "Auf der Startseite wählen").tag(Int?.none)
                        if let id = config.objectID, !entries.contains(where: { $0.id == id }) {
                            Text("ID \(String(id))").tag(Int?.some(id))
                        }
                        ForEach(entries) { Text("\($0.name) (\(String($0.id)))").tag(Int?.some($0.id)) }
                    }
                    LabeledContent(listError ?? (entries.isEmpty ? "Auswahl vom Server" : "\(entries.count) gefunden")) {
                        Button(isLoading ? "Wird geladen …" : "Liste laden") { Task { await loadList() } }
                            .disabled(isLoading || model.target(kind) == nil)
                    }
                    CommitField(title: "ID", prompt: "optional", value: config.objectID.map(String.init) ?? "") { text in
                        model.update(kind) { $0.objectID = Int(text.trimmingCharacters(in: .whitespaces)) }
                    }
                    CommitField(title: "Passwort", prompt: "optional", value: model.password(kind), isSecret: true) {
                        model.setPassword($0, for: kind)
                    }
                } else {
                    Text("View, Anmeldung und Lizenz-E-Mail direkt im IPSView-WebClient einstellen.")
                }
            } header: { Text(kind.title) } footer: { FooterText(passwordHelp) }

            Section {
                CommitField(title: "Eigene Adresse", prompt: "wie unter „Server“", value: config.ownAddress) { text in
                    model.update(kind) { $0.ownAddress = text }
                }
                if !config.ownAddress.isEmpty { AddressHint(text: config.ownAddress) }
                CommitField(title: "Pfad", prompt: kind.defaultPath, value: config.path) { text in
                    model.update(kind) { $0.path = text }
                }
                CommitField(title: "HTTP-Benutzername", prompt: "optional", value: config.httpUser) { text in
                    model.update(kind) { $0.httpUser = text }
                    model.panes[kind]?.reloadIfStarted()
                }
                CommitField(title: "HTTP-Passwort", prompt: "optional", value: model.httpPassword(kind), isSecret: true) {
                    model.setHTTPPassword($0, for: kind)
                }
            } header: { Text("Abweichende Verbindung") } footer: {
                FooterText("Die HTTP-Anmeldung ist nur nötig, wenn ein Reverse Proxy vor Symcon eine eigene Anmeldung verlangt. Alle Passwörter liegen im macOS-Schlüsselbund.")
            }

            Section {
                ConnectionTestRow(kind: kind)
                LabeledContent("Anmeldung und Seitendaten") {
                    Button("Zurücksetzen") { Task { await model.panes[kind]?.clearWebsiteData() } }
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var passwordHelp: String {
        switch kind {
        case .ipsview: "Das Passwort der View aus dem Modul IPSViewConnect. Wähle zuerst eine View, damit die Anmeldung automatisch erfolgt."
        case .tiles: "Das Passwort der Kachel-Visualisierung. Wähle zuerst eine Visualisierung, damit die Anmeldung automatisch erfolgt."
        case .webfront: "Das Passwort des WebFront-Konfigurators. Wähle zuerst eine Visualisierung, damit die Anmeldung automatisch erfolgt."
        }
    }

    private func loadList() async {
        guard let target = model.target(kind) else { return }
        isLoading = true
        listError = nil
        defer { isLoading = false }
        do {
            let (data, status) = try await model.client.send(SymconAPI.listRequest(kind: kind, root: target.root), credential: model.credential(kind))
            if let failure = PaneFailure.http(status: status, kind: kind) { listError = failure.title; return }
            entries = try SymconAPI.parseList(kind: kind, data: data)
            if entries.isEmpty { listError = "Keine Einträge gefunden" }
        } catch let error as SymconAPI.Failure {
            listError = error.message
        } catch {
            listError = PaneFailure.network(code: (error as NSError).code, host: target.root.host() ?? "").title
        }
    }
}

private struct FooterText: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AddressHint: View {
    let text: String
    var body: some View {
        if let url = ServerAddress.normalize(text) {
            if url.absoluteString != text { LabeledContent("Verwendet wird", value: url.absoluteString) }
        } else if !text.isEmpty {
            Label("Diese Adresse ist ungültig.", systemImage: "exclamationmark.triangle").foregroundStyle(.red)
        }
    }
}

private struct ConnectionTestRow: View {
    @Environment(AppModel.self) private var model
    let kind: VisuKind
    @State private var result: (ok: Bool, text: String)?
    @State private var isTesting = false

    var body: some View {
        LabeledContent {
            HStack {
                if isTesting { ProgressView().controlSize(.small) }
                Button("Prüfen") { Task { await test() } }.disabled(isTesting || model.target(kind) == nil)
            }
        } label: {
            Text(kind.title)
            if let result {
                Label(result.text, systemImage: result.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(result.ok ? .green : .orange)
            }
        }
        .onChange(of: model.target(kind)) { result = nil }
    }

    private func test() async {
        guard let target = model.target(kind) else { return }
        isTesting = true
        defer { isTesting = false }
        do {
            let status = try await model.client.status(of: target.probeURL, credential: model.credential(kind))
            let failure = PaneFailure.http(status: status, kind: kind)
            result = (failure == nil, failure?.title ?? "Erreichbar")
        } catch {
            result = (false, PaneFailure.network(code: (error as NSError).code, host: target.root.host() ?? "").title)
        }
    }
}

/// Textfeld, das erst nach kurzer Pause, mit Return oder beim Verlassen übernimmt.
/// So lädt die Visualisierung nicht bei jedem Tastendruck neu.
private struct CommitField: View {
    let title: String
    let prompt: String
    let value: String
    var isSecret = false
    let commit: (String) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if isSecret { SecureField(title, text: $draft, prompt: Text(prompt)) }
            else { TextField(title, text: $draft, prompt: Text(prompt)) }
        }
        .autocorrectionDisabled()
        .focused($focused)
        .onSubmit(save)
        .onAppear { draft = value }
        .onChange(of: value) { if !focused { draft = value } }
        .onChange(of: focused) { if !focused { save() } }
        .onDisappear(perform: save)
        .task(id: draft) {
            guard draft != value else { return }
            try? await Task.sleep(for: .seconds(isSecret ? 4 : 1.2))
            if !Task.isCancelled { save() }
        }
    }

    private func save() { if draft != value { commit(draft) } }
}

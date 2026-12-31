import SwiftUI

struct PhoneSettings: View {
    let model: PhoneModel
    @State private var draft: Profile
    @State private var tab: VisuKind
    @State private var passwords: [VisuKind: String] = [:]
    @State private var error: String?
    @State private var catalog = false
    @Environment(\.dismiss) private var dismiss

    init(model: PhoneModel) {
        self.model = model
        _draft = State(initialValue: model.profile)
        _tab = State(initialValue: model.active)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("192.168.1.10 oder https://…", text: $draft.server)
                        .addressInput()
                        .onChange(of: draft.server) { _, _ in
                            for kind in VisuKind.allCases where draft.panes[kind]?.ownAddress.isEmpty != false {
                                reset(kind)
                            }
                        }
                } header: { Text("Gemeinsamer Server") } footer: {
                    Text("Ohne Protokoll gilt HTTP mit Port 3777. Nutze HTTPS für den Fernzugriff.")
                }
                Section {
                    Picker("Visualisierung", selection: $tab) {
                        ForEach(VisuKind.allCases) { kind in
                            Text(kind == .tiles ? "Kacheln" : kind.title).tag(kind)
                        }
                    }.pickerStyle(.segmented)
                    fields.id(tab)
                }
                Section {
                    Label("Menü öffnen", systemImage: "hand.draw")
                    Text("Wische knapp unter dem oberen Bildschirmrand nach unten. Die Leiste verschwindet nach fünf Sekunden.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Einstellungen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Speichern") { save() } }
            }
            .sheet(isPresented: $catalog) {
                if let target = draft.target(tab) {
                    CatalogView(target: target) { entry in
                        if draft.panes[tab]?.objectID != entry.id { reset(tab) }
                        draft.panes[tab, default: PaneConfig()].objectID = entry.id
                        draft.names[tab] = entry.name
                        catalog = false
                    }
                }
            }
            .alert("Eingaben prüfen", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    @ViewBuilder private var fields: some View {
        let kind = tab
        TextField("Eigene Adresse (optional)", text: Binding(get: {
            draft.panes[kind]?.ownAddress ?? ""
        }, set: { value in
            draft.panes[kind, default: PaneConfig()].ownAddress = value
            reset(kind)
        })).addressInput()
        if kind == .ipsview {
            Toggle("Verbindung in IPSView verwalten", isOn: Binding(
                get: { draft.panes[kind]?.useClientSettings == true },
                set: { draft.panes[kind, default: PaneConfig()].useClientSettings = $0 }))
        }
        if kind != .ipsview || draft.panes[kind]?.useClientSettings != true {
            Button {
                do {
                    try draft.validate()
                    guard draft.target(kind) != nil else { throw SetupProblem("Bitte den Server eintragen.") }
                    catalog = true
                } catch { self.error = error.localizedDescription }
            } label: {
                Label(draft.names[kind] ?? (kind == .ipsview ? "Views suchen" : "Visualisierung suchen"), systemImage: "magnifyingglass")
            }
            HStack {
                Text(kind == .ipsview ? "View-ID" : "Instanz-ID")
                TextField("Optional", text: Binding(get: { draft.panes[kind]?.objectID.map(String.init) ?? "" },
                    set: { input in
                        guard input.isEmpty || (Int(input) ?? 0) > 0 else { return }
                        draft.panes[kind, default: PaneConfig()].objectID = Int(input)
                        reset(kind)
                    })).multilineTextAlignment(.trailing)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
            }
            if kind == .ipsview {
                Picker("Authentifizierung", selection: Binding(
                    get: { draft.panes[kind]?.ipsAuth ?? 1 },
                    set: { draft.panes[kind, default: PaneConfig()].ipsAuth = $0; passwords[kind] = nil })) {
                    Text("RemoteAccess").tag(0)
                    Text("ViewConnect").tag(1)
                    Text("Benutzername und Kennwort").tag(2)
                }
                if (draft.panes[kind]?.ipsAuth ?? 1) != 1 {
                    TextField("Benutzername", text: Binding(
                        get: { draft.panes[kind]?.ipsUser ?? "" },
                        set: { draft.panes[kind, default: PaneConfig()].ipsUser = $0; passwords[kind] = nil }))
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            }
            let stored = model.hasPassword(kind) && draft.credentialTarget(kind) == model.profile.credentialTarget(kind)
            SecureField(stored && passwords[kind] == nil ? "Passwort gespeichert" : "Visu-Passwort", text: Binding(
                get: { passwords[kind] ?? "" }, set: { passwords[kind] = $0.isEmpty ? nil : $0 }))
            if stored {
                Button(passwords[kind] == "" ? "Löschen widerrufen" : "Gespeichertes Passwort löschen", role: .destructive) {
                    passwords[kind] = passwords[kind] == "" ? nil : ""
                }
            }
        } else {
            Text("Der WebClient behält das Passwort nur für diese Sitzung. Für automatische Anmeldung diese Option ausschalten.")
        }
        Group {
            Picker("Anzeigebreite", selection: Binding(get: { draft.widths[kind] ?? 0 }, set: { draft.widths[kind] = $0 })) {
                Text("Automatisch").tag(0)
                Text("768 px").tag(768)
                Text("1024 px").tag(1024)
                Text("HD · 1280").tag(1280)
                Text("Full HD · 1920").tag(1920)
                Text("QHD · 2560").tag(2560)
                Text("UHD · 3840").tag(3840)
            }
        }
    }

    private func reset(_ kind: VisuKind) {
        passwords[kind] = nil
        draft.names[kind] = nil
    }
    private func save() {
        do {
            try model.save(draft, kind: tab, replacements: passwords)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

private extension View {
    func addressInput() -> some View {
        #if os(iOS)
        self.keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
        #else
        self
        #endif
    }
}

struct CatalogView: View {
    let target: PaneTarget
    let choose: (VisuEntry) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var entries: [VisuEntry] = []
    @State private var query = ""
    @State private var loading = true
    @State private var message = ""
    @State private var attempt = 0

    var body: some View {
        NavigationStack {
            List(entries.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || String($0.id).contains(query) }) { entry in
                Button { choose(entry) } label: {
                    HStack { Text(entry.name); Spacer(); Text(String(entry.id)).foregroundStyle(.secondary) }
                }
            }
            .overlay {
                if loading { ProgressView("Liste wird geladen …") }
                else if entries.isEmpty {
                    VStack(spacing: 14) {
                        Text(message).multilineTextAlignment(.center)
                        Button("Erneut versuchen") { attempt += 1 }
                    }.padding()
                }
            }
            .navigationTitle(target.kind.title)
            .searchable(text: $query, prompt: "Name oder ID")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } } }
            .task(id: attempt) {
                loading = true
                defer { loading = false }
                do {
                    let request = SymconAPI.listRequest(kind: target.kind, root: target.root)
                    let (data, response) = try await URLSession.shared.data(for: request)
                    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                        throw SetupProblem("Server meldet HTTP \(http.statusCode). Bitte Adresse und Zugriff prüfen.")
                    }
                    entries = try SymconAPI.parseList(kind: target.kind, data: data)
                    message = "Keine Einträge gefunden. Freigabe am Server prüfen oder ID manuell eintragen."
                } catch let failure as SymconAPI.Failure { message = failure.message }
                catch { message = error.localizedDescription }
            }
        }
    }
}

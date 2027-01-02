import SwiftUI
import VisuKit
import WebKit

struct ContentView: View {
    @Environment(AppModel.self) private var model

    @State private var splash = true

    var body: some View {
        ZStack {
            SplitPanes()
            if splash {
                GeometryReader { area in
                    ZStack {
                        RadialGradient(colors: [Color(red: 0.075, green: 0.184, blue: 0.302),
                                                Color(red: 0.031, green: 0.078, blue: 0.141)],
                                       center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0,
                                       endRadius: max(area.size.width, area.size.height) * 0.65)
                            .ignoresSafeArea()
                        Image("Splash").resizable().scaledToFit()
                            .frame(width: min(320, area.size.width), height: min(346, area.size.height))
                            .accessibilityLabel("SymconVisuDuo, powered by Bluebird Group, © Matthias Vogel")
                    }
                }
                .transition(.opacity)
            }
        }
            .task {
                try? await Task.sleep(for: .seconds(1))
                withAnimation(.easeOut(duration: 0.2)) { splash = false }
            }
            .toolbar { toolbar }
            .windowToolbarFullScreenVisibility(.onHover)
            .navigationTitle(model.layout.visible.map(\.title).joined(separator: " + "))
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Picker("Visualisierung", selection: Binding(get: { model.layout.active }, set: { model.layout.select($0) })) {
                ForEach(VisuKind.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Visualisierung wählen (⌘1, ⌘2, ⌘3)")
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Section("Nebeneinander anzeigen") {
                    splitChoice([.ipsview, .tiles])
                    splitChoice([.webfront, .tiles])
                    splitChoice([.ipsview, .webfront])
                    splitChoice(VisuKind.allCases)
                }
                Section {
                    Toggle("Übereinander anordnen", isOn: Binding(get: { model.layout.isStacked }, set: { model.layout.isStacked = $0 }))
                    Button("Gleich groß") { model.layout.evenOut() }
                }
                .disabled(!model.layout.isSplit)
            } label: {
                Label("Geteilte Ansicht", systemImage: model.layout.isSplit
                    ? (model.layout.isStacked ? "rectangle.split.1x2.fill" : "rectangle.split.2x1.fill")
                    : "rectangle.split.2x1")
            } primaryAction: {
                model.layout.toggleSplit()
            }
            .help("Geteilte Ansicht ein- oder ausschalten (⌘D)")

            Button { model.reloadAll() } label: { Label("Neu verbinden", systemImage: "arrow.clockwise") }
                .help("Sichtbare Visualisierungen neu verbinden (⇧⌘R)")

            SettingsLink { Label("Einstellungen", systemImage: "gearshape") }
                .help("Einstellungen (⌘,)")
        }
    }

    private func splitChoice(_ kinds: [VisuKind]) -> some View {
        Toggle(kinds == VisuKind.allCases ? "Alle drei" : kinds.map(\.title).joined(separator: " + "),
               isOn: Binding(get: { model.layout.isSplit && Set(model.layout.visible) == Set(kinds) }, set: { _ in model.layout.show(kinds) }))
    }
}

/// Ein bis drei Bereiche mit verschiebbaren Trennlinien.
struct SplitPanes: View {
    @Environment(AppModel.self) private var model
    @State private var dragStart: [Double]?
    private let gap: CGFloat = 9

    var body: some View {
        GeometryReader { geo in
            let layout = model.layout
            let stacked = layout.isStacked
            let count = layout.visible.count
            let length = (stacked ? geo.size.height : geo.size.width) - gap * CGFloat(count - 1)
            let sizes = layout.shares.map { max(0, length * $0) }

            ZStack(alignment: .topLeading) {
                ForEach(Array(layout.visible.enumerated()), id: \.element) { index, kind in
                    let start = sizes[..<index].reduce(0, +) + gap * CGFloat(index)
                    PaneView(pane: model.panes[kind]!)
                        .frame(width: stacked ? geo.size.width : sizes[index], height: stacked ? sizes[index] : geo.size.height)
                        .offset(x: stacked ? 0 : start, y: stacked ? start : 0)
                }
                ForEach(0..<max(count - 1, 0), id: \.self) { index in
                    let start = sizes[...index].reduce(0, +) + gap * CGFloat(index)
                    divider(index, stacked: stacked, length: length)
                        .frame(width: stacked ? geo.size.width : gap, height: stacked ? gap : geo.size.height)
                        .offset(x: stacked ? 0 : start, y: stacked ? start : 0)
                }
            }
        }
        .coordinateSpace(.named("split"))
    }

    private func divider(_ index: Int, stacked: Bool, length: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(.background)
            Capsule().fill(.tertiary).frame(width: stacked ? 36 : 4, height: stacked ? 4 : 36)
        }
        .contentShape(.rect)
        .pointerStyle(stacked ? .rowResize : .columnResize)
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .named("split"))
                .onChanged { drag in
                    let start = dragStart ?? model.layout.shares
                    dragStart = start
                    let delta = (stacked ? drag.translation.height : drag.translation.width) / max(length, 1)
                    model.layout.moveDivider(after: index, by: delta, from: start)
                }
                .onEnded { _ in dragStart = nil }
        )
        .onTapGesture(count: 2) { model.layout.evenOut() }
        .help("Ziehen ändert die Größe, Doppelklick teilt gleichmäßig")
        .accessibilityElement()
        .accessibilityLabel("Trennlinie")
        .accessibilityAdjustableAction { direction in
            model.layout.moveDivider(after: index, by: direction == .increment ? 0.05 : -0.05, from: model.layout.shares)
        }
    }
}

struct PaneView: View {
    @Environment(AppModel.self) private var model
    let pane: PaneController

    var body: some View {
        VStack(spacing: 0) {
            if model.layout.isSplit { header }
            ZStack(alignment: .top) {
                WebContainer(webView: pane.webView)
                    .opacity(showsWeb ? 1 : 0)
                    .accessibilityHidden(!showsWeb)
                overlay
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.background)
        .clipped()
    }

    private var showsWeb: Bool { pane.state == .ready || pane.state == .interrupted }

    private var header: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(VisuKind.allCases) { kind in
                    Toggle(isOn: Binding(get: { kind == pane.kind }, set: { _ in model.layout.replace(pane.kind, with: kind) })) {
                        Label(kind.title, systemImage: kind.symbol)
                    }
                }
            } label: {
                Label(pane.kind.title, systemImage: pane.kind.symbol)
                    .fontWeight(isActive ? .semibold : .regular)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Andere Visualisierung in diesem Bereich anzeigen")
            .labelStyle(.titleAndIcon)
            .opacity(isActive ? 1 : 0.6)
            Spacer(minLength: 0)
            Button { pane.reload() } label: { Label("Neu verbinden", systemImage: "arrow.clockwise") }
                .help("\(pane.kind.title) neu verbinden")
            Button { model.layout.close(pane.kind) } label: { Label("Schließen", systemImage: "xmark") }
                .help("Diesen Bereich schließen")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .overlay(alignment: .bottom) { Divider() }
        .contentShape(.rect)
        .onTapGesture { model.layout.select(pane.kind) }
    }

    private var isActive: Bool { model.layout.active == pane.kind }

    @ViewBuilder private var overlay: some View {
        switch pane.state {
        case .ready:
            EmptyView()
        case .loading:
            ProgressView("\(pane.kind.title) wird geladen …")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .interrupted:
            HStack(spacing: 12) {
                Label("Verbindung unterbrochen. Es wird automatisch neu verbunden.", systemImage: "wifi.exclamationmark")
                Button("Jetzt verbinden") { pane.reload() }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: .rect(cornerRadius: 12))
            .padding(12)
        case .unconfigured:
            ContentUnavailableView {
                Label("Noch nicht eingerichtet", systemImage: pane.kind.symbol)
            } description: {
                Text("Trage die Adresse deines Symcon-Servers ein, zum Beispiel 192.168.1.10.")
            } actions: {
                SettingsLink { Text("Server einrichten") }
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let failure):
            ContentUnavailableView {
                Label(failure.title, systemImage: failure.isCertificateProblem ? "lock.trianglebadge.exclamationmark" : "wifi.exclamationmark")
            } description: {
                VStack(spacing: 8) {
                    Text(failure.message)
                    if failure.retries { Text("Es wird automatisch weiter versucht.").foregroundStyle(.tertiary) }
                    if failure.isCertificateProblem, let print = pane.certificateFingerprint {
                        Text("SHA-256: \(print)").font(.caption.monospaced()).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: 420)
            } actions: {
                ViewThatFits(in: .horizontal) {
                    HStack { failureActions(failure) }
                    VStack { failureActions(failure) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private func failureActions(_ failure: PaneFailure) -> some View {
        Group {
            if failure.isCertificateProblem && pane.certificateFingerprint != nil {
                Button("Zertifikat vertrauen") { pane.trustCertificate() }
            }
            Button("Erneut verbinden") { pane.reload() }
            SettingsLink { Text("Einstellungen …") }
            if pane.kind == .ipsview && model.ipsViewAppURL != nil {
                Button("IPSView-App öffnen") { model.openIPSViewApp() }
            }
        }
        .fixedSize()
    }
}

/// Zeigt die dauerhaft lebende Web-Ansicht. Beim Wechsel von Tab oder Teilung
/// wandert sie nur um und lädt nicht neu.
struct WebContainer: NSViewRepresentable {
    let webView: WKWebView

    final class Host: NSView {
        override func layout() {
            super.layout()
            subviews.first?.frame = bounds
        }
    }

    func makeNSView(context: Context) -> Host { Host() }

    func updateNSView(_ host: Host, context: Context) {
        guard webView.superview !== host else { return }
        webView.removeFromSuperview()
        webView.autoresizingMask = [.width, .height]
        webView.frame = host.bounds
        host.addSubview(webView)
    }
}

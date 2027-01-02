import SwiftUI
import WebKit

@main struct SymconPhone: App {
    var body: some Scene {
        WindowGroup { PhoneHome() }
    }
}

#if os(iOS)
private final class ViewZoom: UIScrollView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    // Keep WebKit's viewport and transform fixed during rapid pinch updates.
    private let canvas = UIView()
    let browser: WKWebView
    private var lastSize = CGSize.zero

    init(_ web: WKWebView) {
        browser = web
        super.init(frame: .zero)
        delegate = self
        contentInsetAdjustmentBehavior = .never
        maximumZoomScale = 5
        bouncesZoom = false
        panGestureRecognizer.minimumNumberOfTouches = 2
        pinchGestureRecognizer?.isEnabled = false
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(magnify(_:)))
        pinch.delegate = self
        addGestureRecognizer(pinch)
        browser.scrollView.pinchGestureRecognizer?.isEnabled = false
        browser.scrollView.panGestureRecognizer.maximumNumberOfTouches = 1
        addSubview(canvas)
        canvas.addSubview(web)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    @objc private func magnify(_ pinch: UIPinchGestureRecognizer) {
        guard pinch.state == .changed else { return }
        let point = pinch.location(in: self)
        let old = zoomScale
        let offset = contentOffset
        setZoomScale(min(maximumZoomScale, max(1, old * pinch.scale)), animated: false)
        pinch.scale = 1
        let delta = zoomScale / old - 1
        contentOffset = CGPoint(
            x: max(0, min(contentSize.width - bounds.width, offset.x + point.x * delta)),
            y: max(0, min(contentSize.height - bounds.height, offset.y + point.y * delta)))
    }

    required init?(coder: NSCoder) { nil }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { canvas }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != lastSize, bounds.width > 0, bounds.height > 0 else { return }
        lastSize = bounds.size
        setZoomScale(1, animated: false)
        canvas.transform = .identity
        canvas.frame = CGRect(origin: .zero, size: lastSize)
        browser.frame = canvas.bounds
        contentSize = lastSize
        contentOffset = .zero
    }
}

struct BrowserSurface: UIViewRepresentable {
    let zoomable: Bool
    let web: WKWebView
    func makeUIView(context: Context) -> UIView {
        web.scrollView.contentInsetAdjustmentBehavior = .never
        if zoomable { return ViewZoom(web) }
        return web
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
#else
struct BrowserSurface: NSViewRepresentable {
    let zoomable: Bool
    let web: WKWebView
    func makeNSView(context: Context) -> WKWebView { web }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#endif

struct PhoneHome: View {
    @State private var model = PhoneModel()
    @State private var splash = true
    @State private var controls = false
    @State private var settings = false
    @State private var hideTask: Task<Void, Never>?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.scenePhase) private var phase
    @AppStorage("swipeIntroduced") private var introduced = false
    private let navy = Color(red: 0.045, green: 0.095, blue: 0.16)

    var body: some View {
        ZStack {
            navy.ignoresSafeArea()
            page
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
            if !splash {
                if controls {
                    Color.black.opacity(0.12).ignoresSafeArea().onTapGesture { reveal(false) }
                    VStack { bar; Spacer() }.padding(.horizontal, 8).padding(.top, 4)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { drag in
            if !splash && drag.startLocation.y < 85 && drag.translation.height > 42 &&
                abs(drag.translation.width) < drag.translation.height * 0.65 { reveal(true) }
        })
        .accessibilityAction(named: Text("Menü öffnen")) { reveal(true) }
        #if os(iOS)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        #endif
        .sheet(isPresented: $settings) {
            PhoneSettings(model: model)
        }
        .onChange(of: phase) { _, next in
            if next == .active, let current = model.pages[model.active], current.errorText != nil { current.load() }
        }
        .task {
            await model.start()
            #if DEBUG && targetEnvironment(simulator)
            let hold = ProcessInfo.processInfo.arguments.contains("--fresh-ui-test") ? 4.0 : 1.0
            #else
            let hold = 1.0
            #endif
            try? await Task.sleep(for: .seconds(hold))
            withAnimation(.easeOut(duration: 0.2)) { splash = false }
            if model.profile.target(model.active) == nil { settings = true }
            else if !introduced || voiceOver { reveal(true); introduced = true }
        }
    }

    @ViewBuilder private var page: some View {
        if let page = model.pages[model.active] {
            ZStack {
                GeometryReader { area in
                    // Size the IPSView canvas before Flutter lays out its controls.
                    // SwiftUI applies the same transform to drawing and touch input.
                    let available = max(1, area.size.width)
                    let requested = model.profile.widths[model.active] ?? 0
                    let canvas = model.active == .ipsview
                        ? (requested > 0 ? CGFloat(requested) : max(available, 1280))
                        : available
                    let scale = available / canvas
                    // A tall viewport makes the IPSView WebClient crop wide floor plans.
                    let height = area.size.height / scale
                    let fit = model.active == .ipsview && requested == 0
                    let canvasHeight = fit ? min(height, canvas * 0.75) : height
                    BrowserSurface(zoomable: model.active == .ipsview, web: page.web)
                        .id(ObjectIdentifier(page))
                        .frame(width: canvas, height: canvasHeight)
                        .scaleEffect(scale, anchor: .topLeading)
                        .offset(y: max(0, (area.size.height - canvasHeight * scale) / 2))
                }
                .clipped()
                .padding(.top, 6)
                if let error = page.errorText {
                    navy.ignoresSafeArea()
                    VStack(spacing: 18) {
                        Image(systemName: "wifi.exclamationmark").font(.largeTitle)
                        Text(error).multilineTextAlignment(.center)
                        Button("Neu verbinden") { page.load() }.buttonStyle(.borderedProminent)
                        Button("Einstellungen") { settings = true }
                    }.padding(28).foregroundStyle(.white)
                } else if page.loading {
                    if model.active == .ipsview { navy }
                    ProgressView().padding().background(.regularMaterial, in: Circle()).allowsHitTesting(false)
                }
            }
        } else {
            VStack(spacing: 16) {
                Image(systemName: model.active.symbol).font(.largeTitle)
                Text(model.active.title).font(.title2.bold())
                Button("Server einrichten") { settings = true }.buttonStyle(.borderedProminent)
            }.foregroundStyle(.white)
        }
    }

    private var bar: some View {
        HStack(spacing: 2) {
            ForEach(VisuKind.allCases) { tab in
                Button {
                    model.show(tab)
                    reveal(false)
                    if model.profile.target(tab) == nil || (tab == .ipsview && model.profile.target(tab)?.useClientSettings != true && model.profile.panes[tab]?.objectID == nil) {
                        settings = true
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                        Text(tab == .tiles ? "Kacheln" : tab.title).font(.caption2.weight(.medium))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }.frame(maxWidth: .infinity, minHeight: 50)
                        .background(tab == model.active ? Color.blue : .clear, in: RoundedRectangle(cornerRadius: 13))
                }.accessibilityLabel(tab.title)
            }
            Divider().frame(height: 32)
            Button { model.pages[model.active]?.load(); reveal(false) } label: {
                Image(systemName: "arrow.clockwise").frame(width: 44, height: 48)
            }.accessibilityLabel("Neu laden")
            Button { reveal(false); settings = true } label: {
                Image(systemName: "gearshape").frame(width: 44, height: 48)
            }.accessibilityLabel("Einstellungen")
        }.buttonStyle(.plain).foregroundStyle(.white).padding(5)
            .frame(maxWidth: 530).background(navy.opacity(0.97), in: RoundedRectangle(cornerRadius: 18))
            .shadow(radius: 8, y: 3)
    }

    private func reveal(_ visible: Bool) {
        hideTask?.cancel()
        withAnimation(.easeInOut(duration: 0.18)) { controls = visible }
        if visible && !voiceOver {
            hideTask = Task {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                withAnimation { controls = false }
            }
        }
    }
}

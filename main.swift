// Shooting Monitor: shows a mirrored iPhone screen (AirPlay to Mac) in landscape, full screen.
// It reads only the AirPlay window. Nothing is recorded, saved or sent anywhere.
import AppKit
import SwiftUI
import ScreenCaptureKit
import Carbon.HIToolbox
import os

let log = Logger(subsystem: "com.mazenmotion.shooting-monitor", category: "state")
let prefs = UserDefaults.standard

// MARK: - Language

enum Lang: String { case en, ar }
var lang: Lang = prefs.string(forKey: "lang").flatMap(Lang.init)
    ?? (Locale.preferredLanguages.first?.hasPrefix("ar") == true ? .ar : .en)
func t(_ en: String, _ ar: String) -> String { lang == .ar ? ar : en }

// MARK: - Geometry

/// Portrait width ÷ height: Face ID iPhones, then Home button iPhones.
let phoneAspects: [CGFloat] = [1290.0 / 2796.0, 750.0 / 1334.0]

/// The part of the AirPlay window (top-left origin) that holds the phone picture.
/// `upright` means the phone already sends landscape, so no rotation is needed.
func phoneRect(window z: CGSize, fullScreen: Bool) -> (rect: CGRect, upright: Bool) {
    if fullScreen {   // the picture is centered between black bars
        let w = min(z.width, z.height * phoneAspects[0])
        return (CGRect(x: (z.width - w) / 2, y: 0, width: w, height: z.height), false)
    }
    let upright = z.width > z.height
    let ratio = min(z.width, z.height) / max(z.width, z.height)
    let aspect = phoneAspects.min { abs($0 - ratio) < abs($1 - ratio) }!
    // Anything taller than the picture is window chrome at the top.
    let h = min(z.height, upright ? z.width * aspect : z.width / aspect)
    return (CGRect(x: 0, y: z.height - h, width: z.width, height: h), upright)
}

/// A wide landscape window is not full screen: the height has to match too.
func fillsScreen(_ w: CGSize, _ screen: CGSize) -> Bool { w.width >= screen.width - 2 && w.height > screen.height * 0.9 }

// MARK: - Views

final class RotatedView: NSView {
    let video = CALayer()
    var bar: NSView?
    var srcAspect = phoneAspects[0] { didSet { place() } }
    var upright = false { didSet { place() } }
    var left = true { didSet { place() } }
    var mirror = false { didSet { place() } }
    private var hideBar: Timer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer!.backgroundColor = .black
        video.contentsGravity = .resize
        layer!.addSublayer(video)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
        place()
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); place() }
    override func mouseMoved(with event: NSEvent) { showBar() }

    /// Show the buttons, then clear them off the picture after 3 seconds without mouse movement.
    func showBar() {
        bar?.isHidden = false
        hideBar?.invalidate()
        hideBar = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in self?.bar?.isHidden = true }
    }

    func place() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        // Size before rotation. Once rotated, h becomes the width on screen.
        let h = upright ? min(bounds.height, bounds.width / srcAspect) : min(bounds.width, bounds.height / srcAspect)
        video.bounds = CGRect(x: 0, y: 0, width: h * srcAspect, height: h)
        video.position = CGPoint(x: bounds.midX, y: bounds.midY)
        // When the phone already sends landscape, "flip" turns it upside down instead.
        let angle: CGFloat = upright ? (left ? 0 : .pi) : (left ? .pi / 2 : -.pi / 2)
        let r = CGAffineTransform(rotationAngle: angle)
        video.setAffineTransform(mirror ? r.concatenating(CGAffineTransform(scaleX: -1, y: 1)) : r)
        CATransaction.commit()
    }
}

final class KeyPanel: NSPanel {
    var onKey: ((String) -> Void)?
    override var canBecomeKey: Bool { true }
    override func keyDown(with e: NSEvent) {
        switch Int(e.keyCode) {   // key codes, so it also works on an Arabic keyboard layout
        case kVK_Escape: onKey?("esc")
        case kVK_ANSI_F: onKey?("f")
        case kVK_ANSI_M: onKey?("m")
        default: break
        }
    }
}

/// Lets the first click on a button work even when the panel is not the active window.
final class ClickThroughHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - App

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, SCStreamOutput, SCStreamDelegate {
    var home: NSWindow!, panel: KeyPanel!, view: RotatedView!, item: NSStatusItem!
    var stream: SCStream?, showing = false, starting = false, autoShown = false, lost = false, relaunching = false
    var wanted = false   // the person expects the picture: true from the first frame until they hide it or the iPhone leaves
    var retries = 0, startedAt = Date.distantPast
    var current: (id: CGWindowID, frame: CGRect)?, missing = 0
    var problem: String?, lastState = "", shownPhase: Phase?
    var tourPage: Int? = prefs.bool(forKey: "toured") ? nil : 0   // nil: no tour on screen
    var awake: NSObjectProtocol?
    var hotkeys: [EventHotKeyRef?] = []

    func applicationDidFinishLaunching(_ n: Notification) {
        buildWindows()
        buildUI()
        drawTour(); updateHome()
        home.center(); home.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
        installHotkeys()
        tick()
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { openHome(); return true }

    func buildWindows() {
        home = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 400), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        home.isReleasedWhenClosed = false; home.delegate = self
        panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .screenSaver; panel.hidesOnDeactivate = false; panel.backgroundColor = .black
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.onKey = { [weak self] k in
            switch k { case "esc": self?.hide(); case "f": self?.flip(); default: self?.mirror() }
        }
        view = RotatedView(frame: NSRect(x: 0, y: 0, width: 1280, height: 800))
        view.left = prefs.object(forKey: "left") as? Bool ?? true
        view.mirror = prefs.bool(forKey: "mirror")
        panel.contentView = view
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "iphone.landscape", accessibilityDescription: "Shooting Monitor")
    }

    /// The buttons and the menu. Runs again when the language changes.
    func buildUI() {
        home.title = t("Shooting Monitor", "مراقب التصوير")
        view.bar?.removeFromSuperview()
        let bar = ClickThroughHost(rootView: BarView(flip: { [weak self] in self?.flip() }, mirror: { [weak self] in self?.mirror() }, hide: { [weak self] in self?.hide() }))
        bar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar); view.bar = bar
        NSLayoutConstraint.activate([bar.centerXAnchor.constraint(equalTo: view.centerXAnchor), bar.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20)])

        let menu = NSMenu()
        menu.userInterfaceLayoutDirection = lang == .ar ? .rightToLeft : .leftToRight
        for (title, action) in [(t("Show or hide", "إظهار أو إخفاء"), #selector(toggle)), (t("Flip", "قلب الصورة"), #selector(flip)), (t("Mirror", "مراية"), #selector(mirror)),
                                (t("Open window", "افتح الشباك"), #selector(openHome)), (t("How it works", "إزاي تستعمله"), #selector(startTour)), (t("العربية", "English"), #selector(switchLanguage)), (t("Quit", "خروج"), #selector(quit))] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        item.menu = menu
    }

    /// Redraws the window only when something changed.
    func updateHome() {
        guard tourPage == nil else { return }
        let p: Phase = !CGPreflightScreenCaptureAccess() ? .permission : lost ? .lost : airplay() == nil ? .connect : problem.map(Phase.failed) ?? .ready
        if p != shownPhase {
            shownPhase = p
            present(HomeView(phase: p, macName: macName, allow: { [weak self] in self?.openPermission() }, reopen: { [weak self] in self?.relaunch() },
                             show: { [weak self] in self?.show() }, tour: { [weak self] in self?.startTour() }, setLang: { [weak self] in self?.switchLanguage() }))
        }
    }
    func drawTour() {
        guard let page = tourPage else { return }
        present(TourView(page: page, macName: macName, go: { [weak self] in self?.tourPage = $0; self?.drawTour() },
                         done: { [weak self] in self?.endTour() }, setLang: { [weak self] in self?.switchLanguage() }))
    }
    @objc func startTour() { stop(); tourPage = 1; drawTour(); openHome() }   // the picture returns after the tour
    func windowWillClose(_ n: Notification) { if tourPage != nil { endTour() } }   // closing the window skips the tour
    func endTour() { prefs.set(true, forKey: "toured"); tourPage = nil; shownPhase = nil; updateHome() }
    let macName = Host.current().localizedName ?? "Mac"

    func present<V: View>(_ v: V) {
        let host = NSHostingView(rootView: v), top = home.frame.maxY
        home.contentView = host; home.setContentSize(host.fittingSize)
        home.setFrameTopLeftPoint(NSPoint(x: home.frame.minX, y: top))   // the title bar stays where it is
    }

    // MARK: AirPlay window

    /// The largest AirPlay window on screen. Frames use a top-left origin.
    func airplay() -> (id: CGWindowID, frame: CGRect)? {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { w -> (id: CGWindowID, frame: CGRect)? in
            guard let pid = w[kCGWindowOwnerPID as String] as? pid_t,   // Apple's own AirPlay app, not just any app with that name
                  NSRunningApplication(processIdentifier: pid)?.bundleIdentifier?.lowercased().hasPrefix("com.apple.airplay") == true,
                  let d = w[kCGWindowBounds as String] as? NSDictionary, let f = CGRect(dictionaryRepresentation: d),
                  let n = w[kCGWindowNumber as String] as? CGWindowID, f.width > 200, f.height > 200 else { return nil }
            return (n, f)
        }.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }

    /// The display the AirPlay window is on, so a second display works too.
    func screen(for frame: CGRect) -> NSScreen {
        let top = NSScreen.screens[0].frame.maxY   // AppKit uses a bottom-left origin
        let c = NSPoint(x: frame.midX, y: top - frame.midY)
        return NSScreen.screens.first { $0.frame.contains(c) } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    func tick() {
        let allowed = CGPreflightScreenCaptureAccess(), now = airplay()
        let state = "perm=\(allowed) airplay=\(now.map { "\($0.frame)" } ?? "none") showing=\(showing)"
        if state != lastState { lastState = state; log.notice("\(state, privacy: .public)") }
        defer { updateHome() }
        guard allowed else { return }
        if let n = now {
            lost = false; missing = 0
            if showing {
                if n.id != current?.id || n.frame.size != current?.frame.size { stop(); show() }
            } else if tourPage == nil, wanted || !autoShown {   // the tour finishes first
                autoShown = true; show()
            }
        } else if wanted {
            missing += 1
            if missing > 3 { connectionLost() }
        } else { autoShown = false }
    }

    /// The iPhone went away while its picture was in use.
    func connectionLost() {
        stop(); wanted = false; autoShown = false; retries = 0; missing = 0; lost = true
        if tourPage != nil { endTour() }
        NSSound.beep(); updateHome(); home.orderFrontRegardless()
    }

    // MARK: Actions

    @objc func openPermission() {
        CGRequestScreenCaptureAccess()   // also adds the app to the list in System Settings
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }
    @objc func relaunch() {
        guard !relaunching else { return }
        relaunching = true
        let c = NSWorkspace.OpenConfiguration(); c.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: c) { _, e in
            DispatchQueue.main.async { if e == nil { NSApp.terminate(nil) } else { self.relaunching = false } }
        }
    }
    @objc func switchLanguage() { lang = lang == .ar ? .en : .ar; prefs.set(lang.rawValue, forKey: "lang"); problem = nil; buildUI(); if showing { view.showBar() }; shownPhase = nil; drawTour(); updateHome() }
    @objc func flip() { view.left.toggle(); prefs.set(view.left, forKey: "left") }
    @objc func mirror() { view.mirror.toggle(); prefs.set(view.mirror, forKey: "mirror") }
    @objc func toggle() {
        if showing { hide(); return }
        if tourPage != nil { endTour() }
        retries = 0; show()
    }
    @objc func openHome() { NSApp.activate(ignoringOtherApps: true); home.makeKeyAndOrderFront(nil) }
    @objc func quit() { NSApp.terminate(nil) }

    func show() {
        guard !showing, !starting else { return }
        starting = true; problem = nil
        Task { @MainActor in
            defer { starting = false; updateHome() }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                guard let n = airplay() else { if !wanted { openHome() }; return }
                guard let win = content.windows.first(where: { $0.windowID == n.id }) else {
                    failed(t("the AirPlay window is not ready yet.", "شباك AirPlay لسه مش جاهز.")); return
                }
                let display = screen(for: n.frame), k = display.backingScaleFactor
                let q = phoneRect(window: n.frame.size, fullScreen: fillsScreen(n.frame.size, display.frame.size))
                let cfg = SCStreamConfiguration()
                cfg.sourceRect = q.rect; cfg.ignoreShadowsSingleWindow = true
                cfg.width = Int(q.rect.width * k); cfg.height = Int(q.rect.height * k)
                cfg.minimumFrameInterval = CMTime(value: 1, timescale: 60)
                cfg.pixelFormat = kCVPixelFormatType_32BGRA; cfg.showsCursor = false; cfg.queueDepth = 4
                let s = SCStream(filter: SCContentFilter(desktopIndependentWindow: win), configuration: cfg, delegate: self)
                try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: .main)
                try await s.startCapture()
                if tourPage != nil { wanted = true; try? await s.stopCapture(); return }   // the tour opened meanwhile
                stream = s; showing = true; wanted = true; autoShown = true; startedAt = Date(); current = n; missing = 0
                view.srcAspect = q.rect.width / q.rect.height; view.upright = q.upright
                awake = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated], reason: "Showing the iPhone")
                panel.setFrame(display.frame, display: true); panel.orderFrontRegardless(); panel.makeKey(); view.showBar()
            } catch {
                log.error("start failed: \(String(describing: error), privacy: .public)")
                failed(error.localizedDescription, retry: (error as? SCStreamError)?.code != .userDeclined)
            }
        }
    }

    /// Up to 3 new tries, one per tick(). Then it stops and says why. If the iPhone left, tick() reports that instead.
    func failed(_ why: String, retry: Bool = true) {
        retries += 1
        wanted = retry && retries <= 3
        if !wanted { retries = 0; autoShown = true; problem = why; updateHome(); home.orderFrontRegardless() }
    }

    /// The person hides the picture.
    func hide() { wanted = false; retries = 0; stop() }
    func stop() {
        panel.orderOut(nil); showing = false; view.video.contents = nil
        if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
        let s = stream; stream = nil
        Task { try? await s?.stopCapture() }
    }

    func stream(_ s: SCStream, didStopWithError e: Error) {
        DispatchQueue.main.async {
            guard s === self.stream else { return }
            log.error("stream stopped: \(String(describing: e), privacy: .public)")
            self.stop()
            if (e as? SCStreamError)?.code == .userStopped { self.hide(); return }   // stopped from the macOS menu bar
            if Date().timeIntervalSince(self.startedAt) > 10 { self.retries = 0 }
            self.failed(e.localizedDescription)
        }
    }
    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of type: SCStreamOutputType) {
        guard s === stream, let p = b.imageBuffer, let io = CVPixelBufferGetIOSurface(p)?.takeUnretainedValue() else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); view.video.contents = io; CATransaction.commit()
    }

    // MARK: Global shortcuts (Carbon hotkeys need no Accessibility permission)

    func installHotkeys() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, ev, ctx in
            var id = EventHotKeyID()
            GetEventParameter(ev, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let a = Unmanaged<App>.fromOpaque(ctx!).takeUnretainedValue()
            switch id.id { case 1: a.toggle(); case 2: a.flip(); default: a.quit() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        for (i, k) in [kVK_ANSI_R, kVK_ANSI_F, kVK_ANSI_Q].enumerated() {
            var r: EventHotKeyRef?
            RegisterEventHotKey(UInt32(k), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x4D4F4E54, id: UInt32(i + 1)), GetApplicationEventTarget(), 0, &r)
            hotkeys.append(r)
        }
    }
}

// MARK: - Checks that need no permission and change no settings (see test.sh)

func savePNG(_ rep: NSBitmapImageRep, _ path: String) { try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)) }

let args = CommandLine.arguments
if args.count >= 4, args[1] == "--rotate" {   // --rotate in.png out.png [right] [mirror]
    guard let img = NSImage(contentsOfFile: args[2])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { print("cannot read \(args[2])"); exit(1) }
    let v = RotatedView(frame: NSRect(x: 0, y: 0, width: 1512, height: 982))
    v.left = !args.contains("right"); v.mirror = args.contains("mirror"); v.video.contents = img
    let c = CGContext(data: nil, width: 1512, height: 982, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    v.layer!.render(in: c)
    savePNG(NSBitmapImageRep(cgImage: c.makeImage()!), args[3]); exit(0)
}
if args.count == 2, args[1] == "--check" {
    func check(_ w: CGFloat, _ h: CGFloat, _ want: CGRect, upright: Bool = false) {
        let g = phoneRect(window: CGSize(width: w, height: h), fullScreen: fillsScreen(CGSize(width: w, height: h), CGSize(width: 1512, height: 982))), r = g.rect
        let ok = g.upright == upright && max(abs(r.minX - want.minX), abs(r.minY - want.minY), abs(r.width - want.width), abs(r.height - want.height)) < 1
        print(ok ? "ok  " : "FAIL", w, h, r); if !ok { exit(1) }
    }
    check(345, 758, CGRect(x: 0, y: 10.2, width: 345, height: 747.8))                 // real window, iPhone 15 Pro Max
    check(375, 677, CGRect(x: 0, y: 10, width: 375, height: 667))                     // Home button iPhone
    check(758, 360, CGRect(x: 0, y: 10.3, width: 758, height: 349.7), upright: true)  // phone sends landscape
    check(1512, 982, CGRect(x: 529.5, y: 0, width: 453.1, height: 982))                // full screen
    check(1400, 656, CGRect(x: 0, y: 10.1, width: 1400, height: 645.9), upright: true)  // wide window, not full screen
    let big = CGSize(width: 1920, height: 1080), zoomed = fillsScreen(CGSize(width: 1760, height: 1000), big)
    print(zoomed ? "FAIL" : "ok  ", "large landscape window is not full screen"); if zoomed || !fillsScreen(big, big) { exit(1) }
    exit(0)
}

let app = NSApplication.shared, delegate = App()
if args.count >= 5, args[1] == "--window" {   // --window en|ar permission|connect|ready|lost|bar|failed|tour0…tour4 out.png [dark]
    lang = Lang(rawValue: args[2]) ?? .en
    app.appearance = NSAppearance(named: args.contains("dark") ? .darkAqua : .aqua)
    let phases: [String: Phase] = ["permission": .permission, "connect": .connect, "ready": .ready, "lost": .lost, "failed": .failed("Test message")]
    let v: NSView
    if let p = phases[args[3]] {
        v = NSHostingView(rootView: HomeView(phase: p, macName: "MacBook Pro", allow: {}, reopen: {}, show: {}, tour: {}, setLang: {}).environment(\.controlActiveState, .key))
    } else if args[3].hasPrefix("tour"), let p = Int(args[3].dropFirst(4)) {
        v = NSHostingView(rootView: TourView(page: p, macName: "MacBook Pro", go: { _ in }, done: {}, setLang: {}).environment(\.controlActiveState, .key))
    } else { v = NSHostingView(rootView: BarView(flip: {}, mirror: {}, hide: {}).environment(\.controlActiveState, .key)) }
    let w = NSWindow(contentRect: NSRect(origin: .zero, size: v.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
    w.contentView = v; v.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date() + 0.3)
    let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
    v.cacheDisplay(in: v.bounds, to: rep); savePNG(rep, args[4]); exit(0)
}
app.delegate = delegate; app.setActivationPolicy(.accessory); app.run()

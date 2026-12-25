// mCONTACTS : démarrage, fenêtre et menus.
import AppKit
import SwiftUI

final class MainWindow: ZoomableWindow {
    var offscreen = false
    override func constrainFrameRect(_ r: NSRect, to screen: NSScreen?) -> NSRect { offscreen ? r : super.constrainFrameRect(r, to: screen) }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var shared: AppDelegate?
    static let base = NSSize(width: 1160, height: 720), least = NSSize(width: 1040, height: 640)
    static let isQuiet = CommandLine.arguments.contains("--quiet")   // essais : fenêtre derrière le travail, sans focus
    static let isCapture = CommandLine.arguments.contains("--capture")
    static let isDemo = CommandLine.arguments.contains("--demo")     // carnet fictif en mémoire
    var window: MainWindow?

    func applicationDidFinishLaunching(_ n: Notification) {
        Self.shared = self
        let me = Bundle.main.bundleIdentifier ?? ""
        if let other = NSRunningApplication.runningApplications(withBundleIdentifier: me).first(where: { $0.processIdentifier != getpid() && !$0.isTerminated }) { if !Self.isQuiet { other.activate() }; exit(0) }
        let m = AppModel.shared
        if Self.isDemo { Demo.install(m, messy: CommandLine.arguments.contains("--messy")) }
        L.force(m.settings.language); Fonts.apply(m.settings.legible)
        Socle.brand(Brand.name, color: Brand.color)
        m.applyTheme()
        NSApp.mainMenu = mainMenu()
        Presence.shared.apply()
        if !Self.isQuiet { HotKey.register(m.settings.shortcut) }
        m.start()
        watchKeys()
        UpdateEngine.shared.configure(repo: "mCONTACTS", lang: { L.code }, brandName: Brand.name)
        UpdateEngine.shared.autoCheck = { MainActor.assumeIsolated { AppModel.shared.settings.checkUpdates } }
        UpdateEngine.shared.autoInstall = { MainActor.assumeIsolated { AppModel.shared.settings.autoInstall } }
        UpdateEngine.shared.canInstall = { MainActor.assumeIsolated { if case .working = AppModel.shared.phase { return false }; return AppModel.shared.phase != .undoing } }
        if !LocalStore.isDev && !Self.isQuiet { UpdateEngine.shared.start() }
        // Ouverte avec la session, l'appli reste dans la barre de menus.
        let atLogin = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == AEKeyword(keyAELaunchedAsLogInItem)
        if !(atLogin && m.settings.presence != .dock) { showMain() }
    }
    private func watchKeys() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            MainActor.assumeIsolated {
                let m = AppModel.shared
                if m.recordingShortcut { m.recordingShortcut = false; if e.keyCode != 53 { HotKey.record(e) }; return nil }
                if let step = InterfaceZoom.shortcut(e), e.window === self.window { m.zoom(step); return nil }
                if e.keyCode == 53 {
                    if e.window === self.window, m.sheet != nil { m.sheet = nil; return nil }
                    if !m.query.isEmpty { m.query = ""; return nil }
                    if e.window is PopPanel { if m.popPerson != nil { m.popPerson = nil } else { Presence.shared.closePanel() }; return nil }
                }
                // ↑ et ↓ parcourent la liste depuis le champ de commande.
                if e.window === self.window, m.sheet == nil, e.keyCode == 125 || e.keyCode == 126, e.modifierFlags.intersection([.command, .option, .shift]).isEmpty, !m.query.isEmpty || !(self.window?.firstResponder is NSTextView) {
                    let l = m.listing; if let i = l.firstIndex(where: { $0.id == m.selected }) { m.selected = l[max(0, min(l.count - 1, i + (e.keyCode == 125 ? 1 : -1)))].id; return nil }
                }
                return e
            }
        }
    }
    func makeWindow() -> MainWindow {
        let m = AppModel.shared, area = NSScreen.main?.visibleFrame.size ?? Self.base
        m.shownZoom = InterfaceZoom.fitting(m.settings.zoom, in: area, base: Self.base)
        let z = CGFloat(m.shownZoom); WindowChrome.scale = z
        let saved = UserDefaults.standard.array(forKey: "taille") as? [Double]
        let size = NSSize(width: min(area.width, max(Self.least.width, saved?.first ?? Self.base.width) * z), height: min(area.height, max(Self.least.height, saved?.last ?? Self.base.height) * z))
        let w = MainWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = Brand.name; WindowChrome.apply(w)
        w.backgroundColor = NSColor(Socle.C.bg); w.isReleasedWhenClosed = false
        let host = NSHostingController(rootView: ZoomedRoot()); host.sizingOptions = []
        w.contentViewController = host; w.setContentSize(size)
        w.contentMinSize = NSSize(width: Self.least.width * z, height: Self.least.height * z)
        w.delegate = self
        return w
    }
    func showMain() {
        if window == nil { window = makeWindow(); window?.socleCenter() }
        if Self.isQuiet { window?.orderBack(nil) } else { NSApp.activate(ignoringOtherApps: true); window?.makeKeyAndOrderFront(nil); AppModel.shared.focusTick += 1 }
        DispatchQueue.main.async { self.placeButtons() }
    }
    func applyZoom() {
        About.reset()
        guard let w = window else { return }
        let m = AppModel.shared
        m.shownZoom = InterfaceZoom.fitting(m.settings.zoom, in: w.screen?.visibleFrame.size ?? Self.base, base: Self.base)
        InterfaceZoom.resize(w, to: CGFloat(m.shownZoom), base: Self.least)
    }
    private func placeButtons() { if let w = window { WindowChrome.placeButtons(w) } }
    func windowDidResize(_ n: Notification) {
        placeButtons()
        if let v = window?.contentView, !(window?.styleMask.contains(.fullScreen) ?? true), !AppModel.shared.preview { UserDefaults.standard.set([v.frame.width / WindowChrome.scale, v.frame.height / WindowChrome.scale].map(Double.init), forKey: "taille") }
    }
    func windowDidBecomeKey(_ n: Notification) { placeButtons() }
    func windowDidResignKey(_ n: Notification) { placeButtons(); AppModel.shared.recordingShortcut = false }
    func windowDidExitFullScreen(_ n: Notification) { placeButtons() }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool { showMain(); return false }
    /// Un nettoyage ou une annulation en cours va jusqu'au bout avant la fermeture.
    func applicationShouldTerminate(_ s: NSApplication) -> NSApplication.TerminateReply {
        let m = AppModel.shared
        var busy = m.phase == .undoing; if case .working = m.phase { busy = true }
        if busy { m.sheet = .clean; showMain(); return .terminateCancel }
        if m.unfinished { m.finish { NSApp.terminate(nil) }; return .terminateCancel }
        return .terminateNow
    }

    func refreshMenu() { NSApp.mainMenu = mainMenu() }
    func mainMenu() -> NSMenu {
        let main = NSMenu()
        func submenu(_ t: String) -> NSMenu { let i = NSMenuItem(); main.addItem(i); let m = NSMenu(title: t); i.submenu = m; return m }
        func add(_ m: NSMenu, _ t: String, _ a: Selector, _ k: String = "", _ target: AnyObject? = nil) { let i = NSMenuItem(title: t, action: a, keyEquivalent: k); i.target = target; m.addItem(i) }
        let app = submenu(Brand.name)
        add(app, L.t("menu.about"), #selector(showAbout), "", self); add(app, L.t("menu.settings"), #selector(showSettings), ",", self); add(app, L.t("menu.updates"), #selector(checkUpdates), "", self)
        app.addItem(.separator()); add(app, L.t("menu.clean"), #selector(showClean), "", self)
        app.addItem(.separator()); add(app, L.t("menu.hide"), #selector(NSApplication.hide(_:)), "h"); add(app, L.t("menu.quit"), #selector(NSApplication.terminate(_:)), "q")
        let edit = submenu(L.t("menu.edit"))
        add(edit, L.t("menu.undo"), Selector(("undo:")), "z"); edit.addItem(.separator())
        add(edit, L.t("menu.cut"), #selector(NSText.cut(_:)), "x"); add(edit, L.t("menu.copy"), #selector(NSText.copy(_:)), "c"); add(edit, L.t("menu.paste"), #selector(NSText.paste(_:)), "v"); add(edit, L.t("menu.selectAll"), #selector(NSText.selectAll(_:)), "a")
        edit.addItem(.separator()); add(edit, L.t("menu.find"), #selector(find), "f", self)
        let view = submenu(L.t("menu.view"))
        InterfaceZoom.addMenuItems(to: view, titles: (L.t("menu.zoomIn"), L.t("menu.zoomOut"), L.t("menu.zoomReset")), target: self, actions: (#selector(zoomIn), #selector(zoomOut), #selector(zoomReset)))
        let win = submenu(L.t("menu.window"))
        add(win, L.t("menu.minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"); add(win, L.t("menu.close"), #selector(NSWindow.performClose(_:)), "w")
        return main
    }
    @objc func zoomIn() { AppModel.shared.zoom(1) }
    @objc func zoomOut() { AppModel.shared.zoom(-1) }
    @objc func zoomReset() { AppModel.shared.zoom(0) }
    @objc func find() { AppModel.shared.sheet = nil; showMain(); AppModel.shared.focusTick += 1 }
    @objc func showAbout() { About.show() }
    @objc func showSettings() { AppModel.shared.sheet = .settings; showMain() }
    @objc func showClean() { showMain(); if AppModel.shared.hasAccess { AppModel.shared.openClean() } }
    @objc func checkUpdates() { UpdateEngine.shared.checkNow() }
}

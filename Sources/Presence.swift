// mCONTACTS : icône de la barre de menus (clic : volet ; clic droit : menu), Dock et raccourci global.
import AppKit
import Carbon.HIToolbox
import SwiftUI

final class PopPanel: NSPanel { override var canBecomeKey: Bool { true } }

@MainActor
final class Presence: NSObject, NSWindowDelegate {
    static let shared = Presence()
    private var item: NSStatusItem?, panel: PopPanel?, closedAt = Date.distantPast

    func apply() {
        let p = AppModel.shared.settings.presence
        let policy: NSApplication.ActivationPolicy = CommandLine.arguments.contains("--pilot") || p != .menubar && !AppDelegate.isQuiet ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy); if policy == .accessory, AppDelegate.shared?.window?.isVisible == true, !AppDelegate.isQuiet { DispatchQueue.main.async { AppDelegate.shared?.showMain() } } }
        if p == .dock { if let i = item { NSStatusBar.system.removeStatusItem(i); item = nil }; return }
        if item == nil { item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength) }
        guard let b = item?.button else { return }
        b.image = Self.silhouette(); b.toolTip = Brand.name; b.setAccessibilityLabel(Brand.name)
        b.target = self; b.action = #selector(clicked); b.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
    /// Silhouette en couleur, sans carré de fond : une personne et le trait d'une fiche.
    static func silhouette() -> NSImage {
        let i = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor(srgbRed: 0.941, green: 0.396, blue: 0.584, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: 5.4, y: 1.6, width: 7.2, height: 7.2)).fill()
            let p = NSBezierPath(); p.move(to: NSPoint(x: 2, y: 16.4)); p.curve(to: NSPoint(x: 9, y: 10.2), controlPoint1: NSPoint(x: 2, y: 12.4), controlPoint2: NSPoint(x: 5, y: 10.2)); p.curve(to: NSPoint(x: 16, y: 16.4), controlPoint1: NSPoint(x: 13, y: 10.2), controlPoint2: NSPoint(x: 16, y: 12.4)); p.close(); p.fill()
            return true
        }
        i.isTemplate = false; return i
    }
    @objc private func clicked() { if NSApp.currentEvent?.type == .rightMouseUp { closePanel(); item?.socleShow(menu()) } else { toggle() } }
    func toggle() {
        // Le clic sur l'icône vient de fermer le volet en lui prenant le focus : ne pas le rouvrir.
        if panel?.isVisible == true { closePanel(); return }
        if Date().timeIntervalSince(closedAt) < 0.25 { return }
        let anchor = item?.socleAnchor()
        let w = panel ?? {
            let p = PopPanel(contentRect: NSRect(x: 0, y: 0, width: 400, height: 660), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true; p.level = .popUpMenu; p.isReleasedWhenClosed = false; p.delegate = self; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentView = NSHostingView(rootView: PopView()); return p
        }()
        panel = w
        let mouse = NSEvent.mouseLocation, screen = anchor?.screen ?? NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let x = anchor.map { $0.rect.midX - 200 } ?? area.midX - 200, top = anchor.map { min($0.rect.minY - 6, area.maxY - 4) } ?? area.maxY - 80
        w.setFrame(NSRect(x: max(area.minX + 8, min(x, area.maxX - 408)), y: max(area.minY + 8, top - 660), width: 400, height: 660), display: true)
        w.makeKeyAndOrderFront(nil); AppModel.shared.focusTick += 1
    }
    func closePanel() { guard panel?.isVisible == true else { return }; panel?.orderOut(nil); closedAt = Date(); AppModel.shared.query = ""; AppModel.shared.popPerson = nil }
    func windowDidResignKey(_ n: Notification) { closePanel() }

    private final class Go: NSObject { let f: () -> Void; init(_ f: @escaping () -> Void) { self.f = f }; @objc func go() { f() } }
    private func menu() -> NSMenu {
        let m = NSMenu(); m.autoenablesItems = false
        func add(_ t: String, _ k: String = "", _ f: @escaping () -> Void) { let g = Go(f), i = NSMenuItem(title: t, action: #selector(Go.go), keyEquivalent: k); i.target = g; i.representedObject = g; m.addItem(i) }
        add(L.t("pop.open"), "o") { AppDelegate.shared?.showMain() }
        add(L.t("menu.clean")) { AppDelegate.shared?.showClean() }
        m.addItem(.separator())
        add(L.t("menu.settings"), ",") { AppDelegate.shared?.showSettings() }
        add(L.t("menu.updates")) { UpdateEngine.shared.checkNow() }
        add(L.t("menu.about")) { About.show() }
        m.addItem(.separator()); add(L.t("menu.quit"), "q") { NSApp.terminate(nil) }
        return m
    }
}

@MainActor
enum HotKey {
    private static var ref: EventHotKeyRef?, installed = false
    @discardableResult static func register(_ s: Shortcut?) -> Bool {
        if let r = ref { UnregisterEventHotKey(r); ref = nil }
        guard let s else { return true }
        if !installed {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in DispatchQueue.main.async { Presence.shared.toggle() }; return noErr }, 1, &spec, nil, nil); installed = true
        }
        return RegisterEventHotKey(UInt32(s.code), s.mods, EventHotKeyID(signature: OSType(0x6D434F4E), id: 1), GetApplicationEventTarget(), 0, &ref) == noErr
    }
    static func record(_ e: NSEvent) {
        var mods: UInt32 = 0, text = ""
        for (f, c, t) in [(NSEvent.ModifierFlags.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")] where e.modifierFlags.contains(f) { mods |= UInt32(c); text += t }
        // Sans ⌃, ⌥ ou ⌘, le raccourci prendrait une touche de frappe ordinaire.
        guard mods & UInt32(controlKey | optionKey | cmdKey) != 0 else { return }
        let special: [UInt16: String] = [36: "↩", 48: "⇥", 49: "␣", 51: "⌫", 123: "←", 124: "→", 125: "↓", 126: "↑"]
        let s = Shortcut(code: Int(e.keyCode), mods: mods, label: text + (special[e.keyCode] ?? (e.characters(byApplyingModifiers: []) ?? "?").uppercased()))
        let m = AppModel.shared, old = m.settings.shortcut
        if register(s) { m.settings.shortcut = s } else { register(old); m.say(L.t("s.shortcutTaken")) }
    }
}

// mCONTACTS : carnet fictif des maquettes, pour les captures et les essais. Numéros réservés à la fiction.
import AppKit
import SwiftUI

@MainActor
enum Demo {
    nonisolated static func book() -> Book {
        var b = Book(accounts: [Account(id: "ic", name: "iCloud"), Account(id: "go", name: "Google")])
        func add(_ id: String, _ g: String, _ f: String, _ job: String, _ org: String, _ tel: String, _ mail: String, _ street: String, _ city: String, _ d: Int?, _ m: Int?, _ acc: String = "ic", rel: String = "") {
            var p = Person(id: id); p.given = g; p.family = f; p.job = job; p.org = org; p.phones = [Val(id: id + "t", label: "mobile", value: tel)]
            if !mail.isEmpty { p.emails = [Val(id: id + "m", label: "home", value: mail)] }
            if !city.isEmpty { p.addresses = [Addr(id: id + "a", label: "home", street: street, city: city)] }
            if !rel.isEmpty { p.relations = [Val(id: id + "r", value: rel)] }
            p.day = d; p.month = m; p.accounts = [acc]; b.people.append(p)
        }
        add("cam", "Camille", "Roux", "Directrice artistique", "Atelier Nord", "06 39 98 14 27", "camille.roux@exemple.fr", "12 rue des Lilas", "Lyon", 27, 12, rel: "Hugo Roux")
        add("ant", "Antoine", "Berger", "Monteur", "", "06 39 98 22 05", "antoine.berger@exemple.fr", "4 quai Perrache", "Lyon", 14, 3)
        add("cla", "Clara", "Fontaine", "Cheffe de projet", "Maison Verne", "06 39 98 31 60", "clara@exemple.fr", "8 place Bellecour", "Lyon", 2, 6, "go")
        add("eli", "Élise", "Moreau", "Tante", "", "01 99 00 45 12", "elise.moreau@exemple.fr", "31 rue Oberkampf", "Paris", 5, 1)
        add("hug", "Hugo", "Roux", "Ingénieur du son", "", "06 39 98 47 73", "hugo.roux@exemple.fr", "2 rue Mercière", "Lyon", 19, 9, rel: "Camille Roux")
        add("ine", "Inès", "Benali", "Avocate", "Cabinet Benali", "01 99 00 58 21", "ines.benali@exemple.fr", "70 avenue Foch", "Paris", 11, 4, "go")
        add("jul", "Julien", "Lefèvre", "Cousin", "", "06 39 98 60 18", "", "", "Nantes", 30, 12)
        add("lea", "Léa", "Marchand", "Comédienne", "", "06 39 98 73 44", "lea.marchand@exemple.fr", "15 cours Mirabeau", "Aix-en-Provence", 21, 7)
        add("mar", "Marc", "Delaunay", "Plombier", "", "04 65 71 80 09", "", "", "Villeurbanne", nil, nil)
        add("nad", "Nadia", "Kaci", "Médecin généraliste", "", "04 65 71 92 36", "cabinet.kaci@exemple.fr", "5 rue Garibaldi", "Lyon", 8, 2)
        add("pau", "Paul-Alexandre", "de Villeneuve-Saint-Georges", "Responsable des partenariats", "Fondation Hauterive", "01 99 00 11 87", "pa.devilleneuve@exemple.fr", "9 rue Royale", "Paris", 16, 10, "go")
        b.groups = [ContactGroup(id: "fam", name: "Famille", account: "ic", members: ["eli", "jul"]), ContactGroup(id: "cli", name: "Clients", account: "go", members: ["cla", "ine", "pau"]), ContactGroup(id: "stu", name: "Studio", account: "ic", members: ["cam", "ant", "hug", "lea"])]
        return b
    }
    /// Le même carnet avec les défauts que le nettoyage doit traiter.
    nonisolated static func messy() -> Book {
        var b = book()
        func twin(_ id: String, _ new: String, _ change: (inout Person) -> Void) { var p = b.people.first { $0.id == id }!; p.id = new; p.phones = p.phones.map { Val(label: $0.label, value: $0.value) }; p.emails = p.emails.map { Val(label: $0.label, value: $0.value) }; change(&p); b.people.append(p) }
        twin("cam", "cam2") { $0.job = ""; $0.org = ""; $0.emails = [Val(label: "work", value: "camille@atelier.exemple")]; $0.phones[0].value = "+33639981427" }
        twin("ant", "ant2") { $0.given = "Antoine "; $0.addresses = [] }
        twin("mar", "mar2") { $0.phones[0].value = "0465718010" }                   // autre numéro : à vérifier
        b.people[b.people.firstIndex { $0.id == "lea" }!].emails.append(Val(label: "work", value: "Lea.Marchand@exemple.fr"))
        var blank = Person(id: "vide"); blank.accounts = ["ic"]; b.people.append(blank)
        b.groups += [ContactGroup(id: "fam2", name: "famille ", account: "ic", members: ["jul", "hug"]), ContactGroup(id: "stu2", name: "Studio", account: "ic", members: ["cam2", "ant"]), ContactGroup(id: "cli2", name: "Clients", account: "ic", members: ["nad"]), ContactGroup(id: "old", name: "Anciens", account: "ic", members: [])]
        return b
    }
    static func install(_ m: AppModel, messy dirty: Bool = false) {
        m.preview = true; m.access = .authorized
        m.backend = DemoBackend(dirty ? messy() : book())
        let now = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 12))!
        m.now = { now }
        var s = Settings(); s.language = ProcessInfo.processInfo.environment["MCONTACTS_LANG"] ?? "fr"
        s.textSize = ProcessInfo.processInfo.environment["MCONTACTS_TEXT"].flatMap(Double.init) ?? 1; s.legible = ProcessInfo.processInfo.environment["MCONTACTS_LEGIBLE"] != nil; s.zoom = ProcessInfo.processInfo.environment["MCONTACTS_ZOOM"].flatMap(Double.init) ?? 1
        m.settings = s; L.force(s.language); Fonts.apply(s.legible)
        m.local = LocalData(favorites: ["cam", "eli", "lea", "nad"], recents: ["cam": now, "lea": now - 60, "ant": now - 120, "ine": now - 180], notes: ["cam": "24/11/2026 : préfère être appelée le matin."],
                            smart: [SmartList(id: "ly", name: "À Lyon", rules: [Rule(field: .address, value: "Lyon")]), SmartList(id: "sm", name: "Sans e-mail", rules: [Rule(field: .email, contains: false)])])
        // Noms de listes longs, pour vérifier la barre latérale.
        if ProcessInfo.processInfo.environment["MCONTACTS_LONG"] != nil, let d = m.backend as? DemoBackend {
            for n in ["Professionnel Clement D.", "Professionnel Paca", "Professionnel Twin Sails", "Professionnel Portage", "Professionnel Riera"] { d.createGroup(n, account: nil) }
        }
        m.book = m.backend is DemoBackend ? (m.backend as! DemoBackend).book : Book(); m.selected = "cam"; m.loaded = true
    }
    static func capture(_ screen: String, _ theme: String, _ path: String) -> Never {
        _ = NSApplication.shared; NSApp.setActivationPolicy(.prohibited)
        let m = AppModel.shared; install(m, messy: screen.hasPrefix("clean"))
        m.settings.theme = theme == "light" ? .light : .dark; Socle.brand(Brand.name, color: Brand.color); m.applyTheme()
        if let q = ProcessInfo.processInfo.environment["MCONTACTS_QUERY"] { m.query = q }
        let pop = screen.hasPrefix("pop")
        switch screen {
        case "edit": m.sheet = .edit(m.person("cam")!)
        case "smart": m.sheet = .smart
        case "settings": m.sheet = .settings
        case "clean", "clean-done": m.openClean()
        case "first": m.access = .notDetermined
        case "del": m.remove(m.person("cam")!)
        case "popcard": m.popPerson = "cam"
        default: break
        }
        let d = AppDelegate(); AppDelegate.shared = d
        let w: NSWindow
        if pop { w = PopPanel(contentRect: NSRect(x: 0, y: 0, width: 400, height: 660), styleMask: [.borderless], backing: .buffered, defer: false); w.contentView = NSHostingView(rootView: PopView()) } else { let x = d.makeWindow(); x.offscreen = true; w = x }
        w.setFrameOrigin(NSPoint(x: -20000, y: -20000)); w.orderBack(nil)
        if !pop { WindowChrome.placeButtons(w) }
        var tick = 0
        while tick < 14 {
            RunLoop.main.run(until: Date() + 0.1); tick += 1
            if screen == "clean-done", tick == 5, m.phase == .ready { m.clean() }
        }
        if screen == "clean-done" { while m.canUndoClean == false { RunLoop.main.run(until: Date() + 0.1) }; RunLoop.main.run(until: Date() + 0.5) }
        if !pop { WindowChrome.placeButtons(w) }
        let v = pop ? w.contentView! : w.contentView!.superview!
        guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { exit(1) }
        v.cacheDisplay(in: v.bounds, to: rep)
        do { try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) } catch { exit(1) }
        exit(0)
    }
}

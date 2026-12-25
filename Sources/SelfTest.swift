// mCONTACTS : essais du moteur (`mCONTACTS --selftest`). Aucun accès aux vrais contacts.
import Contacts
import Foundation

enum SelfTest {
    static func run() -> Int32 {
        var bad = 0, n = 0
        func ok(_ t: String, _ v: Bool) { n += 1; if !v { bad += 1; print("ÉCHEC : \(t)") } }
        L.force("fr")
        for (k, v) in L.table { ok("texte \(k)", v.count == 4 && !v.contains("")); let c = v.map { $0.components(separatedBy: "%@").count }; ok("jokers \(k)", Set(c).count == 1) }

        let b = Demo.book(), all = b.people
        func parse(_ q: String) -> Command { CommandParser.parse(q, in: all) }
        if case let .act(a, p, _, _) = parse("appeler Camille") { ok("appeler", a == .call && p.id == "cam") } else { ok("appeler", false) }
        if case let .act(a, p, r, _) = parse("message Léa je suis en route") { ok("message", a == .message && p.id == "lea" && r == "je suis en route") } else { ok("message", false) }
        if case let .act(_, p, _, _) = parse("mail marc") { ok("Marc avant Marchand", p.id == "mar") } else { ok("Marc", false) }
        if case let .act(_, p, r, _) = parse("message Paul-Alexandre de Villeneuve-Saint-Georges Joyeux anniversaire !") { ok("nom composé", p.id == "pau" && r == "Joyeux anniversaire !") } else { ok("nom composé", false) }
        if case let .act(a, _, _, _) = parse("llamar hugo") { ok("espagnol", a == .call) } else { ok("espagnol", false) }
        if case .askWho(.call) = parse("appeler") {} else { ok("appeler qui", false) }
        if case .nobody = parse("appeler xyz") {} else { ok("personne", false) }
        if case let .find(h) = parse("0639987344") { ok("numéro collé", h.map(\.id) == ["lea"]) } else { ok("numéro collé", false) }
        if case let .find(h) = parse("+33 6 39 98 73 44") { ok("numéro +33", h.map(\.id) == ["lea"]) } else { ok("numéro +33", false) }
        if case let .create(p) = parse("Zoé Martin 0639985510 zoe@exemple.fr") { ok("créer", p.given == "Zoé" && p.family == "Martin" && p.phones[0].value == "06 39 98 55 10" && p.emails[0].value == "zoe@exemple.fr") } else { ok("créer", false) }
        if case let .complete(p, _, e) = parse("camille roux c@exemple.fr") { ok("compléter", p.id == "cam" && e == "c@exemple.fr") } else { ok("compléter", false) }
        for q in ["", "   ", "@", "+", "é", "appeler -", "message ' '", "<b>", "%@ %n"] { _ = parse(q) }

        ok("clé +33", Phone.key("0033 6 39 98 14 27") == Phone.key("06.39.98.14.27") && Phone.key("+33 (0)6 39 98 14 27") == Phone.key("0639981427"))
        ok("mise en forme", Phone.pretty("0639981427") == "06 39 98 14 27" && Phone.pretty("+33639981427") == "+33639981427" && Phone.pretty("3639") == "3639")
        var leap = Person(); leap.day = 29; leap.month = 2
        let utc = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Paris")!; return c }()
        ok("29 février", leap.daysToBirthday(from: utc.date(from: DateComponents(year: 2027, month: 2, day: 27))!, calendar: utc) == 1)
        ok("date refusée", EditSheet.parseDay("31/02") == nil && EditSheet.parseDay("0/1") == nil && EditSheet.parseDay("a/b") == nil && EditSheet.parseDay("27/12")?.0 == 27)

        // Nettoyage
        let m = Demo.messy(), issues = Cleaner.scan(m)
        func count(_ k: Issue.Kind) -> Int { issues.filter { $0.kind == k }.count }
        ok("groupes en double", count(.groups) == 2); ok("groupes entre comptes", count(.groupsAcross) == 1); ok("fiches en double", count(.people) == 2)
        ok("doublon possible", count(.peopleMaybe) == 1); ok("valeurs", count(.values) == 1); ok("numéros", count(.phones) == 1); ok("espaces", count(.spaces) == 1); ok("vides", count(.blank) == 1 && count(.emptyGroups) == 1)
        ok("carnet propre", Cleaner.scan(b).isEmpty)
        let demo = DemoBackend(m), safe = issues.filter(\.kind.safe)
        let r = try! demo.clean(Cleaner.plan(safe, in: m)) { _ in }
        ok("sans échec", r.failures.isEmpty)
        let cam = demo.book.people.filter { fold($0.name) == "camille roux" }
        ok("Camille réunie", cam.count == 1 && cam[0].emails.count == 2 && cam[0].phones.count == 1 && cam[0].job == "Directrice artistique")
        let studio = demo.book.groups.filter { fold($0.name) == "studio" }
        ok("Studio réuni", studio.count == 1 && Set(studio[0].members) == ["cam", "ant", "hug", "lea"])
        ok("Famille réunie", demo.book.groups.filter { fold($0.name) == "famille" }.map { Set($0.members) } == [["eli", "jul", "hug"]])
        ok("rien de sûr après", !Cleaner.scan(demo.book).contains { $0.kind.safe })
        ok("douteux intacts", demo.book.people.contains { $0.id == "mar2" } && demo.book.people.contains { $0.id == "vide" })
        let phones = { (x: Book) in Set(x.people.flatMap(\.phones).map { Phone.key($0.value) }) }, mails = { (x: Book) in Set(x.people.flatMap(\.emails).map { fold($0.value) }) }
        ok("aucune coordonnée perdue", phones(m) == phones(demo.book) && mails(m) == mails(demo.book))
        _ = try! demo.undoClean(); ok("annulation", demo.book.people == m.people && demo.book.groups == m.groups)
        var clash = m; clash.people[clash.people.firstIndex { $0.id == "cam2" }!].org = "Autre société"
        ok("société contradictoire : à vérifier", Cleaner.scan(clash).contains { $0.kind == .peopleMaybe && $0.id.contains("cam2") })

        // Fusion réelle, sur des fiches Contacts jamais enregistrées
        let k = CNMutableContact(), d = CNMutableContact()
        k.givenName = "Ana"; k.phoneNumbers = [CNLabeledValue(label: CNLabelHome, value: CNPhoneNumber(stringValue: "0639981427"))]
        d.givenName = "ANA"; d.familyName = "Ruiz"; d.departmentName = "Son"; d.birthday = DateComponents(month: 5, day: 4)
        d.phoneNumbers = [CNLabeledValue(label: CNLabelWork, value: CNPhoneNumber(stringValue: "+33 6 39 98 14 27")), CNLabeledValue(label: CNLabelWork, value: CNPhoneNumber(stringValue: "0199004512"))]
        d.urlAddresses = [CNLabeledValue(label: CNLabelWork, value: "https://exemple.fr" as NSString)]
        d.instantMessageAddresses = [CNLabeledValue(label: nil, value: CNInstantMessageAddress(username: "ana", service: "Jabber"))]
        CNBackend.absorb(d, into: k)
        ok("fusion Contacts", k.givenName == "Ana" && k.familyName == "Ruiz" && k.departmentName == "Son" && k.phoneNumbers.count == 2 && k.birthday?.day == 4 && k.urlAddresses.count == 1 && k.instantMessageAddresses.count == 1)
        let copy = CNMutableContact(); CNBackend.copyAll(k, to: copy)
        ok("copie complète", copy.departmentName == "Son" && copy.phoneNumbers.count == 2 && copy.instantMessageAddresses.count == 1)
        var p = CNBackend.person(k); p.job = "Mixage"; p.phones.removeLast(); p.emails.append(Val(label: "home", value: "ana@exemple.fr")); CNBackend.write(p, to: k)
        ok("écriture ciblée", k.jobTitle == "Mixage" && k.phoneNumbers.count == 1 && k.phoneNumbers[0].label == CNLabelHome && k.emailAddresses.count == 1 && k.departmentName == "Son" && k.urlAddresses.count == 1)
        do {
            let a = try NSKeyedArchiver.archivedData(withRootObject: [k as CNContact], requiringSecureCoding: true)
            let back = try NSKeyedUnarchiver.unarchivedObject(ofClasses: [NSArray.self, CNContact.self], from: a) as? [CNContact]
            ok("sauvegarde relue", back?.count == 1 && back?[0].familyName == "Ruiz" && back?[0].identifier == k.identifier)
        } catch { ok("sauvegarde relue : \(error)", false) }

        // Glisser-déposer : déplacer, ajouter, refuser un autre compte sans rien retirer
        let dd = DemoBackend(m), who = "cam", home = m.groups.first { $0.members.contains(who) }!
        let other = m.groups.first { $0.account == home.account && !$0.members.contains(who) }!
        let has = { (g: String) in dd.book.groups.first { $0.id == g }!.members.filter { $0 == who }.count }
        try! dd.assign(who, to: other.id, from: nil); ok("ajout à une liste", has(other.id) == 1 && has(home.id) == 1)
        try! dd.assign(who, to: home.id, from: other.id); ok("déplacement sans doublon", has(other.id) == 0 && has(home.id) == 1)
        dd.book.groups.append(ContactGroup(id: "loin", name: "Loin", account: "autre", members: []))
        ok("autre compte : refus, rien n'est retiré", (try? dd.assign(who, to: "loin", from: home.id)) == nil && has(home.id) == 1 && has("loin") == 0)

        var s = Settings(); s.write = .whatsapp
        ok("lien WhatsApp", Actions.url(.message, "06 39 98 14 27", text: "à & b", s)?.absoluteString == "whatsapp://send?phone=33639981427&text=%C3%A0%20%26%20b")
        ok("lien e-mail", Actions.url(.mail, "a@exemple.fr", text: "", s)?.absoluteString == "mailto:a@exemple.fr")
        // Numéro déjà présent, avec l'indicatif réglé
        var be = Person(id: "be"); be.given = "Jo"; be.phones = [Val(label: "mobile", value: "+32 470 12 34 56")]
        if case let .find(h) = CommandParser.parse("0470123456", in: [be], code: "32") { ok("numéro +32", h.map(\.id) == ["be"]) } else { ok("numéro +32", false) }

        // Après annulation, les données locales suivent la fiche recréée
        var local = LocalData(favorites: ["a"], recents: ["a": Date()], notes: ["a": "note"])
        local.rename(["a": "b"])
        ok("annulation : données locales", local.favorites == ["b"] && local.notes == ["b": "note"] && local.recents["b"] != nil && local.recents["a"] == nil)

        // Quitter pendant une écriture qui a besoin du fil principal (notes) : pas de blocage
        MainActor.assumeIsolated {
            let am = AppModel.shared; am.preview = true
            var written = false, done = false
            am.work({ DispatchQueue.main.sync {} }) { _ in written = true }
            am.finish { done = true }
            let end = Date() + 5
            while !done && Date() < end { RunLoop.main.run(until: Date() + 0.05) }
            ok("fermeture pendant une écriture", done && written)
        }
        print(bad == 0 ? "OK : \(n) essais" : "\(bad) échec(s) sur \(n)")
        return bad == 0 ? 0 : 1
    }
}

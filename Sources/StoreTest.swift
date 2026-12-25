// mCONTACTS : essai d'écriture dans le vrai carnet, pour une machine virtuelle (`--storetest`).
// Refuse de démarrer hors d'une machine virtuelle, ou si le carnet contient plus que les fiches d'origine de macOS.
// Ne supprime à la fin que ce qu'il a créé.
import Contacts
import Foundation

enum StoreTest {
    static func run(_ path: String) -> Never {
        var out: [String] = []
        func finish(_ c: Int32) -> Never { try? out.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8); exit(c) }
        func ok(_ t: String, _ v: Bool) { out.append((v ? "ok     " : "ÉCHEC  ") + t) }
        let b = CNBackend(), s = b.store
        var vm: Int32 = 0, size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.hv_vmm_present", &vm, &size, nil, 0) == 0, vm == 1 else { out.append("hors machine virtuelle : essai refusé"); finish(3) }
        var granted: Bool?
        s.requestAccess(for: .contacts) { g, _ in DispatchQueue.main.async { granted = g } }
        while granted == nil { RunLoop.main.run(until: Date() + 0.2) }
        guard granted == true else { out.append("accès refusé"); finish(2) }
        var start = Book()
        do {
            start = try b.loadRaw()
            out.append("déjà là : \(start.people.count) fiches, \(start.groups.count) groupes")
            guard start.people.count <= 5, start.groups.isEmpty else { out.append("carnet déjà rempli : essai refusé"); finish(3) }
            let demo = Demo.messy()
            var ids: [String: String] = [:], made: [String: CNMutableContact] = [:]
            let r = CNSaveRequest()
            for p in demo.people where p.id != "vide" { let c = CNMutableContact(); CNBackend.write(p, to: c); if p.id == "cam2" { c.departmentName = "Images"; c.urlAddresses = [CNLabeledValue(label: CNLabelWork, value: "https://exemple.fr" as NSString)] }; r.add(c, toContainerWithIdentifier: nil); ids[p.id] = c.identifier; made[p.id] = c }
            for g in demo.groups { let n = CNMutableGroup(); n.name = g.name; r.add(n, toContainerWithIdentifier: nil); for m in g.members { r.addMember(made[m]!, to: n) } }
            try s.execute(r)
            try Notes.write("Note A", to: ids["cam"]!); try Notes.write("Note \"B\" \\ fin", to: ids["cam2"]!)
            let before = try b.loadRaw()
            ok("carnet créé : \(before.people.count) fiches, \(before.groups.count) groupes", before.people.count == 14 + start.people.count && before.groups.count == 7)
            func state(_ x: Book) -> Set<String> {
                let name = Dictionary(uniqueKeysWithValues: x.people.map { p in (p.id, "\(p.given)|\(p.family)|\(p.org)|\(p.job)|\(p.phones.map(\.value).sorted())|\(p.emails.map(\.value).sorted())|\(p.addresses.map(\.line))|\(p.day ?? 0)/\(p.month ?? 0)") })
                return Set(name.values.map { "F " + $0 } + x.groups.map { "G \($0.name) " + $0.members.compactMap { name[$0] }.sorted().joined(separator: ";") })
            }
            let first = state(before)

            // Sans risque seulement
            let issues = Cleaner.scan(before)
            for i in issues { out.append("  \(i.kind.rawValue) : \(i.title) : \(i.detail)") }
            var v = try b.clean(Cleaner.plan(issues.filter(\.kind.safe), in: before)) { _ in }
            out += v.failures.map { "  échec : " + $0 }
            var now = try b.loadRaw()
            ok("nettoyage sans échec", v.failures.isEmpty)
            let cams = now.people.filter { fold($0.name) == "camille roux" }
            ok("Camille réunie", cams.count == 1 && cams.first?.emails.count == 2 && cams.first?.phones.count == 1)
            if let c = cams.first {
                let full = try s.unifiedContact(withIdentifier: c.id, keysToFetch: CNBackend.full)
                ok("service et site repris", full.departmentName == "Images" && full.urlAddresses.count == 1)
                let n = try Notes.read([c.id])[c.id] ?? ""; ok("notes réunies", n.contains("Note A") && n.contains("Note \"B\" \\ fin"))
            }
            ok("plus de groupe en double", Dictionary(grouping: now.groups, by: { fold($0.name) }).allSatisfy { $0.value.count == 1 })
            ok("Studio complet", now.groups.first { fold($0.name) == "studio" }?.members.count == 4)
            ok("Famille complète", now.groups.first { fold($0.name) == "famille" }?.members.count == 3)
            ok("Clients complet", now.groups.first { $0.name == "Clients" }?.members.count == 4)
            ok("aucune coordonnée perdue", Set(now.people.flatMap(\.phones).map { Phone.key($0.value) }) == Set(before.people.flatMap(\.phones).map { Phone.key($0.value) }) && Set(now.people.flatMap(\.emails).map { fold($0.value) }) == Set(before.people.flatMap(\.emails).map { fold($0.value) }))
            ok("plus rien de sûr à corriger", !Cleaner.scan(now).contains { $0.kind.safe })

            // Annulation
            ok("annulation proposée", b.canUndoClean)
            v = try b.undoClean(); out += v.failures.map { "  échec : " + $0 }
            now = try b.loadRaw()
            ok("annulation sans échec", v.failures.isEmpty); ok("état d'avant retrouvé", state(now) == first)
            for x in state(now).symmetricDifference(first).sorted() { out.append("  écart : \(first.contains(x) ? "manque" : "en trop") \(x)") }
            let notes = try Notes.read(now.people.filter { fold($0.name) == "camille roux" }.map(\.id)).values.sorted(); ok("notes rendues", notes == ["Note \"B\" \\ fin", "Note A"].sorted())
            ok("annulation unique", !b.canUndoClean)

            // Édition d'une fiche annotée, puis reprise après une interruption
            var c = now.people.first { fold($0.name) == "camille roux" }!, note = try Notes.read([c.id])[c.id]!
            c.nickname = "Cam"; try b.save(c)
            ok("fiche annotée modifiée, note intacte", try b.loadRaw().people.first { $0.id == c.id }?.nickname == "Cam" && Notes.read([c.id])[c.id] == note && !note.isEmpty)
            let old = now.groups.first { $0.name == "Anciens" }!; try b.setGroups(c.id, [old.id])
            ok("fiche annotée ajoutée à un groupe", try b.loadRaw().groups.first { $0.id == old.id }?.members == [c.id] && Notes.read([c.id])[c.id] == note)
            let waiting = LocalStore.folder.appendingPathComponent("notes-en-cours.json")
            try JSONEncoder().encode([c.id: note]).write(to: waiting); try Notes.write("", to: c.id); try b.restoreNotes()
            ok("note rendue après interruption", try Notes.read([c.id])[c.id] == note && !FileManager.default.fileExists(atPath: waiting.path))
            note = ""; try b.setGroups(c.id, [])

            // Édition courante
            var p = now.people.first { $0.given == "Nadia" }!; p.job = "Pédiatre"; p.emails.append(Val(label: "work", value: "nadia@exemple.fr")); try b.save(p)
            ok("enregistrement", try b.loadRaw().people.first { $0.id == p.id }.map { $0.job == "Pédiatre" && $0.emails.count == 2 && $0.phones == p.phones } ?? false)
            let g = now.groups.first { $0.name == "Anciens" }!; try b.setGroups(p.id, [g.id])
            let after = try b.loadRaw(); ok("groupes d'une fiche", after.groups.filter { $0.members.contains(p.id) }.map(\.name) == ["Anciens"])
            // Glisser-déposer, y compris une fiche annotée
            let to = now.groups.first { $0.name == "Clients" }!
            func held(_ g: ContactGroup, _ x: String) throws -> Bool { try b.loadRaw().groups.first { $0.id == g.id }!.members.contains(x) }
            try b.assign(p.id, to: to.id, from: g.id); ok("fiche déplacée d'une liste à l'autre", try held(to, p.id) && !held(g, p.id))
            try b.assign(p.id, to: g.id, from: nil); ok("fiche ajoutée sans quitter la première", try held(to, p.id) && held(g, p.id))
            let text = try Notes.read([c.id])[c.id]!; try b.assign(c.id, to: g.id, from: nil); try b.assign(c.id, to: to.id, from: g.id)
            ok("fiche annotée déplacée, note intacte", try held(to, c.id) && !held(g, c.id) && !text.isEmpty && Notes.read([c.id])[c.id] == text)
            try b.delete(c.id); ok("fiche annotée supprimée", try !b.loadRaw().people.contains { $0.id == c.id })
            let id = try b.create(CommandParser.newPerson("Zoé Martin", "0639985510", ""), account: nil); ok("création", try b.load().people.contains { $0.id == id && $0.name == "Zoé Martin" })
            try b.delete(id); ok("suppression", try !b.load().people.contains { $0.id == id })
        } catch { out.append("ÉCHEC  \(error.localizedDescription)") }
        if let end = try? b.loadRaw() {
            for p in end.people where !start.people.contains(where: { $0.id == p.id }) { try? b.delete(p.id) }
            let r = CNSaveRequest()
            for g in (try? s.groups(matching: nil)) ?? [] { r.delete(g.mutableCopy() as! CNMutableGroup) }
            try? s.execute(r)
        }
        finish(out.contains { $0.hasPrefix("ÉCHEC") } ? 1 : 0)
    }
}

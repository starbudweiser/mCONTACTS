// mCONTACTS : feuilles posées sur la fenêtre (fiche, listes, réglages, nettoyage).
import SwiftUI

struct SheetHost: View {
    @ObservedObject var m = AppModel.shared
    let sheet: Sheet
    var body: some View {
        ZStack(alignment: .top) {
            Socle.dynamic(dark: (0, 0, 0, 0.6), light: (0.169, 0.149, 0.098, 0.45)).contentShape(Rectangle()).onTapGesture { m.sheet = nil }.accessibilityHidden(true)
            Group {
                switch sheet {
                case .edit(let p): EditSheet(p: p)
                case .smart: SmartSheet()
                case .settings: SettingsSheet()
                case .clean: CleanSheet()
                case .newList: NewListSheet()
                }
            }.frame(width: 660).panel(R.sheet).padding(.vertical, 20)
        }.onExitCommand { m.sheet = nil }
    }
}
struct SheetFrame<C: View, F: View>: View {
    let title: String; var lead = ""
    @ViewBuilder let content: C
    @ViewBuilder let foot: F
    @State private var tall: CGFloat = 100
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) { Text(title).f(19, .bold).foregroundStyle(Socle.C.textStrong).accessibilityAddTraits(.isHeader); if !lead.isEmpty { Text(lead).f().foregroundStyle(Socle.C.textMuted).fixedSize(horizontal: false, vertical: true) } }
            // La feuille suit son contenu ; elle ne défile que si la fenêtre est trop basse.
            ScrollView { VStack(spacing: 14) { content }.background(GeometryReader { g in Color.clear.preference(key: Tall.self, value: g.size.height) }) }.scrollIndicators(.automatic).frame(maxHeight: tall).onPreferenceChange(Tall.self) { tall = $0 }
            HStack(spacing: 8) { foot }
        }.padding(EdgeInsets(top: 22, leading: 24, bottom: 20, trailing: 24))
    }
}
private struct Tall: PreferenceKey { static let defaultValue: CGFloat = 0; static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) } }

struct EditSheet: View {
    @ObservedObject var m = AppModel.shared
    @State var p: Person
    @State private var birthday = ""
    @State private var groups: Set<String> = []
    @State private var before: Set<String> = []
    @State private var original = Person()
    var body: some View {
        SheetFrame(title: L.t("edit")) {
            Block {
                pair("f.given", $p.given, "f.family", $p.family)
                pair("f.job", $p.job, "f.org", $p.org, last: true)
            }
            Block {
                many("f.phone", $p.phones); many("f.email", $p.emails)
                ForEach($p.addresses) { $a in Line(label: L.t("f.address"), small: true) { Field(label: L.t("f.street"), text: $a.street, prompt: L.t("f.street")); Field(label: L.t("f.zip"), text: $a.zip, prompt: L.t("f.zip")).frame(width: 96); Field(label: L.t("f.city"), text: $a.city, prompt: L.t("f.city")).frame(width: 130) } }
                Line(label: L.t("f.birthday"), small: true) { Field(label: L.t("f.birthday"), text: $birthday, prompt: L.t("f.dayHint")) }
                many("f.relation", $p.relations, last: true)
            }
            if !mine.isEmpty {
                Block { Line(label: L.t("f.lists"), last: true, small: true) {
                    Flow { ForEach(mine) { g in
                        let on = groups.contains(g.id)
                        Button { if on { groups.remove(g.id) } else { groups.insert(g.id) } } label: { Text(g.name).f(13, on ? .semibold : .regular).foregroundStyle(on ? Socle.C.textStrong : Socle.C.textMuted).padding(.horizontal, 12).frame(minHeight: 24).background(Capsule().fill(on ? Socle.C.surfaceSelected : Socle.C.bgSunken)) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                    } }.frame(maxWidth: .infinity, alignment: .leading)
                } }
            }
        } foot: {
            Button(L.t("edit.delete")) { m.sheet = nil; m.remove(original) }.buttonStyle(Pill(danger: true))
            Spacer()
            Button(L.t("cancel")) { m.sheet = nil }.buttonStyle(Pill())
            Button(L.t("save")) { save() }.buttonStyle(Pill(primary: true)).keyboardShortcut(.defaultAction)
        }.onAppear {
            original = p
            if let d = p.day, let mo = p.month { birthday = "\(d)/\(mo)" + (p.year.map { "/\($0)" } ?? "") }
            if p.phones.isEmpty { p.phones = [Val(label: "mobile")] }; if p.emails.isEmpty { p.emails = [Val(label: "home")] }
            if p.addresses.isEmpty { p.addresses = [Addr(label: "home")] }; if p.relations.isEmpty { p.relations = [Val()] }
            before = Set(m.book.groups.filter { $0.members.contains(p.id) }.map(\.id)); groups = before
        }
    }
    /// Une fiche ne peut entrer que dans les groupes de ses propres comptes.
    private var mine: [ContactGroup] { m.book.groups.filter { p.accounts.contains($0.account) }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
    private func pair(_ a: String, _ x: Binding<String>, _ b: String, _ y: Binding<String>, last: Bool = false) -> some View {
        Line(label: L.t(a), last: last, small: true) { Field(label: L.t(a), text: x, first: a == "f.given"); Text(L.t(b)).f(12).foregroundStyle(Socle.C.textMuted); Field(label: L.t(b), text: y) }
    }
    private func many(_ k: String, _ v: Binding<[Val]>, last: Bool = false) -> some View {
        ForEach(v) { $x in
            let end = x.id == v.wrappedValue.last?.id
            Line(label: L.t(k), last: last && end, small: true) {
                Field(label: L.t(k), text: $x.value)
                Button { v.wrappedValue.append(Val(label: k == "f.phone" ? "mobile" : k == "f.email" ? "home" : "")) } label: { Image(systemName: "plus") }.buttonStyle(Square()).opacity(end ? 1 : 0).disabled(!end).accessibilityLabel(L.t("edit.add") + " : " + L.t(k))
            }
        }
    }
    static func parseDay(_ s: String) -> (Int, Int, Int?)? {
        let b = s.split(separator: "/", omittingEmptySubsequences: false).map { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard b.count == 2 || b.count == 3, let d = b[0], let m = b[1], (1...12).contains(m), (1...[31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]).contains(d) else { return nil }
        if b.count == 3 { guard let y = b[2], (1800...2200).contains(y) else { return nil }; return (d, m, y) }
        return (d, m, nil)
    }
    private func save() {
        var n = p
        n.phones.removeAll { squeeze($0.value).isEmpty }; n.emails.removeAll { squeeze($0.value).isEmpty }; n.relations.removeAll { squeeze($0.value).isEmpty }; n.addresses.removeAll { $0.line.isEmpty }
        guard !n.fullName.isEmpty || !n.org.isEmpty || !n.nickname.isEmpty else { m.say(L.t("t.name")); return }
        if squeeze(birthday).isEmpty { n.day = nil; n.month = nil; n.year = nil }
        else { guard let (d, mo, y) = Self.parseDay(birthday) else { m.say(L.t("t.birthday")); return }; n.day = d; n.month = mo; n.year = y }
        m.sheet = nil
        m.store(n, L.t("t.saved"), groups: groups == before ? nil : groups)
    }
}
/// Range des étiquettes à la ligne quand la largeur manque.
struct Flow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(proposal.width ?? 400, subviews).1 }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (s, p) in zip(subviews, place(b.width, subviews).0) { s.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) } }
    private func place(_ w: CGFloat, _ v: Subviews) -> ([CGPoint], CGSize) {
        var out: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0, wide: CGFloat = 0
        for s in v { let z = s.sizeThatFits(.unspecified); if x > 0, x + z.width > w { x = 0; y += h + 6; h = 0 }; out.append(CGPoint(x: x, y: y)); x += z.width + 6; h = max(h, z.height); wide = max(wide, x - 6) }
        return (out, CGSize(width: wide, height: y + h))
    }
}

struct NewListSheet: View {
    @ObservedObject var m = AppModel.shared
    @State private var name = ""
    var body: some View {
        SheetFrame(title: L.t("nav.newList")) { Block { Line(label: L.t("smart.name"), last: true, small: true) { Field(label: L.t("smart.name"), text: $name, first: true) } } } foot: {
            Spacer(); Button(L.t("cancel")) { m.sheet = nil }.buttonStyle(Pill())
            Button(L.t("smart.create")) {
                let n = squeeze(name)
                guard !n.isEmpty else { m.say(L.t("smart.noName")); return }
                guard !m.book.groups.contains(where: { fold($0.name) == fold(n) }) else { m.say(L.t("smart.dup")); return }
                m.sheet = nil; let b = m.backend, a = m.settings.account.isEmpty ? nil : m.settings.account
                m.work({ try b.createGroup(n, account: a) }) { r in switch r { case .success: m.reload(); m.say(L.t("t.list", n), ok: true); case .failure(let e): m.say(e.localizedDescription) } }
            }.buttonStyle(Pill(primary: true)).keyboardShortcut(.defaultAction)
        }
    }
}

struct SmartSheet: View {
    @ObservedObject var m = AppModel.shared
    @State var s = SmartList()
    var body: some View {
        SheetFrame(title: L.t("nav.newSmart"), lead: L.t("smart.lead")) {
            Block { Line(label: L.t("smart.name"), last: true, small: true) { Field(label: L.t("smart.name"), text: $s.name, first: true) } }
            Block {
                Line(label: L.t("smart.match")) { Segments(items: [(false, L.t("smart.all")), (true, L.t("smart.any"))], pick: $s.any) }
                ForEach($s.rules) { $r in
                    Line(last: r.id == s.rules.last?.id) {
                        Choice(items: Rule.Field.allCases.map { ($0, L.t("rule.\($0.rawValue)")) }, pick: $r.field, width: 165)
                        Choice(items: [(true, L.t("smart.contains")), (false, L.t("smart.not"))], pick: $r.contains, width: 165)
                        Field(label: L.t("rule.\(r.field.rawValue)"), text: $r.value)
                        Button(L.t("smart.remove")) { let id = r.id; s.rules.removeAll { $0.id == id } }.buttonStyle(Pill()).disabled(s.rules.count < 2)
                    }
                }
            }
        } foot: {
            Button { s.rules.append(Rule()) } label: { Label(L.t("smart.add"), systemImage: "plus") }.buttonStyle(Pill()).disabled(s.rules.count >= 8)
            Spacer()
            Text(L.t("smart.count", String(m.matching(s).count))).f(12).foregroundStyle(Socle.C.textMuted)
            Button(L.t("cancel")) { m.sheet = nil }.buttonStyle(Pill())
            Button(L.t("smart.create")) {
                s.name = squeeze(s.name)
                guard !s.name.isEmpty else { m.say(L.t("smart.noName")); return }
                guard !m.local.smart.contains(where: { fold($0.name) == fold(s.name) }) else { m.say(L.t("smart.dup")); return }
                m.local.smart.append(s); m.sheet = nil; m.go(.smart(s.id)); m.say(L.t("t.list", s.name), ok: true)
            }.buttonStyle(Pill(primary: true)).keyboardShortcut(.defaultAction)
        }
    }
}

struct CleanSheet: View {
    @ObservedObject var m = AppModel.shared
    @State private var open: Set<Issue.Kind> = []
    var body: some View {
        SheetFrame(title: L.t("clean.title"), lead: L.t("clean.lead")) {
            switch m.phase {
            case .scanning: wait(L.t("clean.scanning"), nil)
            case .undoing: wait(L.t("clean.undoing"), nil)
            case .working(let n, let of): wait(L.t("clean.working"), of == 0 ? nil : Double(n) / Double(of))
            case .finished(let n, let bad): report(L.t("clean.done", String(n)), bad, ok: n > 0)
            case .undone(let bad): report(L.t("clean.undone"), bad, ok: bad.isEmpty)
            case .ready:
                if m.issues.isEmpty { report(L.t("clean.nothing"), [], ok: true) }
                section("clean.safe", Issue.Kind.allCases.filter(\.safe)); section("clean.review", Issue.Kind.allCases.filter { !$0.safe })
            }
        } foot: {
            if m.canUndoClean && !busy { Button(L.t("clean.undo")) { m.undoClean() }.buttonStyle(Pill()) }
            Spacer()
            Button(L.t("close")) { m.sheet = nil }.buttonStyle(Pill())
            if m.phase == .ready && !m.issues.isEmpty { Button(L.t("clean.go", String(m.chosen.count))) { m.clean() }.buttonStyle(Pill(primary: true)).disabled(m.chosen.isEmpty) }
        }
    }
    private var busy: Bool { switch m.phase { case .working, .undoing, .scanning: true; default: false } }
    @ViewBuilder private func section(_ title: String, _ kinds: [Issue.Kind]) -> some View {
        let here = kinds.filter { k in m.issues.contains { $0.kind == k } }
        if !here.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t(title)).f(12, .semibold).foregroundStyle(Socle.C.textMuted).padding(.leading, 8)
                Block { ForEach(here, id: \.self) { k in kind(k, last: k == here.last) } }
            }
        }
    }
    @ViewBuilder private func kind(_ k: Issue.Kind, last: Bool) -> some View {
        let list = m.issues.filter { $0.kind == k }, ids = Set(list.map(\.id)), on = ids.intersection(m.chosen), wide = open.contains(k), name = L.t("clean.\(k.rawValue)")
        Line(last: last || wide) {
            Button { if wide { open.remove(k) } else { open.insert(k) } } label: {
                HStack(spacing: 10) {
                    Image(systemName: wide ? "chevron.down" : "chevron.right").font(.system(size: 10, weight: .semibold)).frame(width: 12)
                    Text(name).f(); Text(on.count == list.count || on.isEmpty ? "\(list.count)" : "\(on.count) / \(list.count)").f(12).monospacedDigit().foregroundStyle(Socle.C.textMuted); Spacer(minLength: 0)
                }.foregroundStyle(Socle.C.text).contentShape(Rectangle())
            }.buttonStyle(.plain)
            Switch(on: Binding { !on.isEmpty } set: { v in if v { m.chosen.formUnion(ids) } else { m.chosen.subtract(ids) } }, label: name)
        }
        if wide {
            LazyVStack(spacing: 0) {
                ForEach(list) { i in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) { Text(i.title).f(13, .semibold).foregroundStyle(Socle.C.textStrong).lineLimit(1); if !i.detail.isEmpty { Text(i.detail).f(12).foregroundStyle(Socle.C.textMuted).fixedSize(horizontal: false, vertical: true) } }.frame(maxWidth: .infinity, alignment: .leading)
                        Switch(on: Binding { m.chosen.contains(i.id) } set: { v in if v { m.chosen.insert(i.id) } else { m.chosen.remove(i.id) } }, label: i.title)
                    }.padding(.leading, 22).padding(.vertical, 6)
                }
            }.padding(.bottom, 6).overlay(alignment: .bottom) { if !last { Rectangle().fill(Socle.C.border).frame(height: 1) } }
        }
    }
    private func wait(_ t: String, _ v: Double?) -> some View {
        VStack(alignment: .leading, spacing: 10) { Text(t).f(13, .semibold).foregroundStyle(Socle.C.textStrong); Group { if let v { ProgressView(value: v) } else { ProgressView() } }.progressViewStyle(.linear).tint(Color.pastel) }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: R.panel, style: .continuous).fill(Socle.dynamic(dark: (0.094, 0.192, 0.298, 1), light: (0.69, 0.816, 0.922, 1))))
    }
    private func report(_ t: String, _ bad: [String], ok: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) { if ok { DrawnCheck() }; Text(t).f(13, .semibold).foregroundStyle(Socle.C.textStrong) }
            if !bad.isEmpty { Text(L.t("clean.failed", String(bad.count))).f(12, .semibold).foregroundStyle(Socle.C.warning); ForEach(Array(bad.enumerated()), id: \.offset) { Text($0.element).f(12).foregroundStyle(Socle.C.text).fixedSize(horizontal: false, vertical: true) } }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: R.panel, style: .continuous).fill(Socle.C.bg))
    }
}

enum SettingsTab: String, CaseIterable { case general, look, actions, updates }
struct SettingsSheet: View {
    @ObservedObject var m = AppModel.shared
    @ObservedObject var updates = UpdateEngine.shared
    @State var tab = SettingsTab(rawValue: ProcessInfo.processInfo.environment["MCONTACTS_TAB"] ?? "") ?? .general
    var body: some View {
        SheetFrame(title: L.t("settings")) {
            Segments(items: SettingsTab.allCases.map { ($0, L.t("s.\($0.rawValue)")) }, pick: $tab)
            switch tab { case .general: general; case .look: look; case .actions: actions; case .updates: update }
        } foot: {
            Text(L.t("s.live")).f(12).foregroundStyle(Socle.C.textMuted); Spacer()
            Button(L.t("done")) { m.sheet = nil }.buttonStyle(Pill(primary: true)).keyboardShortcut(.defaultAction)
        }.onDisappear { m.recordingShortcut = false }
    }
    @ViewBuilder private var general: some View {
        Block {
            Line(label: L.t("s.presence")) { Segments(items: PresenceMode.allCases.map { ($0, L.t("s.presence.\($0.rawValue)")) }, pick: $m.settings.presence) }
            Line(label: L.t("s.shortcut")) { Button(m.recordingShortcut ? L.t("s.recording") : m.settings.shortcut?.label ?? "–") { m.recordingShortcut.toggle() }.buttonStyle(Pill()) }
            Line(label: L.t("s.login"), last: true) { Switch(on: Binding { m.opensAtLogin } set: { m.setLogin($0) }, label: L.t("s.login")) }
        }
        Block {
            Line(label: L.t("s.account")) { Choice(items: [("", L.t("s.default"))] + m.book.accounts.map { ($0.id, $0.name) }, pick: $m.settings.account) }
            Line(label: L.t("s.sort")) { Segments(items: [(false, L.t("f.given")), (true, L.t("f.family"))], pick: $m.settings.byFamily) }
            Line(label: L.t("s.country"), last: true) { Choice(items: [("33", "France (+33)"), ("32", "Belgique (+32)"), ("41", "Suisse (+41)"), ("352", "Luxembourg (+352)"), ("34", "España (+34)"), ("39", "Italia (+39)"), ("44", "United Kingdom (+44)"), ("49", "Deutschland (+49)")], pick: $m.settings.country) }
        }
        Block { Line(label: L.t("s.reminder"), last: true) { Choice(items: Reminder.allCases.reversed().map { ($0, L.t("s.reminder.\($0.rawValue)")) }, pick: $m.settings.reminder) } }
    }
    @ViewBuilder private var look: some View {
        Block {
            Line(label: L.t("s.theme")) { Segments(items: ThemeMode.allCases.map { ($0, L.t("s.theme.\($0.rawValue)")) }, pick: $m.settings.theme) }
            Line(label: L.t("s.language"), last: true) { Choice(items: [("auto", L.t("s.auto")), ("fr", "Français"), ("en", "English"), ("es", "Español"), ("it", "Italiano")], pick: $m.settings.language) }
        }
        Block {
            let fits = InterfaceZoom.available(in: NSScreen.main?.visibleFrame.size ?? AppDelegate.base, base: AppDelegate.base)
            Line(label: L.t("look.size")) { Segments(items: InterfaceZoom.levels.map { ($0, "\(Int(($0 * 100).rounded()))") }, pick: $m.settings.zoom) { fits.contains($0) } }
            Line(label: L.t("s.legible"), note: "Atkinson Hyperlegible Next") { Switch(on: $m.settings.legible, label: L.t("s.legible")) }
            Line(label: L.t("look.textSize"), last: true) { Segments(items: [1.0, 1.15, 1.3, 1.5].map { ($0, "\(Int(($0 * 100).rounded())) %") }, pick: $m.settings.textSize) }
        }
        Block { Line(label: L.t("s.anim"), note: L.t("s.animNote"), last: true) { Switch(on: $m.settings.animations, label: L.t("s.anim")) } }
    }
    @ViewBuilder private var actions: some View {
        Block {
            Line(label: L.t("s.call")) { Choice(items: CallApp.allCases.map { ($0, L.t("s.call.\($0.rawValue)")) }, pick: $m.settings.call) }
            Line(label: L.t("s.write")) { Choice(items: [(.messages, "Messages"), (.whatsapp, "WhatsApp"), (.signal, "Signal"), (.telegram, "Telegram")], pick: $m.settings.write) }
            Line(label: L.t("s.maps"), last: true) { Segments(items: [(MapsApp.apple, L.t("s.maps.apple")), (.google, "Google Maps")], pick: $m.settings.maps) }
        }
        Block {
            Line(label: L.t("s.quick")) { Switch(on: $m.settings.quick, label: L.t("s.quick")) }
            Line(label: L.t("s.confirm"), note: L.t("s.confirmNote"), last: true) { Switch(on: $m.settings.confirmCalls, label: L.t("s.confirm")) }
        }
    }
    @ViewBuilder private var update: some View {
        Block {
            Line(label: L.t("s.check")) { Switch(on: $m.settings.checkUpdates, label: L.t("s.check")) }
            Line(label: L.t("s.install"), last: true) { Switch(on: $m.settings.autoInstall, label: L.t("s.install")) }
        }
        Block { Line(label: L.t("s.version", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"), last: true) { Button(L.t("s.now")) { updates.checkNow() }.buttonStyle(Pill()).disabled(updates.isBusy) } }
    }
}

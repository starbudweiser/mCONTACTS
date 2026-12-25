// mCONTACTS : fenêtre principale, volet de la barre de menus et fiche.
import SwiftUI
import UniformTypeIdentifiers

struct ZoomedRoot: View {
    @ObservedObject var m = AppModel.shared
    var body: some View { ZoomedContent(zoom: CGFloat(m.shownZoom)) { RootView() } }
}

struct RootView: View {
    @ObservedObject var m = AppModel.shared
    static let sidebarWidth = 270.0
    static let listWidth = 350.0, listLeast = 280.0, listMost = 520.0, cardLeast = 360.0
    @AppStorage("largeurBarre") private var sidebar = RootView.sidebarWidth
    @AppStorage("largeurListe") private var list = RootView.listWidth
    var body: some View {
        VStack(spacing: 0) {
            TitleBand(name: Brand.name).overlay(alignment: .trailing) {
                Button { m.sheet = .settings } label: { Label(L.t("settings"), systemImage: "slider.horizontal.3") }.buttonStyle(Pill()).padding(.trailing, 12)
            }.zIndex(2)
            ZStack(alignment: .top) {
                Socle.C.bg
                Group { if m.hasAccess { content } else { Welcome() } }.allowsHitTesting(m.sheet == nil).accessibilityHidden(m.sheet != nil)
                if let s = m.sheet { SheetHost(sheet: s) }
            }.overlay(alignment: .bottom) { Messages().padding(.bottom, 20) }
        }.background(Socle.C.bg).ignoresSafeArea(.container, edges: .top).id(L.code)
    }
    /// Largeur maximale de la liste : la fiche garde toujours sa place, même fenêtre réduite ou barre latérale élargie.
    static func listLimit(total: Double, sidebar: Double) -> Double { min(listMost, max(listLeast, total - 16 - sidebar - 16 - cardLeast)) }
    private var content: some View { GeometryReader { g in columns(Self.listLimit(total: g.size.width, sidebar: sidebar)) } }
    private func columns(_ limit: Double) -> some View {
        let shown = Binding(get: { min(limit, max(Self.listLeast, list)) }, set: { list = $0 })
        return HStack(spacing: 0) {
            Sidebar().frame(width: sidebar)
            ColumnHandle(width: $sidebar, range: 200...380, standard: Self.sidebarWidth)
            VStack(spacing: 8) {
                CommandBar(pop: false).panel()
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        HStack(spacing: 8) {
                            Text(m.query.isEmpty ? m.title(m.nav) : L.t("results")).f(16, .bold).foregroundStyle(Socle.C.textStrong).lineLimit(2)
                            Spacer(minLength: 0)
                            Button { m.query = ""; m.focusTick += 1; m.say(L.t("t.newHint")) } label: { Label(L.t("new"), systemImage: "plus") }.buttonStyle(Pill())
                        }.padding(EdgeInsets(top: 12, leading: 16, bottom: 10, trailing: 12))
                        PeopleList(pop: false).padding(.horizontal, 6)
                    }.frame(width: shown.wrappedValue).panel()
                    ColumnHandle(width: shown, range: Self.listLeast...limit, standard: min(limit, Self.listWidth), label: "a11y.list")
                    Group { if let p = m.person(m.selected) { GeometryReader { g in ScrollView { CardView(p: p, pop: false).padding(EdgeInsets(top: 20, leading: 24, bottom: 20, trailing: 24)).frame(minHeight: g.size.height) } } } else { Color.clear } }
                        .frame(maxWidth: .infinity, maxHeight: .infinity).panel()
                }
            }
        }.padding(8)
    }
}

/// Poignée entre deux colonnes : glisser pour régler, double-clic pour la largeur d'origine.
struct ColumnHandle: View {
    @Binding var width: Double
    let range: ClosedRange<Double>, standard: Double
    var label = "a11y.column"
    @State private var start: Double?
    @State private var over = false
    var body: some View {
        Capsule().fill(over || start != nil ? Socle.C.accent : .clear).frame(width: 2).padding(.vertical, 14)
            .frame(width: 8).frame(maxHeight: .infinity).contentShape(Rectangle())
            .onHover { over = $0; if $0 { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { g in
                let from = start ?? width; start = from
                width = min(range.upperBound, max(range.lowerBound, (from + g.translation.width / AppModel.shared.shownZoom).rounded()))
            }.onEnded { _ in start = nil })
            .onTapGesture(count: 2) { width = standard }
            .accessibilityElement().accessibilityLabel(L.t(label)).accessibilityValue("\(Int(width))")
            .accessibilityAdjustableAction { width = min(range.upperBound, max(range.lowerBound, width + ($0 == .increment ? 20 : -20))) }
    }
}

struct Messages: View {
    @ObservedObject var m = AppModel.shared
    var body: some View {
        VStack(spacing: 8) {
            if let t = m.toast {
                HStack(spacing: 8) { if t.ok { DrawnCheck().id(t.id) }; Text(t.text).f().foregroundStyle(Socle.C.textStrong).multilineTextAlignment(.center) }
                    .padding(.horizontal, 16).padding(.vertical, 9).background(floating(R.button)).frame(maxWidth: 520).allowsHitTesting(false)
            }
            if let p = m.pendingDelete {
                HStack(spacing: 12) {
                    Text(L.t("del", p.name)).f().foregroundStyle(Socle.C.text).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    Button(L.t("cancel")) { m.cancelDelete() }.buttonStyle(Pill(primary: true)).keyboardShortcut("z")
                }.padding(EdgeInsets(top: 12, leading: 16, bottom: 14, trailing: 12)).frame(width: 370).background(floating(R.panel))
                    .overlay(alignment: .bottomLeading) { Rectangle().fill(Color.pastel).frame(width: 370 * m.deleteProgress, height: 3) }
                    .clipShape(RoundedRectangle(cornerRadius: R.panel, style: .continuous)).onHover { m.hoverDelete = $0 }
            }
        }.transition(.opacity)
    }
    private func floating(_ r: CGFloat) -> some View { RoundedRectangle(cornerRadius: r, style: .continuous).fill(Socle.dynamic(dark: (0.1725, 0.1725, 0.1922, 1), light: (0.9686, 0.9451, 0.8902, 1))).overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Socle.C.border, lineWidth: 1)) }
}

extension UTType { static let contactCard = UTType(exportedAs: "fr.stephan.mcontacts.fiche") }
/// Dépôt d'une fiche sur une ligne de la barre latérale. `copies` : la fiche s'ajoute sans quitter la liste affichée.
struct CardDrop: DropDelegate {
    @Binding var target: Nav?
    let nav: Nav, copies: () -> Bool, action: (Person) -> Void
    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [.contactCard]) && AppModel.shared.dragged != nil }
    func dropEntered(info: DropInfo) { target = nav }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: copies() ? .copy : .move) }
    func dropExited(info: DropInfo) { if target == nav { target = nil } }
    func performDrop(info: DropInfo) -> Bool {
        target = nil
        guard let p = AppModel.shared.dragged else { return false }
        AppModel.shared.dragged = nil; action(p); return true
    }
}

struct Sidebar: View {
    @ObservedObject var m = AppModel.shared
    @State private var target: Nav?
    @Namespace private var ns
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    row(.all, "person")
                    row(.favorites, "star").onDrop(of: [.contactCard], delegate: CardDrop(target: $target, nav: .favorites, copies: { true }) { p in m.perform(.favorite, p) })
                    row(.recents, "clock"); row(.birthdays, "birthday.cake")
                    Button { m.openClean() } label: { face(L.t("nav.clean"), "wand.and.stars", nil, false) }.buttonStyle(.plain)
                    head("nav.lists", "nav.newList") { m.sheet = .newList }
                    ForEach(m.book.groups.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { g in
                        row(.group(g.id), "list.bullet").help(accounts > 1 ? m.title(.account(g.account)) : g.name)
                            .onDrop(of: [.contactCard], delegate: CardDrop(target: $target, nav: .group(g.id), copies: { m.currentGroup == nil || NSEvent.modifierFlags.contains(.option) }) { p in m.assign(p, to: g, keep: NSEvent.modifierFlags.contains(.option)) })
                            .contextMenu {
                            Menu(L.t("nav.mergeWith")) { ForEach(m.book.groups.filter { $0.id != g.id }) { o in Button("\(o.name) (\(m.title(.account(o.account))), \(o.members.count))") { m.merge(g, into: o) } } }.disabled(m.book.groups.count < 2)
                        }
                    }
                    head("nav.smart", "nav.newSmart") { m.sheet = .smart }
                    ForEach(m.local.smart) { s in
                        row(.smart(s.id), "bolt").contextMenu { Button(L.t("nav.deleteSmart")) { if m.nav == .smart(s.id) { m.go(.all) }; m.local.smart.removeAll { $0.id == s.id } } }
                    }
                    head("nav.accounts", nil) {}
                    ForEach(m.book.accounts) { row(.account($0.id), "cloud") }
                }
            }.scrollIndicators(.never)
            summary.padding(.top, 8)
        }.padding(10).frame(maxHeight: .infinity).panel()
    }
    private var accounts: Int { m.book.accounts.count }
    private func head(_ k: String, _ plus: String?, _ add: @escaping () -> Void) -> some View {
        HStack { Text(L.t(k)).f(11, .semibold).foregroundStyle(Socle.C.textMuted).frame(minHeight: 24); Spacer(); if let plus { Button(action: add) { Image(systemName: "plus").font(.system(size: 12)).foregroundStyle(Socle.C.text).frame(width: 24, height: 24).contentShape(Rectangle()) }.buttonStyle(.plain).help(L.t(plus)).accessibilityLabel(L.t(plus)) } }
            .padding(.leading, 10).frame(minHeight: 32, alignment: .bottom)
    }
    private func row(_ n: Nav, _ icon: String) -> some View {
        let on = m.query.isEmpty && m.nav == n
        return Button { withAnimation(m.animated ? .spring(duration: 0.34, bounce: 0.15) : nil) { m.go(n) } } label: { face(m.title(n), icon, m.people(in: n).count, on) }.buttonStyle(.plain)
            .overlay { if target == n { RoundedRectangle(cornerRadius: R.row, style: .continuous).strokeBorder(Socle.C.accent, lineWidth: 2).allowsHitTesting(false) } }.accessibilityAddTraits(on ? .isSelected : [])
    }
    private func face(_ t: String, _ icon: String, _ count: Int?, _ on: Bool) -> some View {
        HoverRow { over in
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 13)).frame(width: 16)
                Text(t).f(13, on ? .semibold : .regular).lineLimit(m.settings.textSize > 1 ? 2 : 1).help(t); Spacer(minLength: 4)
                if let count { Text("\(count)").f(12).monospacedDigit().foregroundStyle(on ? Socle.C.text : Socle.C.textMuted) }
            }.foregroundStyle(on ? Socle.C.textStrong : Socle.C.text).padding(.horizontal, 10).frame(minHeight: 30)
                .background { if on { RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(Socle.C.surfaceSelected).matchedGeometryEffect(id: "pastille", in: ns) } else if over { RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(Socle.C.surfaceHover) } }
        }
    }
    private var summary: some View {
        VStack(spacing: 2) {
            if let p = m.soon(60).first, let n = p.daysToBirthday(from: m.now()) {
                Text(p.name).f(13, .bold).foregroundStyle(Socle.C.textStrong).lineLimit(1)
                Text(L.t("sum.birthday", m.inDays(n))).f(12).foregroundStyle(Socle.C.text).multilineTextAlignment(.center)
                Button(L.t("sum.button")) { m.query = "message \(p.name) \(L.t("sum.text"))"; m.focusTick += 1 }.buttonStyle(Pill(fill: Socle.C.controlHover)).padding(.top, 6)
            } else { Text(L.t("sum.none")).f(12).foregroundStyle(Socle.C.text).multilineTextAlignment(.center) }
        }.frame(maxWidth: .infinity).padding(12).background(RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(Socle.C.control))
    }
}
struct HoverRow<C: View>: View {
    @State private var over = false
    @ViewBuilder let content: (Bool) -> C
    var body: some View { content(over).contentShape(Rectangle()).onHover { over = $0 } }
}

struct CommandBar: View {
    @ObservedObject var m = AppModel.shared
    let pop: Bool
    @FocusState private var focus: Bool
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(Socle.C.text)
                TextField("", text: $m.query, prompt: Text(L.t(pop ? "ph.pop" : "ph.window")).foregroundColor(Socle.C.textMuted)).textFieldStyle(.plain).f(16).foregroundStyle(Socle.C.textStrong)
                    .focused($focus).onSubmit { m.validate(pop: pop); focus = true }.accessibilityLabel(L.t("ph.pop")).disabled(!pop && m.sheet != nil)
                if !m.query.isEmpty { Button { m.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Socle.C.textMuted) }.buttonStyle(.plain).accessibilityLabel(L.t("cancel")) }
            }.padding(.horizontal, 14).frame(minHeight: 44).background(RoundedRectangle(cornerRadius: R.field, style: .continuous).fill(Socle.C.bgSunken))
                .overlay { if focus && !m.preview { RoundedRectangle(cornerRadius: R.field, style: .continuous).strokeBorder(Socle.C.focusRing, lineWidth: 2) } }
            HStack(spacing: 8) { under }.frame(minHeight: 30)
        }.padding(12).onChange(of: m.focusTick) { if pop || m.sheet == nil { focus = true } }.onChange(of: m.sheet) { if m.sheet != nil { focus = false } }.onAppear { if pop { focus = true } }
    }
    private func strong(_ s: String) -> Text { Text(s).bold().foregroundColor(Socle.C.textStrong) }
    @ViewBuilder private var under: some View {
        if m.query.isEmpty {
            Text(L.t("try")).f(12).foregroundStyle(Socle.C.textMuted)
            let names = (m.people(in: .favorites) + m.visible).filter { !$0.given.isEmpty && !$0.phones.isEmpty }.map(\.given)
            let first = names.first ?? "Camille", second = names.first { $0 != first } ?? "Léa"
            ForEach(pop ? [L.t("ex.call", first)] : [L.t("ex.call", first), L.t("ex.msg", second), L.t("ex.new")], id: \.self) { x in Button(x) { m.query = x; m.focusTick += 1 }.buttonStyle(Pill()) }
            Spacer(minLength: 0)
        } else {
            let (t, b) = proposal
            t.f().foregroundStyle(Socle.C.text).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            if let b { Button(L.t(b)) { m.validate(pop: pop) }.buttonStyle(Pill(primary: true)).fixedSize() }
        }
    }
    private var proposal: (Text, String?) {
        switch m.command {
        case .none: return (Text(""), nil)
        case .askWho(let a): return (Text(L.t("u.who", L.t("do.\(a.rawValue)"))), nil)
        case .nobody: return (Text(L.t("u.nobody")), nil)
        case .find(let h): return (Text(L.t("u.found", String(h.count))), "go.open")
        case .act(let a, let first, let rest, let all):
            let p = all.first { $0.id == m.selected } ?? first          // ↑ ↓ changent de destinataire
            if m.confirming == p.id { return (strong(L.t("u.confirm", p.name)), "go.ok") }
            let v = Actions.value(a, p)
            if v == nil && a != .favorite { return (Text(L.t("u.missing", p.name)), nil) }
            let tail = !rest.isEmpty && (a == .message || a == .mail) ? "« \(rest) »" : v ?? ""
            return (strong("\(L.t("do.\(a.rawValue)")) \(p.name)") + Text("  \(tail)"), "go.ok")
        case .create(let p): return (strong(L.t("u.new", p.name)) + Text("  " + (p.phones + p.emails).map(\.value).filter { $0 != p.name }.joined(separator: ", ")), "go.create")
        case .complete(let p, let a, let b): return (strong(L.t("u.complete", p.name)) + Text("  " + [a, b].filter { !$0.isEmpty }.joined(separator: ", ")), "go.add")
        }
    }
}

struct PeopleList: View {
    @ObservedObject var m = AppModel.shared
    let pop: Bool
    var body: some View {
        let list = m.listing
        if list.isEmpty {
            Text(L.t({ if case .create = m.command { return "empty.create" }; return "empty.none" }())).f().foregroundStyle(Socle.C.textMuted).multilineTextAlignment(.center).padding(.vertical, 28).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            ScrollView { LazyVStack(spacing: 0) { ForEach(list) { PersonRow(p: $0, sub: m.query.isEmpty && m.nav == .birthdays ? m.when($0) : nil, pop: pop) } }.padding(.bottom, 6) }
        }
    }
}
struct PersonRow: View {
    @ObservedObject var m = AppModel.shared
    let p: Person; var sub: String?; let pop: Bool
    var body: some View {
        let on = !pop && m.selected == p.id
        HoverRow { over in
            HStack(spacing: 10) {
                Avatar(p: p)
                VStack(alignment: .leading, spacing: 0) {
                    Text(p.name).f(13, .semibold).foregroundStyle(Socle.C.textStrong).lineLimit(1).help(p.name)
                    let s = sub ?? p.subtitle
                    if !s.isEmpty { Text(s).f(12).foregroundStyle(on ? Socle.C.text : Socle.C.textMuted).lineLimit(1) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if over && m.settings.quick {
                    HStack(spacing: 4) { ForEach([Act.call, .message, .mail], id: \.self) { a in if Actions.value(a, p) != nil { Button { m.perform(a, p) } label: { Image(systemName: icon(a)) }.buttonStyle(Square()).accessibilityLabel("\(L.t("do.\(a.rawValue)")) \(p.name)") } } }
                }
            }.padding(.horizontal, 10).frame(minHeight: 48)
                .background(RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(on ? Socle.C.surfaceSelected : over ? Socle.C.surfaceHover : .clear))
        }.onTapGesture { m.open(p, pop: pop) }.accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityAction { m.open(p, pop: pop) }
            .modifier(CardActions(p: p, on: !pop))
    }
}
/// Dans la fenêtre : la ligne se glisse vers une liste, et son menu propose les mêmes gestes.
struct CardActions: ViewModifier {
    @ObservedObject var m = AppModel.shared
    let p: Person, on: Bool
    func body(content: Content) -> some View {
        if on {
            content.onDrag {
                m.dragged = p
                let i = NSItemProvider(), id = Data(p.id.utf8)
                i.registerDataRepresentation(forTypeIdentifier: UTType.contactCard.identifier, visibility: .ownProcess) { $0(id, nil); return nil }
                return i
            } preview: {
                HStack(spacing: 8) { Avatar(p: p, size: 24); Text(p.name).f(13, .semibold).foregroundStyle(Socle.C.textStrong) }.padding(.horizontal, 10).padding(.vertical, 6).background(RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(Socle.C.surfaceSelected))
            }.contextMenu {
                let here = m.currentGroup
                Menu(L.t("card.addTo")) { ForEach(m.book.groups.filter { !$0.members.contains(p.id) }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { g in Button(m.book.accounts.count > 1 ? "\(g.name) (\(m.title(.account(g.account))))" : g.name) { m.assign(p, to: g, keep: true) } } }.disabled(m.book.groups.allSatisfy { $0.members.contains(p.id) })
                if let here, here.members.contains(p.id) { Button(L.t("card.takeOut", here.name)) { m.takeOut(p, of: here) } }
                Divider()
                Button(L.t("edit")) { m.open(p); m.sheet = .edit(p) }
                Button(L.t("edit.delete"), role: .destructive) { m.remove(p) }
            }
        } else { content }
    }
}
func icon(_ a: Act) -> String { switch a { case .call: "phone"; case .message: "bubble.left"; case .mail: "envelope"; case .facetime: "video"; case .map: "mappin"; case .copy: "square.on.square"; case .favorite: "star" } }

struct CardView: View {
    @ObservedObject var m = AppModel.shared
    let p: Person; let pop: Bool
    var body: some View {
        let fav = m.local.favorites.contains(p.id)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                Avatar(p: p, size: 64)
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.name).f(20, .bold).foregroundStyle(Socle.C.textStrong).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    if !p.role.isEmpty { Text(p.role).f().foregroundStyle(Socle.C.textMuted).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 6) {
                    Button { m.toggleFavorite(p) } label: { Image(systemName: fav ? "star.fill" : "star") }.buttonStyle(Square()).help(L.t(fav ? "fav.remove" : "fav.add")).accessibilityLabel(L.t(fav ? "fav.remove" : "fav.add"))
                    if !pop { Button { m.sheet = .edit(p) } label: { Image(systemName: "pencil") }.buttonStyle(Square()).help(L.t("edit")).accessibilityLabel(L.t("edit")) }
                    }
                    if !pop { Button { m.remove(p) } label: { Image(systemName: "trash") }.buttonStyle(Square()).help(L.t("edit.delete")).accessibilityLabel(L.t("edit.delete")) }
                }.frame(maxHeight: .infinity, alignment: .top)
            }.fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { ForEach([Act.call, .message, .mail, .facetime, .map], id: \.self) { big($0) } }.padding(.top, 16).padding(.bottom, 10)
            ForEach(p.phones) { v in line(L.t("f.phone"), v.value) { m.perform(.call, p, value: v.value) } }
            ForEach(p.emails) { v in line(L.t("f.email"), v.value) { m.perform(.mail, p, value: v.value) } }
            ForEach(p.addresses) { a in line(L.t("f.address"), a.line) }
            if p.day != nil { line(L.t("f.birthday"), m.when(p)) }
            ForEach(p.relations) { v in line(L.t("f.relation"), v.value) }
            line(L.t("f.account"), (p.accounts.map { m.title(.account($0)) } + m.lists(of: p)).joined(separator: ", "))
            HStack { Text(L.t("notes")).f(13, .bold).foregroundStyle(Socle.C.textStrong); Spacer(); Button { stamp() } label: { Label(L.t("notes.stamp"), systemImage: "clock") }.buttonStyle(Pill()) }.padding(.top, 14).padding(.bottom, 6)
            TextField("", text: note, prompt: Text(L.t("notes.ph")).foregroundColor(Socle.C.textMuted), axis: .vertical).textFieldStyle(.plain).f().foregroundStyle(Socle.C.text).lineLimit(pop ? 2...6 : 4...14)
                .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, maxHeight: pop ? nil : .infinity, alignment: .topLeading).background(RoundedRectangle(cornerRadius: R.panel, style: .continuous).fill(Socle.C.bgSunken)).accessibilityLabel(L.t("notes"))
        }.id(p.id)
    }
    private var note: Binding<String> { Binding { m.local.notes[p.id] ?? "" } set: { m.local.notes[p.id] = $0.isEmpty ? nil : $0 } }
    private func stamp() {
        let f = DateFormatter(); f.dateFormat = "dd/MM/yyyy"
        let old = m.local.notes[p.id] ?? ""
        m.local.notes[p.id] = f.string(from: m.now()) + (L.code == "fr" ? " : " : ": ") + (old.isEmpty ? "" : "\n" + old)
    }
    private func big(_ a: Act) -> some View {
        Button { m.perform(a, p) } label: { Tile(icon: icon(a), text: L.t("b.\(a.rawValue)"), size: pop ? 11 : 12) }.buttonStyle(.plain).disabled(Actions.value(a, p) == nil).opacity(Actions.value(a, p) == nil ? 0.4 : 1)
    }
    private func line(_ l: String, _ v: String, _ go: (() -> Void)? = nil) -> some View {
        HStack(spacing: 0) {
            Text(l).f(12).foregroundStyle(Socle.C.textMuted).frame(width: 104, alignment: .leading)
            Group { if let go { Button(action: go) { Text(v).f().foregroundStyle(Socle.C.accentText) }.buttonStyle(.plain) } else { Text(v).f().foregroundStyle(Socle.C.text).textSelection(.enabled) } }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            Button { m.copy(v) } label: { Image(systemName: "square.on.square") }.buttonStyle(Square(plain: true)).accessibilityLabel(L.t("copy", l))
        }.padding(.vertical, 2.5).frame(minHeight: 34).overlay(alignment: .bottom) { Rectangle().fill(Socle.C.border).frame(height: 1) }
    }
}
struct Tile: View {
    let icon: String, text: String, size: CGFloat
    var body: some View { HoverRow { over in VStack(spacing: 4) { Image(systemName: icon).font(.system(size: 14)).frame(height: 16); Text(text).f(size).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(Socle.C.text).frame(maxWidth: .infinity, minHeight: 52).background(RoundedRectangle(cornerRadius: R.button, style: .continuous).fill(over ? Socle.C.controlHover : Socle.C.control)) } }
}

struct Welcome: View {
    @ObservedObject var m = AppModel.shared
    var body: some View {
        let denied = m.access == .denied || m.access == .restricted
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 84, height: 84)
            Text(branded: L.t("first.title")).f(24, .bold).foregroundStyle(Socle.C.textStrong)
            Text(L.t(denied ? "first.denied" : "first.text")).f(14).foregroundStyle(Socle.C.textMuted).multilineTextAlignment(.center).frame(maxWidth: 430)
            Button(L.t(denied ? "first.open" : "first.button")) { if denied { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Contacts")!) } else { m.askAccess() } }.buttonStyle(Pill(primary: true)).controlSize(.large)
            if !denied { Text(L.t("first.note")).f(12).foregroundStyle(Socle.C.textMuted) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PopView: View {
    @ObservedObject var m = AppModel.shared
    var body: some View {
        VStack(spacing: 0) {
            if m.hasAccess {
                CommandBar(pop: true).background(Socle.C.surface).overlay(alignment: .bottom) { Rectangle().fill(Socle.C.border).frame(height: 1) }
                if !m.query.isEmpty { PeopleList(pop: true).padding(8) }
                else if let p = m.person(m.popPerson) {
                    ScrollView { VStack(alignment: .leading, spacing: 12) { Button { m.popPerson = nil } label: { Label(L.t("back"), systemImage: "chevron.left") }.buttonStyle(Pill()); CardView(p: p, pop: true) }.padding(.horizontal, 18).padding(.vertical, 14) }.background(Socle.C.surface)
                } else { home }
            } else { Welcome().padding(20) }
            Spacer(minLength: 0)
            HStack {
                Button(L.t("pop.open")) { Presence.shared.closePanel(); AppDelegate.shared?.showMain() }.buttonStyle(Pill()); Spacer()
                Button { Presence.shared.closePanel(); m.sheet = .settings; AppDelegate.shared?.showMain() } label: { Label(L.t("settings"), systemImage: "slider.horizontal.3") }.buttonStyle(Pill())
            }.padding(.horizontal, 12).padding(.vertical, 8).background(Socle.C.surface).overlay(alignment: .top) { Rectangle().fill(Socle.C.border).frame(height: 1) }
        }.frame(width: 400, height: 660).background(Socle.C.bg).overlay(alignment: .bottom) { Messages().padding(.bottom, 60) }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Socle.C.border, lineWidth: 1).allowsHitTesting(false)).id(L.code)
    }
    private func head(_ k: String) -> some View { Text(L.t(k)).f(11, .semibold).foregroundStyle(Socle.C.textMuted).padding(EdgeInsets(top: 12, leading: 10, bottom: 5, trailing: 10)).frame(maxWidth: .infinity, alignment: .leading) }
    private var home: some View {
        ScrollView {
            VStack(spacing: 0) {
                let fav = m.people(in: .favorites), soon = m.soon(14), rec = m.people(in: .recents)
                if !fav.isEmpty {
                    head("nav.fav")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                        ForEach(fav.prefix(8)) { p in Button { m.open(p, pop: true) } label: { HoverRow { over in VStack(spacing: 6) { Avatar(p: p, size: 44); Text(p.given.isEmpty ? p.name : p.given).f().foregroundStyle(Socle.C.text).lineLimit(1) }.padding(.vertical, 8).frame(maxWidth: .infinity).background(RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(over ? Socle.C.surfaceHover : .clear)) } }.buttonStyle(.plain) }
                    }
                }
                if !soon.isEmpty { head("pop.soon"); ForEach(soon.prefix(5)) { PersonRow(p: $0, sub: m.when($0), pop: true) } }
                if !rec.isEmpty { head("nav.recent"); ForEach(rec.prefix(3)) { PersonRow(p: $0, pop: true) } }
                if fav.isEmpty && soon.isEmpty && rec.isEmpty { head("nav.all"); ForEach(m.visible.prefix(12)) { PersonRow(p: $0, pop: true) } }
            }.padding(EdgeInsets(top: 4, leading: 8, bottom: 8, trailing: 8))
        }
    }
}

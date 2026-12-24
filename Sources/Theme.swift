// mCONTACTS : Flat Round, mesures et couleurs de la maquette validée (arrondi 14).
import AppKit
import SwiftUI

enum Brand {
    static let name = "mCONTACTS"
    static let color = Socle.dynamic(dark: (0.941, 0.396, 0.584, 1), light: (0.761, 0.145, 0.361, 1))   // framboise de l'icône
}
enum R { static let panel: CGFloat = 14, button: CGFloat = 9, field: CGFloat = 18, row: CGFloat = 10.5, sheet: CGFloat = 26 }
extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let pastel = Color(hex: 0x84c2ff), ink = Color(hex: 0x043b73)
}
private let pastels: [(Color, Color)] = [(0xaeaef2, 0x2a2967), (0xffcf84, 0x734804), (0xffa29c, 0x731f1a), (0x98d8e3, 0x164f5a), (0xdfacf8, 0x56286d), (0x98e8ac, 0x165e28), (0x84c2ff, 0x043b73)].map { (Color(hex: $0), Color(hex: $1)) }

struct Typeface: ViewModifier {
    @ObservedObject var m = AppModel.shared
    let size: CGFloat, weight: Font.Weight
    func body(content: Content) -> some View {
        let s = size * m.settings.textSize
        return content.font(m.settings.legible && Fonts.legible ? .custom(Fonts.family, fixedSize: s).weight(weight) : .system(size: s, weight: weight))
    }
}
extension View {
    func f(_ size: CGFloat = 13, _ w: Font.Weight = .regular) -> some View { modifier(Typeface(size: size, weight: w)) }
    func panel(_ r: CGFloat = R.panel) -> some View {
        background(RoundedRectangle(cornerRadius: r, style: .continuous).fill(Socle.C.surface))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Socle.C.border, lineWidth: 1).allowsHitTesting(false))
    }
}

struct Pill: ButtonStyle {
    var primary = false, danger = false, fill: Color? = nil
    func makeBody(configuration c: Configuration) -> some View { Face(c: c, primary: primary, danger: danger, fill: fill) }
    private struct Face: View {
        let c: Configuration, primary: Bool, danger: Bool, fill: Color?
        @State private var over = false
        @Environment(\.isEnabled) private var on
        var body: some View {
            c.label.f(13, primary ? .semibold : .regular).lineLimit(2).multilineTextAlignment(.center)
                .foregroundStyle(primary ? Color.ink : danger ? Socle.dynamic(dark: (1, 0.635, 0.612, 1), light: (0.62, 0.173, 0.106, 1)) : Socle.C.text)
                .padding(.horizontal, 12).frame(minHeight: 28)
                .background(RoundedRectangle(cornerRadius: R.button, style: .continuous).fill(primary ? Color.pastel : over || c.isPressed ? Socle.C.controlHover : fill ?? Socle.C.control))
                .opacity(!on ? 0.4 : c.isPressed ? 0.8 : 1).contentShape(Rectangle()).onHover { over = $0 }
        }
    }
}
struct Square: ButtonStyle {
    var plain = false
    func makeBody(configuration c: Configuration) -> some View { Face(c: c, plain: plain) }
    private struct Face: View {
        let c: Configuration, plain: Bool
        @State private var over = false
        var body: some View {
            c.label.font(.system(size: 13)).foregroundStyle(plain ? Socle.C.textMuted : Socle.C.text).frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: R.button, style: .continuous).fill(over ? (plain ? Socle.C.surfaceHover : Socle.C.controlHover) : plain ? .clear : Socle.C.control))
                .opacity(c.isPressed ? 0.8 : 1).contentShape(Rectangle()).onHover { over = $0 }
        }
    }
}
struct Avatar: View {
    let p: Person; var size: CGFloat = 34
    static let cache = NSCache<NSData, NSImage>()
    var body: some View {
        // Teinte stable : tirée du nom, pas de la position dans la liste.
        let c = pastels[Int(p.name.unicodeScalars.reduce(UInt32(7)) { $0 &* 31 &+ $1.value } % 7)]
        ZStack {
            if let i = image { Image(nsImage: i).resizable().scaledToFill() }
            else { c.0; Text(p.initials).font(.system(size: size >= 60 ? 21 : size >= 44 ? 14 : 12, weight: .semibold)).foregroundStyle(c.1) }
        }.frame(width: size, height: size).clipShape(Circle()).accessibilityHidden(true)
    }
    private var image: NSImage? {
        guard let d = p.thumb else { return nil }
        if let i = Self.cache.object(forKey: d as NSData) { return i }
        guard let i = NSImage(data: d) else { return nil }
        Self.cache.setObject(i, forKey: d as NSData); return i
    }
}
struct Switch: View {
    @Binding var on: Bool; let label: String
    var body: some View {
        Button { on.toggle() } label: {
            Capsule().fill(on ? Socle.dynamic(dark: (0.518, 0.761, 1, 1), light: (0.012, 0.412, 0.631, 1)) : Socle.C.controlHover).frame(width: 38, height: 22)
                .overlay(alignment: on ? .trailing : .leading) { Circle().fill(on ? Socle.dynamic(dark: (0.016, 0.231, 0.451, 1), light: (1, 1, 1, 1)) : Socle.C.textStrong).frame(width: 16, height: 16).padding(3) }
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityValue(on ? "1" : "0").accessibilityAddTraits(.isToggle)
    }
}
struct Segments<T: Hashable>: View {
    let items: [(T, String)]; @Binding var pick: T
    var enabled: (T) -> Bool = { _ in true }
    @Namespace private var ns
    @ObservedObject var m = AppModel.shared
    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0) { v, t in
                Button { withAnimation(m.animated ? .spring(duration: 0.34, bounce: 0.15) : nil) { pick = v } } label: {
                    Text(t).f(13, v == pick ? .semibold : .regular).foregroundStyle(v == pick ? Socle.C.textStrong : Socle.C.textMuted).lineLimit(1).fixedSize()
                        .padding(.horizontal, 12).frame(minHeight: 24)
                        .background { if v == pick { Capsule().fill(Socle.C.surfaceSelected).matchedGeometryEffect(id: "pastille", in: ns) } }
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(!enabled(v)).opacity(enabled(v) ? 1 : 0.4).accessibilityAddTraits(v == pick ? .isSelected : [])
            }
        }.padding(3).background(Capsule().fill(Socle.C.bgSunken))
    }
}
struct Choice<T: Hashable>: View {
    let items: [(T, String)]; @Binding var pick: T; var width: CGFloat? = 210
    var body: some View {
        Menu { ForEach(items, id: \.0) { v, t in Button { pick = v } label: { if v == pick { Label(t, systemImage: "checkmark") } else { Text(t) } } } } label: {
            HStack { Text(items.first { $0.0 == pick }?.1 ?? "").f().foregroundStyle(Socle.C.textStrong).lineLimit(1); Spacer(minLength: 4); Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Socle.C.textMuted) }
                .padding(.horizontal, 12).frame(minHeight: 30).background(Capsule().fill(Socle.C.bgSunken)).contentShape(Rectangle())
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).frame(width: width)
    }
}
struct Field: View {
    let label: String; @Binding var text: String; var prompt = "", first = false
    @FocusState private var focus: Bool
    var body: some View {
        TextField("", text: $text, prompt: Text(prompt).foregroundColor(Socle.C.textMuted)).textFieldStyle(.plain).f().foregroundStyle(Socle.C.textStrong).focused($focus)
            .padding(.horizontal, 12).frame(minHeight: 30).background(Capsule().fill(Socle.C.bgSunken))
            .overlay { if focus { Capsule().strokeBorder(Socle.C.focusRing, lineWidth: 2) } }.accessibilityLabel(label).onAppear { if first && !AppDelegate.isCapture { DispatchQueue.main.async { focus = true } } }
    }
}
struct Block<C: View>: View {
    @ViewBuilder let content: C
    var body: some View { VStack(spacing: 0) { content }.padding(.horizontal, 14).background(RoundedRectangle(cornerRadius: R.panel, style: .continuous).fill(Socle.C.bg)) }
}
struct Line<C: View>: View {
    var label = "", note = "", last = false, small = false
    @ViewBuilder let content: C
    var body: some View {
        HStack(spacing: 12) {
            if !label.isEmpty {
                VStack(alignment: .leading, spacing: 1) { Text(label).f(small ? 12 : 13).foregroundStyle(small ? Socle.C.textMuted : Socle.C.text); if !note.isEmpty { Text(note).f(12).foregroundStyle(Socle.C.textMuted) } }
                    .fixedSize(horizontal: false, vertical: true).frame(width: small ? 116 : nil, alignment: .leading)
                if !small { Spacer(minLength: 8) }
            }
            content
        }.padding(.vertical, 5).frame(minHeight: 42).overlay(alignment: .bottom) { if !last { Rectangle().fill(Socle.C.border).frame(height: 1) } }
    }
}
struct Check: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.width * 0.33, y: r.height * 0.51)); p.addLine(to: CGPoint(x: r.width * 0.455, y: r.height * 0.635)); p.addLine(to: CGPoint(x: r.width * 0.675, y: r.height * 0.385)); return p } }
/// La coche se dessine une fois, puis reste immobile.
struct DrawnCheck: View {
    @State private var ring = 0.0
    @State private var tick = 0.0
    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: ring).stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round)).rotationEffect(.degrees(-90)).padding(2)
            Check().trim(from: 0, to: tick).stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }.frame(width: 16, height: 16).foregroundStyle(Socle.dynamic(dark: (0.596, 0.91, 0.675, 1), light: (0.153, 0.376, 0.22, 1)))
            .onAppear { let a = AppModel.shared.animated; withAnimation(a ? .easeOut(duration: 0.42) : nil) { ring = 1 }; withAnimation(a ? .easeOut(duration: 0.3).delay(0.23) : nil) { tick = 1 } }
    }
}

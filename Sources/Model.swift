// mCONTACTS : données, indépendantes du framework Contacts pour rester testables.
import Foundation

func fold(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en")).trimmingCharacters(in: .whitespacesAndNewlines) }
func squeeze(_ s: String) -> String { s.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ") }

struct Val: Codable, Hashable, Identifiable { var id = UUID().uuidString; var label = ""; var value = "" }
struct Addr: Codable, Hashable, Identifiable {
    var id = UUID().uuidString; var label = "", street = "", zip = "", city = "", country = ""
    var line: String { [street.replacingOccurrences(of: "\n", with: ", "), squeeze("\(zip) \(city)"), country].filter { !$0.isEmpty }.joined(separator: ", ") }
}
struct Account: Codable, Hashable, Identifiable { var id: String; var name: String }
struct ContactGroup: Codable, Hashable, Identifiable { var id: String; var name: String; var account: String; var members: [String] }

struct Person: Codable, Hashable, Identifiable {
    var id = UUID().uuidString
    var given = "", family = "", nickname = "", org = "", job = ""
    var phones: [Val] = [], emails: [Val] = [], addresses: [Addr] = [], relations: [Val] = []
    var day: Int?, month: Int?, year: Int?
    var accounts: [String] = []
    var thumb: Data?

    var fullName: String { squeeze("\(given) \(family)") }
    var name: String { !fullName.isEmpty ? fullName : !org.isEmpty ? org : !nickname.isEmpty ? nickname : phones.first?.value ?? emails.first?.value ?? "?" }
    var role: String { [job, fullName.isEmpty ? "" : org].filter { !$0.isEmpty }.joined(separator: ", ") }
    var subtitle: String { !role.isEmpty ? role : phones.first?.value ?? emails.first?.value ?? "" }
    var initials: String {
        let w = [given, family].compactMap { $0.first }.map { String($0).uppercased() }
        return w.isEmpty ? String(name.prefix(1)).uppercased() : w.joined()
    }
    var isBlank: Bool { fullName.isEmpty && org.isEmpty && nickname.isEmpty && phones.isEmpty && emails.isEmpty && addresses.isEmpty }
    var haystack: String { fold([fullName, nickname, org, job, phones.map { $0.value + " " + Phone.digits($0.value) }.joined(separator: " "), emails.map(\.value).joined(separator: " "), addresses.map(\.line).joined(separator: " ")].joined(separator: " ")) }

    /// Jours avant le prochain anniversaire (0 : aujourd'hui).
    func daysToBirthday(from now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let day, let month else { return nil }
        let today = calendar.startOfDay(for: now), y = calendar.component(.year, from: today)
        for n in y...(y + 1) {
            // Né un 29 février : fêté le 28 les années ordinaires.
            let leap = n % 4 == 0 && (n % 100 != 0 || n % 400 == 0)
            let d = month == 2 && day == 29 && !leap ? 28 : day
            if let date = calendar.date(from: DateComponents(year: n, month: month, day: d)), date >= today { return calendar.dateComponents([.day], from: today, to: date).day }
        }
        return nil
    }
}

struct Book: Codable { var accounts: [Account] = [], groups: [ContactGroup] = [], people: [Person] = [] }

enum Phone {
    static func digits(_ s: String) -> String { String(s.filter { ("0"..."9").contains($0) || $0 == "+" }) }
    /// Clé de comparaison : 06…, +33 6… et 0033 6… désignent la même ligne.
    static func key(_ s: String, code: String = "33") -> String {
        var d = digits(s)
        if d.hasPrefix("00") { d = "+" + d.dropFirst(2) }
        if d.hasPrefix("+") { return d.hasPrefix("+\(code)0") ? "+\(code)" + d.dropFirst(code.count + 2) : d }
        if d.hasPrefix("0"), d.count >= 9 { return "+\(code)" + d.dropFirst() }
        return d
    }
    /// Remet des espaces entre les paires d'un numéro français ; les chiffres ne changent jamais.
    static func pretty(_ s: String) -> String {
        guard s.allSatisfy({ $0.isNumber || " .-\u{00a0}".contains($0) }) else { return s }
        let d = digits(s)
        guard d.count == 10, d.hasPrefix("0"), !d.hasPrefix("00") else { return s }
        return stride(from: 0, to: 10, by: 2).map { i in let a = d.index(d.startIndex, offsetBy: i); return String(d[a..<d.index(a, offsetBy: 2)]) }.joined(separator: " ")
    }
}

struct Rule: Codable, Hashable, Identifiable {
    enum Field: String, Codable, CaseIterable { case name, company, email, phone, address, notes, list }
    var id = UUID().uuidString; var field = Field.name; var contains = true; var value = ""
}
struct SmartList: Codable, Hashable, Identifiable {
    var id = UUID().uuidString; var name = ""; var any = false; var rules: [Rule] = [Rule()]
    func matches(_ p: Person, note: String, lists: [String]) -> Bool {
        let tests = rules.map { r -> Bool in
            let text: String
            switch r.field {
            case .name: text = p.name + " " + p.nickname
            case .company: text = p.org + " " + p.job
            case .email: text = p.emails.map(\.value).joined(separator: " ")
            case .phone: text = p.phones.map { $0.value + " " + Phone.digits($0.value) }.joined(separator: " ")
            case .address: text = p.addresses.map(\.line).joined(separator: " ")
            case .notes: text = note
            case .list: text = lists.joined(separator: " ")
            }
            // Valeur vide : « contient » laisse tout passer, « ne contient pas » demande un champ vide.
            if fold(r.value).isEmpty { return r.contains || fold(text).isEmpty }
            return fold(text).contains(fold(r.value)) == r.contains
        }
        return any ? tests.contains(true) : !tests.contains(false)
    }
}

// mCONTACTS : comprend la saisie (chercher, agir, créer, compléter). Fonction pure ; rien ne s'exécute ici.
import Foundation

enum Act: String, Codable, CaseIterable { case call, message, mail, facetime, map, copy, favorite }

enum Command: Equatable {
    case none
    case find([Person])
    case askWho(Act)
    case act(Act, Person, rest: String, matches: [Person])
    case nobody
    case create(Person)
    case complete(Person, phone: String, email: String)
}

enum CommandParser {
    /// Verbes des quatre langues : on peut écrire dans n'importe laquelle.
    static let verbs: [String: Act] = {
        let all: [Act: String] = [
            .call: "appeler appelle appel tel telephoner call dial phone llamar llama chiama chiamare telefona",
            .message: "message msg sms texto text txt mensaje messaggio",
            .mail: "mail email e-mail ecrire correo scrivi",
            .facetime: "facetime ft",
            .map: "itineraire aller map maps directions route ruta mappa",
            .copy: "copier copie copy copiar copia",
            .favorite: "favori favorite fav star favorito preferito"]
        var out: [String: Act] = [:]
        for (a, words) in all { for w in words.split(separator: " ") { out[String(w)] = a } }
        return out
    }()
    static func matches(_ q: String, in people: [Person]) -> [Person] {
        let words = fold(q).split(separator: " ").map(String.init)
        return people.filter { let h = $0.haystack; return words.allSatisfy { h.contains($0) } }
    }
    static func nameParts(_ p: Person) -> [String] { fold([p.given, p.family, p.nickname, p.org].joined(separator: " ")).split(whereSeparator: { " -'’".contains($0) }).map(String.init) }
    static func firstMatch(_ pattern: String, _ s: String) -> String { s.range(of: pattern, options: .regularExpression).map { String(s[$0]) } ?? "" }

    static func parse(_ text: String, in people: [Person], code: String = "33") -> Command {
        let q = squeeze(text)
        guard !q.isEmpty else { return .none }
        let words = q.split(separator: " ").map(String.init)
        if let act = verbs[fold(words[0])] {
            let rest = Array(words.dropFirst())
            if rest.isEmpty { return .askWho(act) }
            var found: [Person] = [], used = 0
            for n in 1...rest.count {
                let part = rest.prefix(n).map(fold)
                let hits = people.filter { p in let names = nameParts(p); return part.allSatisfy { w in let bits = w.split(whereSeparator: { "-'’".contains($0) }); return !bits.isEmpty && bits.allSatisfy { b in names.contains { $0.hasPrefix(b) } } } }
                if hits.isEmpty { break }
                found = hits; used = n
            }
            guard !found.isEmpty else { return .nobody }
            // Un mot entier passe devant un début de mot : « Marc » avant « Marchand ».
            let part = rest.prefix(used).map(fold)
            func score(_ p: Person) -> Int { let names = nameParts(p); return part.filter { names.contains($0) }.count }
            let sorted = found.enumerated().sorted { (score($0.element), $1.offset) > (score($1.element), $0.offset) }.map(\.element)
            return .act(act, sorted[0], rest: rest.dropFirst(used).joined(separator: " "), matches: sorted)
        }
        let email = firstMatch(#"[^\s@<>,;]+@[^\s@<>,;]+\.[A-Za-z]{2,}"#, q)
        let phone = firstMatch(#"(?:\+\d{1,3}|0)[\d .()-]{7,}\d"#, email.isEmpty ? q : q.replacingOccurrences(of: email, with: ""))
        if !email.isEmpty || !phone.isEmpty {
            var name = q
            for part in [email, phone] where !part.isEmpty { name = name.replacingOccurrences(of: part, with: "") }
            name = squeeze(name)
            if name.isEmpty {
                let hits = people.filter { p in (!email.isEmpty && p.emails.contains { fold($0.value) == fold(email) }) || (!phone.isEmpty && p.phones.contains { Phone.key($0.value, code: code) == Phone.key(phone, code: code) }) }
                return hits.isEmpty ? .create(newPerson("", phone, email)) : .find(hits)
            }
            if let p = people.first(where: { fold($0.name) == fold(name) }) { return .complete(p, phone: phone, email: email) }
            return .create(newPerson(name, phone, email))
        }
        let hits = matches(q, in: people)
        return hits.isEmpty ? .create(newPerson(q, "", "")) : .find(hits)
    }
    static func newPerson(_ name: String, _ phone: String, _ email: String) -> Person {
        var p = Person()
        let w = name.split(separator: " ").map(String.init)
        p.given = w.first ?? ""; p.family = w.dropFirst().joined(separator: " ")
        if !phone.isEmpty { p.phones = [Val(label: "mobile", value: Phone.pretty(phone))] }
        if !email.isEmpty { p.emails = [Val(label: "home", value: email)] }
        return p
    }
}

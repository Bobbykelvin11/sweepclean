import Foundation

/// Plain contact data (mapped from CNContact on device) so the rules are unit-testable.
public struct ContactRecord: Identifiable, Equatable {
    public let id: String
    public let givenName: String
    public let familyName: String
    public let organization: String
    public let phones: [String]
    public let emails: [String]

    public init(id: String, givenName: String = "", familyName: String = "", organization: String = "", phones: [String] = [], emails: [String] = []) {
        self.id = id; self.givenName = givenName; self.familyName = familyName
        self.organization = organization; self.phones = phones; self.emails = emails
    }

    public var displayName: String {
        let n = [givenName, familyName].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
        if !n.isEmpty { return n }
        if !organization.trimmingCharacters(in: .whitespaces).isEmpty { return organization }
        return phones.first ?? emails.first ?? "No name"
    }

    /// How much information the card holds; the richest card in a duplicate group is kept.
    public var richness: Int {
        (givenName.isEmpty ? 0 : 2) + (familyName.isEmpty ? 0 : 2) + (organization.isEmpty ? 0 : 1) + phones.count * 2 + emails.count
    }
}

public struct ContactDuplicateGroup: Identifiable, Equatable {
    public enum Reason: String, Equatable { case name = "Same name", phone = "Same number", email = "Same email" }
    public let reasons: [Reason]
    /// First contact is kept.
    public let contacts: [ContactRecord]
    public var id: String { contacts.map(\.id).joined(separator: "|") }
    public var extras: [ContactRecord] { Array(contacts.dropFirst()) }
}

public enum ContactDeduper {
    /// Digits only, compared on the last 10 digits so "+234 803 123 4567" == "0803 123 4567"
    /// and "+1 (401) 555-0100" == "401-555-0100".
    public static func normalizePhone(_ s: String) -> String {
        let digits = s.filter { $0.isASCII && $0.isNumber }
        return digits.count > 10 ? String(digits.suffix(10)) : (digits.hasPrefix("0") && digits.count == 11 ? String(digits.dropFirst()) : digits)
    }

    public static func normalizeEmail(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    public static func normalizeName(_ c: ContactRecord) -> String {
        let n = (c.givenName + " " + c.familyName).lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
        return n
    }

    public static func isEmpty(_ c: ContactRecord) -> Bool {
        normalizeName(c).isEmpty && c.organization.trimmingCharacters(in: .whitespaces).isEmpty
            && c.phones.allSatisfy { normalizePhone($0).isEmpty } && c.emails.allSatisfy { normalizeEmail($0).isEmpty }
    }

    /// No name or company, but still has a number or email.
    public static func isNameless(_ c: ContactRecord) -> Bool {
        !isEmpty(c) && normalizeName(c).isEmpty && c.organization.trimmingCharacters(in: .whitespaces).isEmpty
    }

    public static func duplicateGroups(_ contacts: [ContactRecord]) -> [ContactDuplicateGroup] {
        let list = contacts.filter { !isEmpty($0) }
        let n = list.count
        var parent = Array(0..<n)
        func find(_ i: Int) -> Int { var i = i; while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }; return i }
        func union(_ a: Int, _ b: Int) { let ra = find(a), rb = find(b); if ra != rb { parent[rb] = ra } }
        var reasons: [Int: Set<String>] = [:]
        func link(_ key: (ContactRecord) -> [String], _ reason: ContactDuplicateGroup.Reason) {
            var firstIndex: [String: Int] = [:]
            for (i, c) in list.enumerated() {
                for k in Set(key(c)) where k.count >= 3 {
                    if let j = firstIndex[k] {
                        union(j, i)
                        reasons[i, default: []].insert(reason.rawValue)
                        reasons[j, default: []].insert(reason.rawValue)
                    } else {
                        firstIndex[k] = i
                    }
                }
            }
        }
        link({ c in let n = normalizeName(c); return n.isEmpty ? [] : [n] }, .name)
        link({ c in c.phones.map(normalizePhone).filter { $0.count >= 7 } }, .phone)
        link({ c in c.emails.map(normalizeEmail).filter { $0.contains("@") } }, .email)
        var groups: [Int: [Int]] = [:]
        for i in 0..<n { groups[find(i), default: []].append(i) }
        let order: [ContactDuplicateGroup.Reason] = [.name, .phone, .email]
        return groups.values.filter { $0.count > 1 }.map { idx in
            let members = idx.map { list[$0] }.sorted { a, b in
                a.richness != b.richness ? a.richness > b.richness : a.id < b.id
            }
            let rs = Set(idx.flatMap { reasons[$0] ?? [] })
            return ContactDuplicateGroup(reasons: order.filter { rs.contains($0.rawValue) }, contacts: members)
        }.sorted { $0.contacts[0].displayName.lowercased() < $1.contacts[0].displayName.lowercased() }
    }
}

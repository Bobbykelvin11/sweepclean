import XCTest
@testable import SweepCleanCore

final class ContactDeduperTests: XCTestCase {
    func testPhoneNormalization() {
        XCTAssertEqual(ContactDeduper.normalizePhone("+234 803 123 4567"), "8031234567")
        XCTAssertEqual(ContactDeduper.normalizePhone("0803-123-4567"), "8031234567")
        XCTAssertEqual(ContactDeduper.normalizePhone("+1 (401) 555-0100"), "4015550100")
        XCTAssertEqual(ContactDeduper.normalizePhone("401.555.0100"), "4015550100")
        XCTAssertEqual(ContactDeduper.normalizePhone("abc"), "")
    }

    func testFindsDuplicatesByNameNumberAndEmail() {
        let contacts = [
            ContactRecord(id: "1", givenName: "Bobby", familyName: "Kelvin", phones: ["+234 803 123 4567"], emails: ["bobby@x.com"]),
            ContactRecord(id: "2", givenName: "bobby", familyName: "kelvin"),
            ContactRecord(id: "3", givenName: "B.K.", phones: ["08031234567"]),
            ContactRecord(id: "4", givenName: "Ada", emails: ["ADA@mail.com "]),
            ContactRecord(id: "5", givenName: "Ada Work", emails: ["ada@mail.com"]),
            ContactRecord(id: "6", givenName: "Unique", phones: ["+1 401 555 0199"]),
            ContactRecord(id: "7"),
            ContactRecord(id: "8"),
        ]
        let groups = ContactDeduper.duplicateGroups(contacts)
        XCTAssertEqual(groups.count, 2)
        let bobby = groups.first { $0.contacts.contains { $0.id == "1" } }!
        XCTAssertEqual(Set(bobby.contacts.map(\.id)), ["1", "2", "3"])
        XCTAssertEqual(bobby.contacts[0].id, "1") // richest card kept
        XCTAssertEqual(bobby.reasons, [.name, .phone])
        let ada = groups.first { $0.contacts.contains { $0.id == "4" } }!
        XCTAssertEqual(Set(ada.contacts.map(\.id)), ["4", "5"])
        XCTAssertEqual(ada.reasons, [.email])
        XCTAssertFalse(groups.contains { g in g.contacts.contains { $0.id == "7" } }) // empty cards aren't "duplicates"
    }

    func testEmptyAndNameless() {
        let empty = ContactRecord(id: "e", givenName: "  ", phones: [" "])
        let nameless = ContactRecord(id: "n", phones: ["0803 000 0000"])
        let company = ContactRecord(id: "c", organization: "MTN")
        XCTAssertTrue(ContactDeduper.isEmpty(empty))
        XCTAssertFalse(ContactDeduper.isNameless(empty))
        XCTAssertTrue(ContactDeduper.isNameless(nameless))
        XCTAssertFalse(ContactDeduper.isEmpty(company))
        XCTAssertFalse(ContactDeduper.isNameless(company))
        XCTAssertEqual(nameless.displayName, "0803 000 0000")
        XCTAssertEqual(company.displayName, "MTN")
    }
}

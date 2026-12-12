import Foundation
import Contacts

@MainActor
final class ContactsCleaner: ObservableObject {
    @Published var status: CNAuthorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
    @Published var scanning = false
    @Published var scanned = false
    @Published var total = 0
    @Published var groups: [ContactDuplicateGroup] = []
    @Published var empty: [ContactRecord] = []
    @Published var nameless: [ContactRecord] = []
    @Published var message: String?

    private let store = CNContactStore()

    var hasAccess: Bool {
        if status == .authorized { return true }
        if #available(iOS 18.0, *) { return status == .limited }
        return false
    }

    var cleanableCount: Int { groups.reduce(0) { $0 + $1.extras.count } + empty.count }

    func requestAccessAndScan() async {
        if status == .notDetermined {
            _ = try? await store.requestAccess(for: .contacts)
            status = CNContactStore.authorizationStatus(for: .contacts)
        }
        if hasAccess { await scan() }
    }

    func scan() async {
        guard hasAccess, !scanning else { return }
        scanning = true
        let records: [ContactRecord] = await Task.detached(priority: .userInitiated) {
            ContactsCleaner.fetchAll()
        }.value
        total = records.count
        groups = ContactDeduper.duplicateGroups(records)
        empty = records.filter(ContactDeduper.isEmpty)
        nameless = records.filter(ContactDeduper.isNameless)
        scanning = false
        scanned = true
    }

    nonisolated static func fetchAll() -> [ContactRecord] {
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        request.unifyResults = true
        var out: [ContactRecord] = []
        try? CNContactStore().enumerateContacts(with: request) { c, _ in
            out.append(ContactRecord(
                id: c.identifier,
                givenName: c.givenName,
                familyName: c.familyName,
                organization: c.organizationName,
                phones: c.phoneNumbers.map { $0.value.stringValue },
                emails: c.emailAddresses.map { $0.value as String }
            ))
        }
        return out
    }

    func delete(ids: Set<String>) async {
        guard !ids.isEmpty else { return }
        let ok: Bool = await Task.detached(priority: .userInitiated) {
            let store = CNContactStore()
            let predicate = CNContact.predicateForContacts(withIdentifiers: Array(ids))
            guard let contacts = try? store.unifiedContacts(matching: predicate, keysToFetch: [CNContactIdentifierKey as CNKeyDescriptor]) else { return false }
            let save = CNSaveRequest()
            for c in contacts {
                if let m = c.mutableCopy() as? CNMutableContact { save.delete(m) }
            }
            do { try store.execute(save); return true } catch { return false }
        }.value
        message = ok ? "Removed \(ids.count) contact\(ids.count == 1 ? "" : "s")." : "Couldn't remove those contacts."
        await scan()
    }
}

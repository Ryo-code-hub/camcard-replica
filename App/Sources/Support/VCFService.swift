import Foundation
import Contacts
import LinkPresentation
import UIKit
import UniformTypeIdentifiers
import CardCore

struct VCFExportPayload: Identifiable {
    let id = UUID()
    let card: BusinessCard
    let fileURL: URL
    let vcfContent: String
    let contact: CNMutableContact
}

final class VCFActivityItemSource: NSObject, UIActivityItemSource {
    let payload: VCFExportPayload

    init(payload: VCFExportPayload) {
        self.payload = payload
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        payload.fileURL
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        payload.fileURL
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                dataTypeIdentifierForActivityType activityType: UIActivity.ActivityType?) -> String {
        UTType.vCard.identifier
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        "名片：\(payload.card.displayName)"
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = payload.fileURL.lastPathComponent
        metadata.originalURL = payload.fileURL
        metadata.url = payload.fileURL
        return metadata
    }
}

enum VCFServiceError: LocalizedError {
    case contactsAccessDenied

    var errorDescription: String? {
        switch self {
        case .contactsAccessDenied:
            return "未获得系统通讯录写入权限，请在系统设置中允许访问，或改用 VCF 文件导出。"
        }
    }
}

enum VCFService {
    static func makePayload(for card: BusinessCard) throws -> VCFExportPayload {
        let exporter = VCFExporter()
        let content = exporter.export(card: card)
        let fileURL = try temporaryFileURL(for: [card])
        let contact = makeCNContact(from: card)
        return VCFExportPayload(card: card, fileURL: fileURL, vcfContent: content, contact: contact)
    }

    static func temporaryFileURL(for cards: [BusinessCard]) throws -> URL {
        let exporter = VCFExporter()
        let content = exporter.export(cards: cards)
        let fileName: String
        if cards.count == 1, let single = cards.first {
            fileName = "\(sanitizedFileBaseName(single.displayName)).vcf"
        } else {
            fileName = "CamCardReplica-Export-\(cards.count).vcf"
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func makeCNContact(from card: BusinessCard) -> CNMutableContact {
        let contact = CNMutableContact()
        let trimmedName = card.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            contact.givenName = card.displayName
        } else {
            let split = splitName(trimmedName)
            contact.familyName = split.family
            contact.givenName = split.given
        }
        contact.organizationName = card.company
        contact.jobTitle = card.jobTitle

        var phones: [CNLabeledValue<CNPhoneNumber>] = []
        for number in card.mobiles {
            phones.append(CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: number)))
        }
        for number in card.phones {
            phones.append(CNLabeledValue(label: CNLabelWork, value: CNPhoneNumber(stringValue: number)))
        }
        for number in card.faxes {
            phones.append(CNLabeledValue(label: CNLabelPhoneNumberWorkFax, value: CNPhoneNumber(stringValue: number)))
        }
        contact.phoneNumbers = phones

        contact.emailAddresses = card.emails.map {
            CNLabeledValue(label: CNLabelWork, value: $0 as NSString)
        }

        if !card.website.isEmpty {
            contact.urlAddresses = [
                CNLabeledValue(label: CNLabelURLAddressHomePage, value: card.website as NSString)
            ]
        }

        if !card.address.isEmpty {
            let postal = CNMutablePostalAddress()
            postal.street = card.address
            contact.postalAddresses = [
                CNLabeledValue(label: CNLabelWork, value: postal)
            ]
        }

        var noteParts: [String] = []
        if !card.notes.isEmpty { noteParts.append(card.notes) }
        if !card.tags.isEmpty { noteParts.append("标签：" + card.tags.joined(separator: "、")) }
        contact.note = noteParts.joined(separator: "\n")
        return contact
    }

    static func saveToSystemContacts(_ card: BusinessCard) async throws {
        let store = CNContactStore()
        let status = CNContactStore.authorizationStatus(for: .contacts)
        let allowed: Bool
        switch status {
        case .authorized:
            allowed = true
        case .notDetermined:
            allowed = try await store.requestAccess(for: .contacts)
        default:
            allowed = false
        }
        guard allowed else { throw VCFServiceError.contactsAccessDenied }
        let saveRequest = CNSaveRequest()
        saveRequest.add(makeCNContact(from: card), toContainerWithIdentifier: nil)
        try store.execute(saveRequest)
    }

    /// 与 VCFExporter.splitName 一致的拆分逻辑，确保系统通讯录与 VCF 导出完全对齐。
    static func splitName(_ name: String) -> (family: String, given: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("", "") }
        let parts = trimmed.split(separator: " ").map(String.init)
        if parts.count >= 2 {
            let family = parts.last ?? ""
            let given = parts.dropLast().joined(separator: " ")
            return (family, given)
        }
        let characters = Array(trimmed)
        if characters.count >= 2, characters.allSatisfy(isCJK) {
            return (String(characters[0]), String(characters.dropFirst()))
        }
        return ("", trimmed)
    }

    private static func isCJK(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        return (0x4E00...0x9FFF).contains(scalar.value)
    }

    private static func sanitizedFileBaseName(_ raw: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = raw
            .components(separatedBy: forbidden)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "contact" : cleaned
    }
}

import Contacts
import UIKit
import UniformTypeIdentifiers
import XCTest
import CardCore
@testable import CamCardReplica

final class VCFServiceTests: XCTestCase {
    private func sampleCard() -> BusinessCard {
        BusinessCard(
            name: "David Chen",
            company: "ABC University",
            jobTitle: "Professor",
            mobiles: ["+86 138 0013 8000"],
            phones: ["021-12345678"],
            faxes: ["021-87654321"],
            emails: ["david@abc.edu", "d.chen@lab.org"],
            website: "www.abc.edu",
            address: "上海市杨浦区四平路1239号",
            tags: ["VIP", "学术"],
            notes: "会议认识"
        )
    }

    func testMakeCNContactMapsAllFields() {
        let card = sampleCard()
        let contact = VCFService.makeCNContact(from: card)

        XCTAssertEqual(contact.familyName, "Chen")
        XCTAssertEqual(contact.givenName, "David")
        XCTAssertEqual(contact.organizationName, "ABC University")
        XCTAssertEqual(contact.jobTitle, "Professor")
        XCTAssertEqual(contact.phoneNumbers.count, 3)
        XCTAssertEqual(contact.phoneNumbers.first { $0.label == CNLabelPhoneNumberMobile }?.value.stringValue, "+86 138 0013 8000")
        XCTAssertEqual(contact.phoneNumbers.first { $0.label == CNLabelWork }?.value.stringValue, "021-12345678")
        XCTAssertEqual(contact.phoneNumbers.first { $0.label == CNLabelPhoneNumberWorkFax }?.value.stringValue, "021-87654321")
        XCTAssertEqual(contact.emailAddresses.map { $0.value as String }, ["david@abc.edu", "d.chen@lab.org"])
        XCTAssertEqual(contact.urlAddresses.first?.value as String?, "www.abc.edu")
        XCTAssertEqual(contact.postalAddresses.first?.value.street, "上海市杨浦区四平路1239号")
        XCTAssertTrue(contact.note.contains("会议认识"))
        XCTAssertTrue(contact.note.contains("VIP"))
    }

    func testExportedVCFRoundTripsThroughCNContactVCardSerialization() throws {
        let card = sampleCard()
        let payload = try VCFService.makePayload(for: card)
        let data = try XCTUnwrap(payload.vcfContent.data(using: .utf8))
        let parsed = try CNContactVCardSerialization.contacts(with: data)

        XCTAssertEqual(parsed.count, 1)
        let contact = parsed[0]
        XCTAssertEqual(contact.familyName, "Chen")
        XCTAssertEqual(contact.givenName, "David")
        XCTAssertEqual(contact.organizationName, "ABC University")
        XCTAssertEqual(contact.jobTitle, "Professor")
        XCTAssertEqual(contact.phoneNumbers.count, 3)
        XCTAssertEqual(contact.emailAddresses.count, 2)
        XCTAssertEqual(contact.urlAddresses.first?.value as String?, "www.abc.edu")
        XCTAssertEqual(contact.postalAddresses.first?.value.street, "上海市杨浦区四平路1239号")
    }

    func testActivityItemSourceProvidesNonEmptyURLAndMetadata() throws {
        let card = sampleCard()
        let payload = try VCFService.makePayload(for: card)
        let source = VCFActivityItemSource(payload: payload)
        let activityVC = UIActivityViewController(activityItems: [source], applicationActivities: nil)

        XCTAssertEqual(payload.fileURL.lastPathComponent, "David Chen.vcf")
        XCTAssertTrue(FileManager.default.fileExists(atPath: payload.fileURL.path))
        XCTAssertEqual(source.activityViewControllerPlaceholderItem(activityVC) as? URL, payload.fileURL)
        XCTAssertEqual(source.activityViewController(activityVC, itemForActivityType: nil) as? URL, payload.fileURL)
        XCTAssertEqual(source.activityViewController(activityVC, dataTypeIdentifierForActivityType: nil), UTType.vCard.identifier)
        XCTAssertEqual(source.activityViewControllerLinkMetadata(activityVC)?.title, "David Chen.vcf")
    }
}

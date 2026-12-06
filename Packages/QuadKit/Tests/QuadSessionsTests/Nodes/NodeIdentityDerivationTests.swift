import Foundation
import Testing
@testable import QuadSessions

/// This Mac's store: the id derived from the hardware identifier and the user id, the minted id as fallback, and the
/// previous (minted) id until it's retired.
struct NodeIdentityDerivationTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "NodeIdentityDerivationTests-\(UUID().uuidString)/QuadNode")
	let hardware = NodeIdentityStore.Hardware(identifier: "C02XG0FDH7JY", userID: 501)

	private func store(_ hardware: NodeIdentityStore.Hardware?) -> NodeIdentityStore {
		NodeIdentityStore(directory: directory, hardware: { hardware })
	}

	private func fileText() -> String {
		(try? String(contentsOf: directory.appending(path: NodeIdentityStore.fileName), encoding: .utf8)) ?? ""
	}

	@Test func derivationIsDeterministicAndAUUID() {
		#expect(hardware.nodeID == NodeIdentityStore.Hardware(identifier: "C02XG0FDH7JY", userID: 501).nodeID)
		#expect(UUID(uuidString: hardware.nodeID) != nil)
	}

	@Test func derivationDiffersByUserAndByHardware() {
		let otherUser = NodeIdentityStore.Hardware(identifier: hardware.identifier, userID: 502)
		let otherMac = NodeIdentityStore.Hardware(identifier: "C02XG0FDH7JZ", userID: hardware.userID)
		#expect(Set([hardware.nodeID, otherUser.nodeID, otherMac.nodeID]).count == 3)
	}

	@Test func neverContainsTheHardwareIdentifier() {
		let uuid = NodeIdentityStore.Hardware(identifier: "8F2D3C1A-1B2C-4D5E-9F00-112233445566", userID: 501)
		for sample in [hardware, uuid] {
			let id = sample.nodeID.lowercased()
			#expect(!id.contains(sample.identifier.lowercased()))
			#expect(id != sample.identifier.lowercased())
			#expect(!id.replacingOccurrences(of: "-", with: "").contains(sample.identifier.lowercased().replacingOccurrences(of: "-", with: "")))
		}
	}

	@Test func usesTheDerivedIDAndKeepsItAsTheFallback() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		#expect(store(hardware).id() == hardware.nodeID)
		#expect(store(hardware).previousID() == nil)
		#expect(fileText().contains(hardware.nodeID) && !fileText().contains(hardware.identifier))
		#expect(store(nil).id() == hardware.nodeID)
	}

	@Test func fallsBackToTheMintedIDWhenTheHardwareCantBeRead() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let id = store(nil).id()
		#expect(UUID(uuidString: id) != nil && id != hardware.nodeID)
		#expect(store(nil).id() == id)
		#expect(store(nil).previousID() == nil)
	}

	@Test func theMintedIDIsPreviousUntilForgotten() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let minted = NodeIdentityStore(directory: directory).id()
		#expect(store(hardware).id() == hardware.nodeID)
		#expect(store(hardware).previousID() == minted)
		store(hardware).forgetPreviousID()
		#expect(store(hardware).previousID() == nil)
		#expect(store(nil).id() == hardware.nodeID)
	}

	@Test func aDirectoryStoreMintsAndHasNoPreviousID() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let mintingStore = NodeIdentityStore(directory: directory)
		let id = mintingStore.id()
		#expect(UUID(uuidString: id) != nil)
		#expect(mintingStore.previousID() == nil)
		mintingStore.forgetPreviousID()
		#expect(mintingStore.id() == id)
	}
}

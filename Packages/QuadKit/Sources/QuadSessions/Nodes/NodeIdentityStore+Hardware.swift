import CryptoKit
import Foundation
#if os(macOS)
	import Suite
#endif

extension NodeIdentityStore {
	/// What this Mac's node id is derived from: Apple's hardware identifier for the Mac (its serial number, read by
	/// Suite's `Gestalt` from `IOPlatformExpertDevice`) and the macOS user id. Only `nodeID`, a one-way hash of both,
	/// leaves this value: the identifier itself is never published, logged or stored.
	struct Hardware: Sendable {
		/// Keeps QuadNode's ids apart from any other hash of the same identifier.
		static let salt = "com.standalone.QuadNode.node-id.v1"

		let identifier: String
		let userID: UInt32

		/// This Mac and user; nil when the hardware identifier can't be read (the store then uses its minted id). Not on
		/// iOS, where `identifierForVendor` would be the counterpart.
		@Sendable static func current() -> Hardware? {
			#if os(macOS)
				guard let serial = Gestalt.serialNumber?.trimmingCharacters(in: .whitespacesAndNewlines), !serial.isEmpty else { return nil }
				return Hardware(identifier: serial, userID: getuid())
			#else
				return nil
			#endif
		}

		/// The first 16 bytes of SHA-256 over the salt, identifier and user id, as an RFC 9562 version-8 UUID string, so
		/// it reads like any other node id (CloudKit record names, `node:<node id>:<session id>` listing ids).
		var nodeID: String {
			var bytes = Array(SHA256.hash(data: Data("\(Self.salt)\n\(identifier)\n\(userID)".utf8)).prefix(16))
			bytes[6] = bytes[6] & 0x0F | 0x80
			bytes[8] = bytes[8] & 0x3F | 0x80
			let uuid = (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7], bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15])
			return UUID(uuid: uuid).uuidString
		}
	}
}

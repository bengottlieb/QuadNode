import CryptoKit
import Foundation

/// The 32-byte TLS key that every node signed in to one iCloud account derives on its own, so the user's Macs find each
/// other without pairing: HKDF-SHA256 over the account's CloudKit user record name (container
/// `iCloud.com.standalone.QuadNode`). That record name is the secret; never send, log or advertise it.
/// Bump the version in `info` to rotate every node's key at once.
public enum NodeLinkKey {
	public static let byteCount = 32
	static let salt = Data("com.standalone.QuadNode.node-link".utf8)
	static let info = Data("QuadNode node link v1".utf8)

	/// Deterministic: the same record name always gives the same key.
	public static func derive(fromRecordName recordName: String) -> Data {
		let key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(recordName.utf8)), salt: salt, info: info, outputByteCount: byteCount)
		return key.withUnsafeBytes { Data($0) }
	}
}

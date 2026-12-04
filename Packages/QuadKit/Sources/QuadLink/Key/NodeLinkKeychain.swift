import Foundation
import Security

/// The derived key, cached as a generic password in the data-protection Keychain: on this device only, never synced, and
/// without the login keychain's access prompts. (SharedSettings' Keychain keys can't set this-device-only accessibility or
/// the data-protection Keychain, so this is written out here.) Blocking calls: use off the main actor.
struct NodeLinkKeychain: Sendable {
	let service = "com.standalone.QuadNode.node-link"
	let account = "shared-key"

	func read() -> Data? {
		var query = baseQuery
		query[kSecReturnData as String] = true
		query[kSecMatchLimit as String] = kSecMatchLimitOne
		var result: CFTypeRef?
		guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data, data.count == NodeLinkKey.byteCount else { return nil }
		return data
	}

	/// Replaces the cached key. A failure only costs the next offline start, so it's not reported.
	func save(_ key: Data) {
		let status = SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: key] as CFDictionary)
		guard status == errSecItemNotFound else { return }
		var item = baseQuery
		item[kSecValueData as String] = key
		item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
		SecItemAdd(item as CFDictionary, nil)
	}

	private var baseQuery: [String: Any] {
		[kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account, kSecUseDataProtectionKeychain as String: true]
	}
}

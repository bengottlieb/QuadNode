import CloudKit
import Foundation

/// The app's key source: the key cached in the Keychain, and the iCloud account's key derived from its CloudKit user
/// record (`NodeLinkKey`). Needs the iCloud/CloudKit entitlement for `containerIdentifier`.
public struct ICloudNodeLinkKey: NodeLinkKeySource {
	public static let defaultContainer = "iCloud.com.standalone.QuadNode"

	let containerIdentifier: String
	let keychain = NodeLinkKeychain()

	public init(containerIdentifier: String = ICloudNodeLinkKey.defaultContainer) {
		self.containerIdentifier = containerIdentifier
	}

	public func cachedKey() async -> Data? {
		keychain.read()
	}

	public func currentKey() async throws -> Data {
		let container = CKContainer(identifier: containerIdentifier)
		do {
			try NodeLinkUnavailable.check(await container.accountStatus())
			let key = NodeLinkKey.derive(fromRecordName: try await container.userRecordID().recordName)
			keychain.save(key)
			return key
		} catch let error as NodeLinkUnavailable {
			throw error
		} catch {
			throw NodeLinkUnavailable(cloudKitError: error)
		}
	}
}

extension NodeLinkUnavailable {
	#if os(macOS)
		static let signIn = NodeLinkUnavailable("Sign in to iCloud on this Mac to share with your other Macs.")
		static let restricted = NodeLinkUnavailable("iCloud is restricted on this Mac, so QuadNode can't find your other Macs.")
	#else
		static let signIn = NodeLinkUnavailable("Sign in to iCloud in Settings to see the sessions on your Macs.")
		static let restricted = NodeLinkUnavailable("iCloud is restricted here, so QuadNode can't find your Macs.")
	#endif
	static let offline = NodeLinkUnavailable("QuadNode needs to reach iCloud once to set up sharing. It will try again when you're online.")

	static func check(_ status: CKAccountStatus) throws {
		switch status {
		case .available: return
		case .noAccount: throw signIn
		case .restricted: throw restricted
		case .temporarilyUnavailable: throw NodeLinkUnavailable("iCloud is temporarily unavailable. QuadNode will try again.")
		default: throw NodeLinkUnavailable("QuadNode couldn't check your iCloud account. It will try again.")
		}
	}

	/// The message never includes the record name: CloudKit's errors don't carry it.
	init(cloudKitError error: any Error) {
		switch (error as? CKError)?.code {
		case .notAuthenticated: self = .signIn
		case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited: self = .offline
		case .badContainer, .missingEntitlement, .permissionFailure: self.init("This copy of QuadNode isn't set up for iCloud, so it can't find your other Macs.")
		default: self.init("iCloud isn't available: \(error.localizedDescription)")
		}
	}
}

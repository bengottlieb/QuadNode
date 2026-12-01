import Foundation
import QuadModels

public extension SessionProcessStatus {
	/// Every app that has the session open: the owner first, then `otherOwners`. With more than one, whoever sends the
	/// next message continues the session and the others' next message is refused until they reload (docs/protocol.md §4).
	var openApps: [App] { ([owner].compactMap { $0 } + otherOwners).map(\.app) }
}

public extension SessionProcessStatus.Owner {
	/// The registry record's process as an owner; `isQuadNode` when it's one of this app's hosted sessions.
	init(record: LiveSessionRecord, isQuadNode: Bool) {
		self.init(app: isQuadNode ? .quadNode : .init(kind: record.kind, entrypoint: record.entrypoint), pid: record.pid, version: record.version, isRemoteControlled: record.isRemoteControlled, status: record.status, waitingFor: record.waitingFor, statusSince: record.statusDate)
	}
}

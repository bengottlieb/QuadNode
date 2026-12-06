import Foundation
import QuadModels
import QuadSessions

/// Retiring this node's previous id (`NodeIdentityStore.previousID()`: the id minted before the hardware-derived one).
/// Its record is deleted from iCloud once the iCloud side has started, and the id forgotten only once that worked, so
/// a failed delete is tried again on the next start (or launch). Its snapshot is never listed as another Mac's.
extension NodeLink {
	/// Reads the previous id (off the main actor) once this node is known; drops it if it was listed.
	func loadRetiredNodeID(node: NodeInfo) async {
		let previous = previousNodeID
		guard let id = await BlockingIO.run(previous), id != node.id else { return }
		retiredNodeID = id
		cloudNodes[id] = nil
		remoteNodes[id] = nil
	}

	/// Deletes the previous id's record unless that was already done since launch.
	func retirePreviousNode(_ cloud: any NodeCloudTransport) async {
		guard let id = retiredNodeID, !isRetiredNodeDeleted else { return }
		guard (try? await cloud.retire(nodeID: id)) != nil else { return }
		isRetiredNodeDeleted = true
		let forget = forgetPreviousNodeID
		await BlockingIO.run(forget)
	}
}

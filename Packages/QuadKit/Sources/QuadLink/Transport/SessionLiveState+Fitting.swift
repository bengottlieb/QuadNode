import Foundation
import Nearby
import QuadModels

extension SessionLiveState {
	/// The encoded state, its approvals' long strings cut (`truncatingStrings(longerThan:)`, starting at the transcript
	/// line budget and halving) until its `SessionLiveStateMessage` fits in one Nearby frame.
	func encodedForNearby() throws -> Data {
		func fits(_ data: Data) throws -> Bool {
			try Data(nearbyMessage: SessionLiveStateMessage(state: data)).count <= NodeSnapshotMessage.wireByteBudget
		}
		var data = try encoded()
		var limit = TranscriptChunk.lineByteBudget
		while try !fits(data), limit >= 16 {
			data = try truncatingStrings(longerThan: limit).encoded()
			limit /= 2
		}
		return data
	}
}

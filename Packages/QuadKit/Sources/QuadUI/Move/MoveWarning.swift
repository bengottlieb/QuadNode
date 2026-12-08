import Foundation
import QuadModels

/// What the user should know before moving a session here (docs/protocol.md §9).
enum MoveWarning: Hashable {
	case differentBranch(theirs: String, ours: String?)
	case uncommitted(count: Int)
	case uncommittedUnknown
	case differentFolder(theirs: String)
	case toolOutputsStay
	case largeOverICloud(bytes: UInt64)

	/// A transfer through iCloud larger than this warns that it may take a while.
	static let largeICloudBytes: UInt64 = 25 << 20

	/// The warnings for `offer` moving into `destination`; `bytes` is what would actually travel.
	static func list(offer: SessionMoveOffer, destination: MoveDestination?, bytes: UInt64, throughICloud: Bool) -> [MoveWarning] {
		var warnings: [MoveWarning] = []
		if let theirs = offer.gitBranch, let destination, destination.branch != theirs { warnings.append(.differentBranch(theirs: theirs, ours: destination.branch)) }
		switch offer.uncommittedChanges {
		case .clean: break
		case .dirty(let count): warnings.append(.uncommitted(count: count))
		case .unknown: warnings.append(.uncommittedUnknown)
		}
		if let theirs = offer.workingDirectory, let destination, theirs != destination.folderPath { warnings.append(.differentFolder(theirs: theirs)) }
		warnings.append(.toolOutputsStay)
		if throughICloud, bytes > largeICloudBytes { warnings.append(.largeOverICloud(bytes: bytes)) }
		return warnings
	}

	func text(mac: String) -> String {
		switch self {
		case .differentBranch(let theirs, let ours?): "It's on \(theirs) on \(mac), but this Mac's checkout is on \(ours)."
		case .differentBranch(let theirs, nil): "It's on \(theirs) on \(mac), but this Mac's checkout isn't on a branch."
		case .uncommitted(let count) where count > 0: "\(mac) has uncommitted changes (\(count) \(count == 1 ? "file" : "files")). They stay there."
		case .uncommitted: "\(mac) has uncommitted changes. They stay there."
		case .uncommittedUnknown: "QuadNode couldn't tell whether \(mac) has uncommitted changes."
		case .differentFolder(let theirs): "It ran in \(theirs) on \(mac). Paths in its history still point there."
		case .toolOutputsStay: "Saved tool outputs and subagent transcripts stay on \(mac)."
		case .largeOverICloud(let bytes): "\(bytes.formatted(.byteCount(style: .file))) has to go through iCloud, which can take a while."
		}
	}

	var systemImage: String {
		switch self {
		case .toolOutputsStay, .largeOverICloud: "info.circle"
		default: "exclamationmark.triangle"
		}
	}
}

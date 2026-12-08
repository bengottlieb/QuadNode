import Foundation
import QuadLink
import QuadModels

#if os(macOS)
	/// Where the sheet stands, from the request, the live state and the move.
	enum MoveSheetPhase: Equatable {
		case waiting(String)
		case blocked(String)
		case offered(SessionMoveOffer, throughICloud: Bool)

		@MainActor init(request: MoveRequest, nodeLink: NodeLink?) {
			let mac = request.nodeName
			guard let nodeLink else { self = .blocked(SessionMoveText.notMovable); return }
			if let id = request.moveID, let move = nodeLink.incomingMoves[id] {
				switch move.status {
				case .offered(let offer) where offer.availability == .available: self = .offered(offer, throughICloud: nodeLink.followedTranscripts[request.key]?.isThroughICloud == true)
				case .offered(let offer): self = .blocked(Self.reason(offer.availability))
				case .failed(let reason): self = .blocked(reason)
				default: self = .waiting(MoveSessionText.waiting(for: mac))
				}
				return
			}
			if nodeLink.followedTranscripts[request.key]?.status == .unreachable { self = .blocked(MoveSessionText.unreachable(mac)); return }
			switch nodeLink.liveStates[request.key]?.move {
			case .blocked(let reason)?: self = .blocked(reason.isEmpty ? SessionMoveText.notMovable : reason)
			case nil where nodeLink.liveStates[request.key] != nil: self = .blocked(SessionMoveText.notMovable)
			default: self = .waiting(MoveSessionText.waiting(for: mac))
			}
		}

		private static func reason(_ availability: SessionTakeOver) -> String {
			if case .blocked(let reason) = availability, !reason.isEmpty { return reason }
			return SessionMoveText.notMovable
		}
	}
#endif

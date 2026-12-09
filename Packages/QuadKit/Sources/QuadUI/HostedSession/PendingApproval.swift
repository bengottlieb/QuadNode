import Foundation
import QuadModels

/// A `can_use_tool` request waiting for the user.
public struct PendingApproval: Sendable, Hashable, Identifiable {
	public let control: ControlRequest
	public let request: PermissionRequest
	/// When the request arrived: the hosted session has waited on the user since its oldest one.
	public let receivedAt: Date

	public init(control: ControlRequest, request: PermissionRequest, receivedAt: Date = .now) {
		self.control = control
		self.request = request
		self.receivedAt = receivedAt
	}

	public var id: String { control.requestId }
}

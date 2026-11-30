import Foundation
import QuadModels

/// A `can_use_tool` request waiting for the user.
public struct PendingApproval: Sendable, Hashable, Identifiable {
	public let control: ControlRequest
	public let request: PermissionRequest

	public init(control: ControlRequest, request: PermissionRequest) {
		self.control = control
		self.request = request
	}

	public var id: String { control.requestId }
}

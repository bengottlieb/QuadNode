#if os(macOS)
	import ServiceManagement

	/// What the "Launch at login" toggle shows for a `SMAppService` status.
	struct LaunchAtLoginState: Equatable {
		var isOn: Bool
		var needsApproval: Bool

		init(isOn: Bool, needsApproval: Bool) {
			self.isOn = isOn
			self.needsApproval = needsApproval
		}

		/// `.requiresApproval` counts as on: it's registered, macOS just waits for the user to allow it.
		init(_ status: SMAppService.Status) {
			switch status {
			case .enabled: self.init(isOn: true, needsApproval: false)
			case .requiresApproval: self.init(isOn: true, needsApproval: true)
			default: self.init(isOn: false, needsApproval: false)
			}
		}
	}
#endif

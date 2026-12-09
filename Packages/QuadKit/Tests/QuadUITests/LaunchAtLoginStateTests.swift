#if os(macOS)
	import ServiceManagement
	import Testing
	@testable import QuadUI

	struct LaunchAtLoginStateTests {
		@Test func mapsEachStatus() {
			#expect(LaunchAtLoginState(.enabled) == LaunchAtLoginState(isOn: true, needsApproval: false))
			#expect(LaunchAtLoginState(.notRegistered) == LaunchAtLoginState(isOn: false, needsApproval: false))
			#expect(LaunchAtLoginState(.requiresApproval) == LaunchAtLoginState(isOn: true, needsApproval: true))
			#expect(LaunchAtLoginState(.notFound) == LaunchAtLoginState(isOn: false, needsApproval: false))
		}
	}
#endif

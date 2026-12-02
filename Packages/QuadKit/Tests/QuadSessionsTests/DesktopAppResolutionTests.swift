#if os(macOS)
	import Foundation
	import Testing
	@testable import QuadSessions

	struct DesktopAppResolutionTests {
		typealias Instance = DesktopAppInstances.Instance
		typealias Owner = DesktopAppResolution.Owner

		let standard = URL(filePath: "/profiles/default", directoryHint: .isDirectory)
		let named = URL(filePath: "/profiles/named", directoryHint: .isDirectory)

		func instance(_ pid: Int32, _ profile: URL?) -> Instance {
			Instance(pid: pid, startedAt: Date(timeIntervalSince1970: 100), profileDirectory: profile)
		}

		func url(_ id: String) throws -> URL { try #require(DesktopAppLink.url(hostSessionId: id)) }

		@Test func liveAncestorWinsOverOlderMetadataAndUnverifiedOwner() throws {
			let app = instance(10, named)
			let owners: Set<Owner> = [.init(instance: app, hostID: "local_live"), .init(instance: nil, hostID: "local_old"), .init(instance: app, hostID: nil)]
			let index: DesktopAppLink.Index = ["cli": [.init(desktopId: "local_old", profileDirectory: standard)]]
			#expect(try DesktopAppResolution.resolve(sessionID: "cli", owners: owners, index: index) == .running(app, url("local_live")))
		}

		@Test func liveProfileResolvesItsOwnSavedLinkWhenHostIDIsAbsent() throws {
			let index: DesktopAppLink.Index = ["cli": [.init(desktopId: "local_a", profileDirectory: standard), .init(desktopId: "local_b", profileDirectory: named)]]
			let app = instance(10, named)
			#expect(try DesktopAppResolution.resolve(sessionID: "cli", owners: [.init(instance: app, hostID: nil)], index: index) == .running(app, url("local_b")))
		}

		@Test func anUnverifiedHostIDAloneCanOnlyUseTheURLHandler() throws {
			let route = DesktopAppResolution.resolve(sessionID: "cli", owners: [], index: [:], unverifiedHosts: ["local_legacy"])
			#expect(try route == .choose([.init(url: url("local_legacy"))]))
		}

		@Test func aLiveOwnerCannotBorrowALocalIDFromAnUnconfirmedProfile() throws {
			let index: DesktopAppLink.Index = ["cli": [.init(desktopId: "local_other", profileDirectory: standard)]]
			for profile in [nil, named] {
				let owner = Owner(instance: instance(10, profile), hostID: nil)
				let route = DesktopAppResolution.resolve(sessionID: "cli", owners: [owner], index: index)
				#expect(try route == .choose([.init(url: url("local_other"))]))
			}
		}

		@Test func twoDesktopProcessesClaimingOneURLUseGenericChooser() throws {
			let owners: Set<Owner> = [.init(instance: instance(10, named), hostID: "local_a"), .init(instance: instance(22, standard), hostID: "local_a")]
			#expect(try DesktopAppResolution.resolve(sessionID: "cli", owners: owners, index: [:]) == .choose([.init(url: url("local_a"))]))
		}

		@Test func distinctLiveLinksStayPairedWithProfiles() throws {
			let owners: Set<Owner> = [.init(instance: instance(10, named), hostID: "local_a"), .init(instance: instance(22, standard), hostID: "local_b")]
			let route = DesktopAppResolution.resolve(sessionID: "cli", owners: owners, index: [:])
			guard case .choose(let links) = route else { Issue.record("Expected profile selection"); return }
			#expect(try Set(links) == [.init(url: url("local_a"), profileDirectory: named), .init(url: url("local_b"), profileDirectory: standard)])
		}

		@Test func knownStoppedProfileIsDistinctFromAnUncertainRunningProfile() {
			let normal = instance(10, standard)
			let custom = instance(20, named)
			#expect(DesktopAppInstances.target(profile: standard, instances: [custom]) == .stopped)
			#expect(DesktopAppInstances.target(profile: named, instances: [normal]) == .stopped)
			#expect(DesktopAppInstances.target(profile: named, instances: [normal, custom]) == .running(custom))
			#expect(DesktopAppInstances.target(profile: named, instances: [normal, instance(30, nil)]) == .unknown)
			#expect(DesktopAppInstances.target(profile: named, instances: [custom, instance(30, named)]) == .duplicated)
		}

		@Test func duplicatedProfileIsDistinctFromRunningStoppedAndUnknown() {
			#expect(DesktopAppInstances.target(profile: named, instances: [instance(20, named), instance(30, named)]) == .duplicated)
			#expect(DesktopAppInstances.target(profile: named, instances: [instance(20, named), instance(10, standard)]) == .running(instance(20, named)))
			#expect(DesktopAppInstances.target(profile: named, instances: [instance(10, standard)]) == .stopped)
			#expect(DesktopAppInstances.target(profile: named, instances: [instance(10, standard), instance(30, nil)]) == .unknown)
		}

		@Test func actualProfileLocksIgnoreBrowserPartitionsAndRejectConflicts() {
			let lock = "/Local Storage/leveldb/LOCK"
			let partition = named.path + "/Partitions/preview" + lock
			#expect(DesktopAppInstances.profileDirectory(lockedPaths: [partition]) == nil)
			#expect(DesktopAppInstances.profileDirectory(lockedPaths: [partition, named.path + lock])?.path == named.path)
			#expect(DesktopAppInstances.profileDirectory(lockedPaths: [standard.path + lock, named.path + lock]) == nil)
		}

		@Test func ordinaryProcessIsNotADesktopInstance() {
			#expect(DesktopAppInstances.instance(ProcessInfo.processInfo.processIdentifier) == nil)
		}
	}
#endif

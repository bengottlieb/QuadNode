#if os(macOS)
	import Foundation
	import Testing
	import QuadGuardCore
	@testable import QuadLink
	import QuadModels
	import QuadSessions
	@testable import QuadUI

	/// The receiver's side (docs/protocol.md §9): the folder by git remote with the subfolder mapping, refusing
	/// without a checkout, Choose Folder… checked against the identity, and installing.
	@MainActor struct WorkspaceMoveReceiverTests {
		private let key = TranscriptFollowKey(nodeID: "studio", sessionID: "s1")
		private let offer = SessionMoveOffer(availability: .available, size: 10, gitBranch: "main", uncommittedChanges: .clean, workingDirectory: "/Users/them/App/Sources/Feature", projectRoot: "/Users/them/App")

		private func request(_ project: NodeProject? = RemoteFixtures.app) -> MoveRequest {
			MoveRequest(key: key, nodeName: "Studio", title: "Remote s1", project: project)
		}

		@Test func mapsTheSubfolderWhenItExistsHere() {
			let exists: (String) -> Bool = { $0 == "/Users/me/App/Sources/Feature" }
			#expect(Workspace.mappedFolder(workingDirectory: "/Users/them/App/Sources/Feature", projectRoot: "/Users/them/App", checkoutRoot: "/Users/me/App", isDirectory: exists) == "/Users/me/App/Sources/Feature")
			#expect(Workspace.mappedFolder(workingDirectory: "/Users/them/App/Other", projectRoot: "/Users/them/App/", checkoutRoot: "/Users/me/App", isDirectory: exists) == "/Users/me/App")
			#expect(Workspace.mappedFolder(workingDirectory: "/Users/them/AppTwo", projectRoot: "/Users/them/App", checkoutRoot: "/Users/me/App", isDirectory: { _ in true }) == "/Users/me/App")
			#expect(Workspace.mappedFolder(workingDirectory: nil, projectRoot: "/Users/them/App", checkoutRoot: "/Users/me/App", isDirectory: { _ in true }) == "/Users/me/App")
		}

		@Test func findsTheCheckoutByIdentityOrRefuses() async throws {
			let folders = MoveTestDirectories()
			defer { folders.remove() }
			let checkout = folders.root.appending(path: "App", directoryHint: .isDirectory)
			try FileManager.default.createDirectory(at: checkout.appending(path: "Sources/Feature"), withIntermediateDirectories: true)
			let workspace = Workspace(store: DemoSessionStore())
			let (none, problem) = await workspace.moveDestination(for: request(), offer: offer)
			#expect(none == nil)
			#expect(problem == MoveSessionText.noCheckout("App"))
			let folderProject = NodeProject(identity: .folder("Notes"), displayName: "Notes", path: "/Users/them/Notes")
			#expect(await workspace.moveDestination(for: request(folderProject), offer: offer).1 == MoveSessionText.notARepository("Notes"))
			workspace.localProjectsByIdentity[RemoteFixtures.app.identity.id] = ProjectKey(rootPath: checkout.path(percentEncoded: false), displayName: "App", kind: .repo)
			let (found, _) = await workspace.moveDestination(for: request(), offer: offer)
			#expect(found?.folderPath.hasSuffix("/App/Sources/Feature") == true)
			#expect(found?.existingFile == nil)
		}

		@Test func warnsAboutBranchChangesFolderAndSize() {
			let destination = MoveDestination(folder: URL(filePath: "/Users/me/App", directoryHint: .isDirectory), branch: "develop")
			var dirty = offer
			dirty.uncommittedChanges = .dirty(count: 2)
			#expect(MoveWarning.list(offer: dirty, destination: destination, bytes: 10, throughICloud: false) == [.differentBranch(theirs: "main", ours: "develop"), .uncommitted(count: 2), .differentFolder(theirs: "/Users/them/App/Sources/Feature"), .toolOutputsStay])
			var same = offer
			same.workingDirectory = "/Users/me/App"
			same.uncommittedChanges = .unknown
			let onMain = MoveDestination(folder: URL(filePath: "/Users/me/App", directoryHint: .isDirectory), branch: "main")
			#expect(MoveWarning.list(offer: same, destination: onMain, bytes: MoveWarning.largeICloudBytes + 1, throughICloud: true) == [.uncommittedUnknown, .toolOutputsStay, .largeOverICloud(bytes: MoveWarning.largeICloudBytes + 1)])
		}

		@Test func chosenFolderMustBeACheckoutOfTheProject() async throws {
			let folders = MoveTestDirectories()
			defer { folders.remove() }
			let checkout = folders.root.appending(path: "Mine", directoryHint: .isDirectory)
			try FileManager.default.createDirectory(at: checkout.appending(path: ".git"), withIntermediateDirectories: true)
			try Data("[remote \"origin\"]\n\turl = git@github.com:owner/app.git\n".utf8).write(to: checkout.appending(path: ".git/config"))
			let elsewhere = folders.root.appending(path: "Elsewhere", directoryHint: .isDirectory)
			try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
			let workspace = Workspace(store: DemoSessionStore(), projects: RepoResolver(scratchRoots: []))
			workspace.moveRequest = request()
			await workspace.chooseMoveFolder(elsewhere)
			#expect(workspace.moveRequest?.destination == nil)
			#expect(workspace.moveRequest?.folderProblem == MoveSessionText.wrongFolder("App"))
			await workspace.chooseMoveFolder(checkout)
			#expect(workspace.moveRequest?.destination?.folder == checkout)
			#expect(workspace.moveRequest?.folderProblem == nil)
		}

		@Test func installsANewTranscriptAndContinuesItInTheChosenFolder() async throws {
			let folders = MoveTestDirectories()
			defer { folders.remove() }
			let workspace = Workspace(store: DemoSessionStore())
			folders.enable(workspace)
			let store = GuardStore(directory: folders.guardFolder)
			try store.writeMovedMark(MovedMark(moveID: UUID(), targetNodeID: "studio", targetNodeName: "Studio", state: .moved, snapshotSize: 1), sessionId: "s1")
			let move = IncomingMove(moveID: UUID(), ownerNodeID: "studio", sessionID: "s1", status: .installing)
			workspace.moveDestinations[move.moveID] = MoveDestination(folder: URL(filePath: "/Users/me/App", directoryHint: .isDirectory))
			let part = try await workspace.openMoveSink(for: move, existing: nil)
			try await part.append(Data("{\"a\":1}\n".utf8))
			_ = try await part.finish()
			try await workspace.installMove(move, from: part)
			let installed = folders.projects.appending(path: "-Users-me-App/s1.jsonl")
			#expect(FileManager.default.contents(atPath: installed.path) == Data("{\"a\":1}\n".utf8))
			#expect(workspace.metadata.metadata(for: "s1").movedIn?.workingDirectory == "/Users/me/App")
			#expect(store.movedMark(sessionId: "s1") == nil)
			#expect(workspace.moveDestinations[move.moveID] == nil)
		}

		@Test func refusesToInstallOverAnExistingFile() async throws {
			let folders = MoveTestDirectories()
			defer { folders.remove() }
			let workspace = Workspace(store: DemoSessionStore())
			folders.enable(workspace)
			let installed = folders.projects.appending(path: "-Users-me-App/s1.jsonl")
			try FileManager.default.createDirectory(at: installed.deletingLastPathComponent(), withIntermediateDirectories: true)
			try Data("mine\n".utf8).write(to: installed)
			let move = IncomingMove(moveID: UUID(), ownerNodeID: "studio", sessionID: "s1", status: .installing)
			workspace.moveDestinations[move.moveID] = MoveDestination(folder: URL(filePath: "/Users/me/App", directoryHint: .isDirectory))
			let part = try await workspace.openMoveSink(for: move, existing: nil)
			try await part.append(Data("theirs\n".utf8))
			_ = try await part.finish()
			await #expect(throws: MovedTranscriptWriter.Failure.exists) { try await workspace.installMove(move, from: part) }
			#expect(FileManager.default.contents(atPath: installed.path) == Data("mine\n".utf8))
			#expect(workspace.metadata.metadata(for: "s1").movedIn == nil)
		}
	}
#endif

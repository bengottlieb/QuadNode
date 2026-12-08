import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// Which folder a session moved here continues in (docs/protocol.md §9): this Mac's own copy's folder when it
	/// has one (only new bytes are appended to it); else this Mac's checkout of the same repository (by git remote,
	/// `ProjectIdentity`) plus the session's subfolder when that exists here; else none, and the user may choose the
	/// checkout's folder, which must have the same identity.
	extension Workspace {
		/// Sets `moveRequest`'s destination for `offer`, or why there's none.
		func resolveMoveDestination(offer: SessionMoveOffer) async {
			guard let request = moveRequest else { return }
			let (destination, problem) = await moveDestination(for: request, offer: offer)
			guard moveRequest?.key == request.key, moveRequest?.destination == nil else { return }
			moveRequest?.destination = destination
			moveRequest?.folderProblem = problem
		}

		func moveDestination(for request: MoveRequest, offer: SessionMoveOffer) async -> (MoveDestination?, String?) {
			if let local = localTranscript(of: request.key.sessionID), let file = local.fileURL {
				let cwd = metadata.metadata(for: local.id).movedIn?.workingDirectory ?? local.cwd ?? offer.workingDirectory ?? NSHomeDirectory()
				let branch = await BlockingIO.run { Self.checkoutBranch(of: cwd) }
				return (MoveDestination(folder: URL(filePath: cwd, directoryHint: .isDirectory), existingFile: file, branch: branch), nil)
			}
			let name = request.project?.displayName ?? "its project"
			guard case .remote? = request.project?.identity else { return (nil, MoveSessionText.notARepository(name)) }
			guard let identity = request.project?.identity, let checkout = localProjectsByIdentity[identity.id] else { return (nil, MoveSessionText.noCheckout(name)) }
			let root = offer.projectRoot ?? request.project?.path
			let folder = await BlockingIO.run {
				Self.mappedFolder(workingDirectory: offer.workingDirectory, projectRoot: root, checkoutRoot: checkout.rootPath) { path in
					var isDirectory: ObjCBool = false
					return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
				}
			}
			let branch = await BlockingIO.run { Self.checkoutBranch(of: folder) }
			return (MoveDestination(folder: URL(filePath: folder, directoryHint: .isDirectory), branch: branch), nil)
		}

		/// The checkout root plus the session's folder relative to the other Mac's project root, when that's inside it and
		/// exists here; else the checkout root.
		nonisolated static func mappedFolder(workingDirectory: String?, projectRoot: String?, checkoutRoot: String, isDirectory: (String) -> Bool) -> String {
			guard let workingDirectory, let projectRoot else { return checkoutRoot }
			let base = projectRoot.hasSuffix("/") ? projectRoot : projectRoot + "/"
			guard workingDirectory.hasPrefix(base) else { return checkoutRoot }
			let candidate = (checkoutRoot as NSString).appendingPathComponent(String(workingDirectory.dropFirst(base.count)))
			return isDirectory(candidate) ? candidate : checkoutRoot
		}

		/// The branch of the working copy holding `path` (from its HEAD, no git subprocess).
		nonisolated static func checkoutBranch(of path: String) -> String? {
			guard let root = GitWorkingCopy.root(containing: path) else { return nil }
			return GitHead.read(checkoutAt: URL(filePath: root, directoryHint: .isDirectory))?.branchName
		}

		/// The user chose `folder` (Choose Folder…): it becomes the destination when its repository has the session's
		/// project identity.
		public func chooseMoveFolder(_ folder: URL) async {
			guard let request = moveRequest, let expected = request.project?.identity, request.destination?.existingFile == nil else { return }
			let path = folder.path(percentEncoded: false)
			let resolver = projects
			let identities = identityResolver
			let (identity, branch) = await BlockingIO.run {
				let key = resolver.project(forPath: path)
				return (key.kind == .repo ? identities.identity(for: key) : nil, Self.checkoutBranch(of: path))
			}
			guard moveRequest?.key == request.key else { return }
			if identity?.id == expected.id, case .remote = expected {
				moveRequest?.destination = MoveDestination(folder: folder, branch: branch)
				moveRequest?.folderProblem = nil
			} else {
				moveRequest?.folderProblem = MoveSessionText.wrongFolder(request.project?.displayName ?? "its project")
			}
		}
	}
#endif

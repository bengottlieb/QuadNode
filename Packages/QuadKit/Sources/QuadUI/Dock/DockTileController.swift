#if os(macOS)
	import AppKit
	import SwiftUI

	/// Keeps the Dock tile in step with `Workspace.dockConstellation`. When nothing needs the user or works, the tile shows
	/// the app icon itself (no content view). Otherwise it shows `ConstellationIcon`, rendered to an image: once when
	/// nothing works (or with Reduce Motion), else 4 times a second from one loop that stops as soon as nothing works.
	/// The Dock only redraws on `display()`, so the frames are pushed rather than left to a live view. One renderer is
	/// reused for every frame so its view graph isn't rebuilt each time.
	@MainActor public final class DockTileController {
		private let workspace: Workspace
		private var watcher: Task<Void, Never>?
		private var animation: Task<Void, Never>?
		private var shown: DockConstellation?
		private let imageView = NSImageView()
		private let renderer = ImageRenderer(content: ConstellationIcon())
		static let frameInterval: Duration = .milliseconds(250)

		public init(workspace: Workspace) {
			self.workspace = workspace
			imageView.imageScaling = .scaleProportionallyUpOrDown
		}

		/// Starts following the workspace (once; later calls do nothing) until the app quits.
		public func start() {
			guard watcher == nil else { return }
			let workspace = workspace
			watcher = Task { [weak self] in
				for await state in Observations({ workspace.dockConstellation }) {
					self?.show(state)
				}
			}
		}

		private func show(_ state: DockConstellation) {
			guard state != shown else { return }
			shown = state
			animation?.cancel()
			animation = nil
			let dockTile = NSApp.dockTile
			dockTile.badgeLabel = state.badge
			guard state.nodes != DockConstellation.idle.nodes else {
				dockTile.contentView = nil
				dockTile.display()
				return
			}
			dockTile.contentView = imageView
			guard state.hasWorking, !Self.reducesMotion else { return draw(state, time: nil) }
			animation = Task { [weak self] in
				let start = ContinuousClock.now
				while !Task.isCancelled, !Self.reducesMotion {
					let elapsed = start.duration(to: .now)
					self?.draw(state, time: Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18)
					try? await Task.sleep(for: Self.frameInterval)
				}
				if !Task.isCancelled { self?.draw(state, time: nil) }
			}
		}

		private func draw(_ state: DockConstellation, time: TimeInterval?) {
			let dockTile = NSApp.dockTile
			imageView.frame = CGRect(origin: .zero, size: dockTile.size)
			renderer.content = ConstellationIcon(nodes: state.nodes, time: time)
			renderer.proposedSize = ProposedViewSize(dockTile.size)
			renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
			imageView.image = renderer.nsImage
			dockTile.display()
		}

		private static var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
	}
#endif

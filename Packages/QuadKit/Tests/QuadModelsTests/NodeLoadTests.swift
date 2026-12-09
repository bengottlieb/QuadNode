import Foundation
import Testing
@testable import QuadModels

/// A node's load in its snapshot: optional, tolerant, backward compatible, and bucketed so an idle Mac doesn't republish.
struct NodeLoadTests {
	static let gib: Int64 = 1 << 30

	@Test func roundTripsLoad() throws {
		var snapshot = NodeSnapshotTests.full
		snapshot.load = NodeLoad(cpuPercent: 40, availableMemoryBytes: 9 * Self.gib, totalMemoryBytes: 32 * Self.gib)
		let decoded = try NodeSnapshot.decode(snapshot.encoded())
		#expect(decoded == snapshot)
		#expect(decoded.version == NodeSnapshot.currentVersion)
	}

	@Test func snapshotWithoutLoadDecodesAndEncodesAsBefore() throws {
		let json = #"{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},"projects":[],"sessions":[]}"#
		let snapshot = try NodeSnapshot.decode(Data(json.utf8))
		#expect(snapshot.load == nil)
		#expect(!String(decoding: try snapshot.encoded(), as: UTF8.self).contains("load"))
	}

	@Test func badFieldsDoNotThrow() throws {
		let odd = #"{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},"load":{"cpuPercent":"busy","totalMemoryBytes":1073741824,"future":1}}"#
		#expect(try NodeSnapshot.decode(Data(odd.utf8)).load == NodeLoad(cpuPercent: 0, availableMemoryBytes: 0, totalMemoryBytes: Self.gib))
		let notAnObject = #"{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},"load":42}"#
		#expect(try NodeSnapshot.decode(Data(notAnObject.utf8)).load == nil)
	}

	@Test func firstSampleSnapsToTheNearestStep() {
		let load = NodeLoad.published(after: nil, cpuPercent: 37.4, availableMemoryBytes: 9 * Self.gib + Self.gib * 6 / 10, totalMemoryBytes: 32 * Self.gib - 4096)
		#expect(load == NodeLoad(cpuPercent: 40, availableMemoryBytes: 10 * Self.gib, totalMemoryBytes: 32 * Self.gib))
		#expect(NodeLoad.published(after: nil, cpuPercent: 104, availableMemoryBytes: -5, totalMemoryBytes: 8 * Self.gib).cpuPercent == 100)
		#expect(NodeLoad.published(after: nil, cpuPercent: -1, availableMemoryBytes: -5, totalMemoryBytes: 8 * Self.gib) == NodeLoad(cpuPercent: 0, availableMemoryBytes: 0, totalMemoryBytes: 8 * Self.gib))
	}

	@Test func smallSwingsKeepThePublishedFigure() {
		let published = NodeLoad(cpuPercent: 30, availableMemoryBytes: 9 * Self.gib, totalMemoryBytes: 32 * Self.gib)
		// Hovering around the 30/40 boundary, and memory within a GiB either way: unchanged, so nothing republishes.
		for cpu in [34.9, 35.1, 36, 25.5, 21] {
			let next = NodeLoad.published(after: published, cpuPercent: cpu, availableMemoryBytes: 9 * Self.gib + Self.gib / 2 + 1, totalMemoryBytes: 32 * Self.gib)
			#expect(next == published)
		}
		#expect(NodeLoad.published(after: published, cpuPercent: 30, availableMemoryBytes: 8 * Self.gib + 1, totalMemoryBytes: 32 * Self.gib) == published)
	}

	@Test func aFullStepMovesItToTheNearestStep() {
		let published = NodeLoad(cpuPercent: 30, availableMemoryBytes: 9 * Self.gib, totalMemoryBytes: 32 * Self.gib)
		#expect(NodeLoad.published(after: published, cpuPercent: 40, availableMemoryBytes: 9 * Self.gib, totalMemoryBytes: 32 * Self.gib).cpuPercent == 40)
		#expect(NodeLoad.published(after: published, cpuPercent: 77, availableMemoryBytes: 9 * Self.gib, totalMemoryBytes: 32 * Self.gib).cpuPercent == 80)
		#expect(NodeLoad.published(after: published, cpuPercent: 20, availableMemoryBytes: 9 * Self.gib, totalMemoryBytes: 32 * Self.gib).cpuPercent == 20)
		#expect(NodeLoad.published(after: published, cpuPercent: 30, availableMemoryBytes: 10 * Self.gib, totalMemoryBytes: 32 * Self.gib).availableMemoryBytes == 10 * Self.gib)
		#expect(NodeLoad.published(after: published, cpuPercent: 30, availableMemoryBytes: 5 * Self.gib + 100, totalMemoryBytes: 32 * Self.gib).availableMemoryBytes == 5 * Self.gib)
	}
}

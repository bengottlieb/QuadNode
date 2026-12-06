import Foundation
import Testing
@testable import QuadModels

/// A node's power in its snapshot: optional, tolerant, and backward compatible.
struct NodePowerTests {
	@Test func roundTripsPowerState() throws {
		var snapshot = NodeSnapshotTests.full
		snapshot.power = NodePower(source: NodePower.battery, isKeptAwake: false, asleepSince: NodeSnapshotTests.date - 120)
		let decoded = try NodeSnapshot.decode(snapshot.encoded())
		#expect(decoded == snapshot)
		#expect(decoded.power?.isOnBattery == true)
		#expect(decoded.version == NodeSnapshot.currentVersion)
	}

	@Test func snapshotWithoutPowerDecodesAndEncodesAsBefore() throws {
		let json = #"{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},"projects":[],"sessions":[]}"#
		let snapshot = try NodeSnapshot.decode(Data(json.utf8))
		#expect(snapshot.power == nil)
		#expect(!String(decoding: try snapshot.encoded(), as: UTF8.self).contains("power"))
	}

	@Test func unknownSourceIsKeptAndBadFieldsDoNotThrow() throws {
		let json = """
		{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},
		"power":{"source":"solar","isKeptAwake":true,"asleepSince":"2027-01-15T07:55:00Z","future":{"x":1}}}
		"""
		let power = try #require(try NodeSnapshot.decode(Data(json.utf8)).power)
		#expect(power.source == "solar" && power.isKeptAwake && !power.isOnBattery)
		#expect(power.asleepSince == Date(timeIntervalSince1970: 1_800_000_000 - 300))
		let odd = #"{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},"power":{"isKeptAwake":"yes","asleepSince":42}}"#
		#expect(try NodeSnapshot.decode(Data(odd.utf8)).power == NodePower(source: "", isKeptAwake: false))
		let notAnObject = #"{"generatedAt":"2027-01-15T08:00:00Z","node":{"id":"n"},"power":"ac"}"#
		#expect(try NodeSnapshot.decode(Data(notAnObject.utf8)).power == nil)
	}
}

import Foundation
import Testing
@testable import QuadDriver
import QuadModels

@Suite(.timeLimit(.minutes(1)))
struct DriverLifecycleTests {
	@Test func crashFinishesStreamWithStderrAndStatus() async throws {
		let (driver, reader) = try await FakeCLI.start("crash")
		var messages = reader
		_ = await messages.readToEnd()
		let termination = try #require(await driver.termination)
		#expect(termination.reason == .exited)
		#expect(termination.status == 3)
		#expect(termination.stderr.contains("fatal: something broke"))
		#expect(await driver.stderrText.contains("fatal: something broke"))
		await #expect(throws: CLIDriverError.notRunning) { try await driver.sendUserText("hello?") }
		await #expect(throws: CLIDriverError.notRunning) { try await driver.interrupt() }
	}

	@Test func stopClosesStdinAndProcessExitsCleanly() async throws {
		let (driver, reader) = try await FakeCLI.start("idle")
		var messages = reader
		#expect(await driver.isRunning)
		await driver.stop()
		_ = await messages.readToEnd()
		#expect(await driver.termination?.isSuccess == true)
		#expect(await !driver.isRunning)
	}

	@Test func stopTerminatesAProcessThatIgnoresEOF() async throws {
		let (driver, reader) = try await FakeCLI.start("stubborn")
		var messages = reader
		#expect(await driver.stop(gracePeriod: .milliseconds(300)))
		#expect(await !driver.isRunning)
		_ = await messages.readToEnd()
		let termination = try #require(await driver.termination)
		#expect(termination.reason == .signal)
		#expect(termination.status == SIGTERM)
	}

	@Test func stoppingBeforeStartPreventsAnyLaterLaunch() async throws {
		let driver = CLIDriver(configuration: try FakeCLI.configuration("idle"))
		#expect(await driver.stop())
		await #expect(throws: CancellationError.self) { try await driver.start() }
		#expect(await driver.executableURL == nil)
	}

	@Test func stopReportsTimeoutWhenTheProcessHasNotExited() async throws {
		let (driver, reader) = try await FakeCLI.start("delayed-exit")
		var messages = reader
		_ = await messages.read { $0.echoedStdin != nil }
		#expect(await !driver.stop(gracePeriod: .zero, terminationTimeout: .milliseconds(30)))
		#expect(await driver.isRunning)
		#expect(await driver.stop(gracePeriod: .seconds(3)))
		#expect(await !driver.isRunning)
	}

	@Test func startTwiceThrows() async throws {
		let (driver, _) = try await FakeCLI.start("idle")
		await #expect(throws: CLIDriverError.alreadyStarted) { try await driver.start() }
		await driver.stop()
	}

	@Test func missingExecutableThrows() async throws {
		let configuration = CLIConfiguration(workingDirectory: try FakeCLI.temporaryDirectory(), executableURL: URL(filePath: "/nonexistent/claude"))
		await #expect(throws: CLIDriverError.executableNotFound) { try await CLIDriver(configuration: configuration).start() }
	}
}

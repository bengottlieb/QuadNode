import Foundation
import QuadGuardCore

// Conversation guard hook helper: `quadnode-guard <session-start|stop|prompt|session-end>`, hook JSON on stdin.
// Always exits 0; it only ever blocks by printing a decision (see GuardCommand).
let input = FileHandle.standardInput.readDataToEndOfFile()
if let output = GuardCommand.run(arguments: CommandLine.arguments, input: input, environment: ProcessInfo.processInfo.environment) {
	FileHandle.standardOutput.write(output)
}
exit(0)

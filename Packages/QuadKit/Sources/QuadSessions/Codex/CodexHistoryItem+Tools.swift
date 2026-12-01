import Foundation
import QuadModels

extension CodexHistoryItem {
	func toolRows() -> [TranscriptItem] {
		switch raw["type"]?.stringValue {
		case "commandExecution":
			guard let command = raw["command"]?.stringValue else { return [] }
			let code = raw["exitCode"]
			let output = raw["aggregatedOutput"]?.stringValue ?? ""
			let failed = code?.doubleValue.map { $0 != 0 } ?? false
			let exitMessage = failed ? "Exit code \(code?.jsonString ?? "")" : ""
			return tool("Bash", input: .object(["command": .string(command)]), output: output.isEmpty ? exitMessage : output, failed: failed)
		case "mcpToolCall", "dynamicToolCall":
			guard let name = raw["tool"]?.stringValue else { return [] }
			let namespace = raw["server"]?.stringValue ?? raw["namespace"]?.stringValue
			let output = raw["error"]?["message"]?.stringValue ?? Self.text(raw["result"]?["content"] ?? raw["contentItems"])
			return tool([namespace, name].compactMap { $0 }.joined(separator: "."), input: raw["arguments"] ?? .null, output: output, failed: raw["success"]?.boolValue == false)
		case "functionCallOutput":
			guard let name = raw["name"]?.stringValue else { return [] }
			return tool(name, input: .null, output: Self.text(raw["output"]))
		case "webSearch":
			let results = raw["results"]?.arrayValue?.map(\.jsonString).joined(separator: "\n")
			return tool("WebSearch", input: .object(["query": raw["query"] ?? .null]), output: results ?? raw["action"]?["url"]?.stringValue ?? "")
		case "imageView":
			return tool("View image", input: raw, output: "")
		case "imageGeneration":
			let path = raw["savedPath"]?.stringValue
			let failure = raw["failure"]?["type"]?.stringValue
			let output = failure == "usageLimitExceeded" ? "Image generation limit reached" : path ?? ""
			return tool("Generate image", input: .object(["prompt": raw["revisedPrompt"] ?? .null]), output: output, failed: failure != nil)
		case "collabAgentToolCall":
			guard let name = raw["tool"]?.stringValue else { return [] }
			return tool(name, input: raw, output: raw["agentsStates"]?.jsonString ?? "")
		default:
			return []
		}
	}

	private static func text(_ output: JSONValue?) -> String {
		output?.stringValue ?? output?.arrayValue?.compactMap { $0["text"]?.stringValue }.joined(separator: "\n") ?? ""
	}

	func tool(_ name: String, input: JSONValue, output: String, fileID: String? = nil, failed: Bool = false) -> [TranscriptItem] {
		let callID = fileID ?? id
		let use = ToolUse(id: callID, name: name, input: input)
		let call = TranscriptItem(id: callID, date: date, kind: .toolUse(use))
		let status = raw["status"]?.stringValue
		guard status != "inProgress" else { return [call] }
		let isError = failed || ["failed", "declined", "interrupted"].contains(status)
		let text = output.isEmpty && isError ? (status == "declined" ? "Declined" : "Failed") : output
		let result = ToolResult(toolUseId: callID, isError: isError, text: text)
		return [call, TranscriptItem(id: callID + "#result", date: completedAt, kind: .toolResult(result))]
	}
}

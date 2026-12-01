import Foundation
import QuadModels
import SharedSettings

/// How transcripts are shown when a session has no view of its own (`SessionMetadata.transcriptMode`).
public struct DefaultTranscriptModeSetting: SettingsKey {
	public static let defaultValue = TranscriptMode.compact
}

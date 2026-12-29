import Foundation

/// Normalized OCR text observation in top-left origin coordinate space (0.0 ... 1.0).
/// When bridging from Apple Vision `VNRecognizedTextObservation`, convert y via:
/// `topY = 1.0 - boundingBox.maxY`.
public struct RecognizedTextLine: Codable, Sendable, Equatable {
    public let text: String
    public let minX: Double
    public let topY: Double
    public let width: Double
    public let height: Double
    public let confidence: Double

    public var maxX: Double { minX + width }
    public var midX: Double { minX + width / 2.0 }
    public var bottomY: Double { topY + height }

    public init(
        text: String,
        minX: Double,
        topY: Double,
        width: Double,
        height: Double,
        confidence: Double = 1.0
    ) {
        self.text = text
        self.minX = minX
        self.topY = topY
        self.width = width
        self.height = height
        self.confidence = confidence
    }
}

public struct ParsedScreenshotTranscript: Sendable, Equatable {
    public let contactName: String?
    public let messages: [ChatMessage]

    public init(contactName: String?, messages: [ChatMessage]) {
        self.contactName = contactName
        self.messages = messages
    }
}

/// Converts spatial OCR text boxes from a WeChat / Tantan / Soul / iMessage screenshot
/// into structured left(her) vs right(me) chat turns.
public struct VisionBubbleParser: Sendable {
    public init() {}

    public func parse(lines: [RecognizedTextLine]) -> ParsedScreenshotTranscript {
        let cleaned = lines
            .map { line in
                RecognizedTextLine(
                    text: line.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    minX: line.minX,
                    topY: line.topY,
                    width: line.width,
                    height: line.height,
                    confidence: line.confidence
                )
            }
            .filter { !$0.text.isEmpty }
            .sorted { lhs, rhs in
                if abs(lhs.topY - rhs.topY) < 0.012 {
                    return lhs.minX < rhs.minX
                }
                return lhs.topY < rhs.topY
            }

        let contactName = extractContactName(from: cleaned)

        struct ClassifiedLine {
            let speaker: ChatSpeaker
            let line: RecognizedTextLine
        }

        var classified: [ClassifiedLine] = []
        var activeTimestamp: String?

        for line in cleaned {
            // Skip iOS status bar & top navigation header
            if line.topY < 0.11 { continue }
            // Skip bottom input bar & keyboard area
            if line.topY > 0.87 { continue }

            // Check centered timestamps / system prompts
            if isCenteredSystemOrTimestamp(line) {
                if looksLikeTimestamp(line.text) {
                    activeTimestamp = line.text
                }
                continue
            }

            if let speaker = classifySpeaker(for: line) {
                classified.append(ClassifiedLine(speaker: speaker, line: line))
            }
        }

        // Merge consecutive lines belonging to the same visual chat bubble
        var messages: [ChatMessage] = []
        var currentSpeaker: ChatSpeaker?
        var currentTexts: [String] = []
        var currentConfidences: [Double] = []
        var lastLine: RecognizedTextLine?

        func flushBubble() {
            guard let speaker = currentSpeaker, !currentTexts.isEmpty else { return }
            let joined = joinBubbleLines(currentTexts)
            let avgConf = currentConfidences.reduce(0, +) / Double(max(1, currentConfidences.count))
            messages.append(
                ChatMessage(
                    speaker: speaker,
                    text: joined,
                    timestamp: activeTimestamp,
                    confidence: avgConf
                )
            )
            currentTexts = []
            currentConfidences = []
        }

        for item in classified {
            if let prevSpeaker = currentSpeaker, let prev = lastLine {
                let verticalGap = item.line.topY - prev.bottomY
                let threshold = max(prev.height * 1.45, 0.032)
                let sameBubble = (prevSpeaker == item.speaker) && (verticalGap <= threshold)
                if sameBubble {
                    currentTexts.append(item.line.text)
                    currentConfidences.append(item.line.confidence)
                    lastLine = item.line
                    continue
                } else {
                    flushBubble()
                }
            }

            currentSpeaker = item.speaker
            currentTexts = [item.line.text]
            currentConfidences = [item.line.confidence]
            lastLine = item.line
        }
        flushBubble()

        return ParsedScreenshotTranscript(contactName: contactName, messages: messages)
    }

    private func extractContactName(from lines: [RecognizedTextLine]) -> String? {
        let headerCandidates = lines.filter { line in
            line.topY >= 0.05 && line.topY <= 0.108 &&
            abs(line.midX - 0.5) <= 0.18 &&
            !looksLikeStatusBarArtifact(line.text)
        }
        return headerCandidates.first?.text
    }

    private func classifySpeaker(for line: RecognizedTextLine) -> ChatSpeaker? {
        // Right side (my green/blue bubble): right edge sits near avatar margin (> 0.68) and not starting near left margin
        if line.maxX >= 0.70 && line.minX >= 0.19 {
            return .me
        }
        // Left side (her white/gray bubble): starts near left avatar margin (< 0.30)
        if line.minX <= 0.30 && line.maxX <= 0.86 {
            return .her
        }
        // Fallback by horizontal center
        return line.midX > 0.54 ? .me : .her
    }

    private func isCenteredSystemOrTimestamp(_ line: RecognizedTextLine) -> Bool {
        let isCentered = abs(line.midX - 0.5) <= 0.15 && line.width <= 0.52
        if !isCentered { return false }
        if looksLikeTimestamp(line.text) { return true }
        let systemKeywords = ["撤回了一条消息", "拍了拍", "以上是打招呼", "你们已经成为好友", "开始聊天", "对方正在输入"]
        return systemKeywords.contains { line.text.contains($0) }
    }

    private func looksLikeTimestamp(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) != nil {
            return true
        }
        let timePrefixes = ["昨天", "前天", "星期", "周", "上午", "下午", "凌晨", "晚上"]
        if timePrefixes.contains(where: { trimmed.hasPrefix($0) }) && trimmed.contains(":") {
            return true
        }
        if trimmed.range(of: #"^\d{1,2}月\d{1,2}日"#, options: .regularExpression) != nil {
            return true
        }
        return false
    }

    private func looksLikeStatusBarArtifact(_ text: String) -> Bool {
        if looksLikeTimestamp(text) { return true }
        let artifacts = ["5G", "4G", "LTE", "Wi-Fi", "微信", "返回", "<", "···", "..."]
        return artifacts.contains(text)
    }

    private func joinBubbleLines(_ parts: [String]) -> String {
        var result = ""
        for part in parts {
            if result.isEmpty {
                result = part
            } else if let lastScalar = result.unicodeScalars.last,
                      let firstScalar = part.unicodeScalars.first,
                      lastScalar.isASCII && firstScalar.isASCII {
                result += " " + part
            } else {
                result += part
            }
        }
        return result
    }
}

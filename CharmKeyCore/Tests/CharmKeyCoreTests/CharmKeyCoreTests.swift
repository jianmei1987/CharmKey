import XCTest
@testable import CharmKeyCore

final class CharmKeyCoreTests: XCTestCase {
    func testVisionBubbleParserSeparatesLeftAndRightBubblesAndMergesMultiline() {
        let parser = VisionBubbleParser()
        let lines: [RecognizedTextLine] = [
            // Status bar
            RecognizedTextLine(text: "23:18", minX: 0.06, topY: 0.02, width: 0.12, height: 0.02),
            RecognizedTextLine(text: "5G", minX: 0.82, topY: 0.02, width: 0.08, height: 0.02),
            // Navigation header contact name
            RecognizedTextLine(text: "小鹿", minX: 0.44, topY: 0.072, width: 0.12, height: 0.026),
            // Centered timestamp
            RecognizedTextLine(text: "23:14", minX: 0.44, topY: 0.14, width: 0.12, height: 0.018),
            // Her two-line bubble (left)
            RecognizedTextLine(text: "刚洗完澡准备躺平了，", minX: 0.17, topY: 0.19, width: 0.45, height: 0.025),
            RecognizedTextLine(text: "今天上班真的累死我啦", minX: 0.17, topY: 0.22, width: 0.47, height: 0.025),
            // My reply bubble (right)
            RecognizedTextLine(text: "辛苦打工人，今晚奖励点啥？", minX: 0.30, topY: 0.31, width: 0.53, height: 0.025),
            // Her next bubble (left)
            RecognizedTextLine(text: "啥也没点，突然觉得好无聊，你睡了吗", minX: 0.17, topY: 0.41, width: 0.62, height: 0.025),
            // Bottom input bar noise
            RecognizedTextLine(text: "按住 说话", minX: 0.35, topY: 0.92, width: 0.30, height: 0.03)
        ]

        let result = parser.parse(lines: lines)

        XCTAssertEqual(result.contactName, "小鹿")
        XCTAssertEqual(result.messages.count, 3)
        XCTAssertEqual(result.messages[0].speaker, .her)
        XCTAssertEqual(result.messages[0].text, "刚洗完澡准备躺平了，今天上班真的累死我啦")
        XCTAssertEqual(result.messages[1].speaker, .me)
        XCTAssertEqual(result.messages[1].text, "辛苦打工人，今晚奖励点啥？")
        XCTAssertEqual(result.messages[2].speaker, .her)
        XCTAssertEqual(result.messages[2].text, "啥也没点，突然觉得好无聊，你睡了吗")
    }

    func testAppGroupStorePersistsSnapshotAndProfiles() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = AppGroupStore(directoryURL: tempDir)
        let customProfile = CrushProfile(
            id: "crush-test",
            nickname: "林妹妹",
            stage: .askingOut,
            personalityTags: ["文艺"],
            interests: ["画展"]
        )
        try store.upsertProfile(customProfile)

        let matched = store.matchOrDefaultProfile(contactName: "林妹妹")
        XCTAssertEqual(matched.id, "crush-test")
        XCTAssertEqual(matched.stage, .askingOut)

        let insight = SubtextInsight(
            herMood: "轻松愉快",
            intentSummary: "适合发出低压力邀约",
            temperatureScore: 85,
            doAdvice: "给二选一",
            dontAdvice: "别太急"
        )
        let suggestion = ReplySuggestion(
            text: "周末看展还是去喝那家手冲？",
            persona: .smoothInvite,
            styleTag: "二选一邀约",
            rationale: "降低决策负担"
        )
        let snapshot = SharedKeyboardSnapshot(
            activeCrushID: customProfile.id,
            contactName: customProfile.nickname,
            stage: .askingOut,
            selectedPersona: .smoothInvite,
            intensity: 4,
            messages: [ChatMessage(speaker: .her, text: "这周末好像没事干")],
            insight: insight,
            suggestions: [suggestion]
        )

        try store.saveSnapshot(snapshot)
        let reloaded = store.loadSnapshot()
        XCTAssertEqual(reloaded?.contactName, "林妹妹")
        XCTAssertEqual(reloaded?.suggestions.first?.text, "周末看展还是去喝那家手冲？")
    }

    func testOfflineCharmEnginePrioritizesRequestedPersonaAndDetectsWasteTest() {
        let engine = OfflineCharmEngine()
        let crush = CrushProfile.sampleProfiles[1]
        let (insight, suggestions) = engine.generate(
            messages: [ChatMessage(speaker: .her, text: "你这么会说话，是不是平时对每个女生都这样啊？")],
            crush: crush,
            persona: .pushPull,
            intensity: 4
        )

        XCTAssertGreaterThanOrEqual(insight.temperatureScore, 75)
        XCTAssertFalse(suggestions.isEmpty)
        XCTAssertEqual(suggestions.first?.persona, .pushPull)
    }

    func testAPIClientFallsBackToOfflineWhenServerUnavailable() async throws {
        let client = CharmKeyAPIClient(timeoutInterval: 1.0)
        let unreachableConfig = ServerConfig(baseURL: "http://127.0.0.1:59999")
        let crush = CrushProfile.sampleProfiles[0]

        let result = try await client.generateReplies(
            messages: crush.recentMessages,
            crush: crush,
            persona: .sweetFlirt,
            intensity: 4,
            config: unreachableConfig,
            fallbackToOfflineOnError: true
        )

        XCTAssertTrue(result.usedMockMode)
        XCTAssertEqual(result.suggestions.first?.persona, .sweetFlirt)
        XCTAssertFalse(result.suggestions.isEmpty)
    }
}

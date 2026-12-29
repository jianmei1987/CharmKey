#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CORE_SRC="$ROOT_DIR/CharmKeyCore/Sources/CharmKeyCore"
TMP_BIN="/tmp/charmkey_core_test_runner"
TMP_MAIN="/tmp/charmkey_core_test_main.swift"

cat > "$TMP_MAIN" <<'EOF'
import Foundation

@main
struct CharmKeyCoreTestRunner {
    static func assertEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String, file: StaticString = #file, line: UInt = #line) {
        if lhs != rhs {
            fputs("FAIL [\(file):\(line)] \(message): got '\(lhs)', expected '\(rhs)'\n", stderr)
            exit(1)
        }
    }

    static func assertTrue(_ cond: Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
        if !cond {
            fputs("FAIL [\(file):\(line)] \(message)\n", stderr)
            exit(1)
        }
    }

    static func main() async {
        print("Running CharmKeyCore Swift test suite...")

        // 1. VisionBubbleParser spatial separation & multi-line merging
        let parser = VisionBubbleParser()
        let lines: [RecognizedTextLine] = [
            RecognizedTextLine(text: "23:18", minX: 0.06, topY: 0.02, width: 0.12, height: 0.02),
            RecognizedTextLine(text: "5G", minX: 0.82, topY: 0.02, width: 0.08, height: 0.02),
            RecognizedTextLine(text: "小鹿", minX: 0.44, topY: 0.072, width: 0.12, height: 0.026),
            RecognizedTextLine(text: "23:14", minX: 0.44, topY: 0.14, width: 0.12, height: 0.018),
            RecognizedTextLine(text: "刚洗完澡准备躺平了，", minX: 0.17, topY: 0.19, width: 0.45, height: 0.025),
            RecognizedTextLine(text: "今天上班真的累死我啦", minX: 0.17, topY: 0.22, width: 0.47, height: 0.025),
            RecognizedTextLine(text: "辛苦打工人，今晚奖励点啥？", minX: 0.30, topY: 0.31, width: 0.53, height: 0.025),
            RecognizedTextLine(text: "啥也没点，突然觉得好无聊，你睡了吗", minX: 0.17, topY: 0.41, width: 0.62, height: 0.025),
            RecognizedTextLine(text: "按住 说话", minX: 0.35, topY: 0.92, width: 0.30, height: 0.03)
        ]
        let parsed = parser.parse(lines: lines)
        assertEqual(parsed.contactName, "小鹿", "Contact name extracted from header")
        assertEqual(parsed.messages.count, 3, "Merged into 3 chat turns")
        assertEqual(parsed.messages[0].speaker, .her, "Turn 0 speaker")
        assertEqual(parsed.messages[0].text, "刚洗完澡准备躺平了，今天上班真的累死我啦", "Turn 0 merged text")
        assertEqual(parsed.messages[1].speaker, .me, "Turn 1 speaker")
        assertEqual(parsed.messages[2].speaker, .her, "Turn 2 speaker")
        print("  [PASS] testVisionBubbleParserSeparatesLeftAndRightBubblesAndMergesMultiline")

        // 2. AppGroupStore persistence & nickname matching
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        do {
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
            assertEqual(matched.id, "crush-test", "Matched crush profile by nickname")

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
            assertEqual(reloaded?.contactName, "林妹妹", "Snapshot contact persisted")
            assertEqual(reloaded?.suggestions.first?.text, "周末看展还是去喝那家手冲？", "Snapshot suggestion persisted")
            print("  [PASS] testAppGroupStorePersistsSnapshotAndProfiles")
        } catch {
            fputs("FAIL AppGroupStore error: \(error)\n", stderr)
            exit(1)
        }

        // 3. OfflineCharmEngine waste-test detection & persona prioritization
        let engine = OfflineCharmEngine()
        let (insight, suggestions) = engine.generate(
            messages: [ChatMessage(speaker: .her, text: "你这么会说话，是不是平时对每个女生都这样啊？")],
            crush: CrushProfile.sampleProfiles[1],
            persona: .pushPull,
            intensity: 4
        )
        assertTrue(insight.temperatureScore >= 75, "Waste test should yield high temperature")
        assertEqual(suggestions.first?.persona, .pushPull, "Requested persona prioritized first")
        print("  [PASS] testOfflineCharmEnginePrioritizesRequestedPersonaAndDetectsWasteTest")

        // 4. CharmKeyAPIClient graceful fallback when server unreachable
        let client = CharmKeyAPIClient(timeoutInterval: 1.0)
        do {
            let result = try await client.generateReplies(
                messages: CrushProfile.sampleProfiles[0].recentMessages,
                crush: CrushProfile.sampleProfiles[0],
                persona: .sweetFlirt,
                intensity: 4,
                config: ServerConfig(baseURL: "http://127.0.0.1:59999"),
                fallbackToOfflineOnError: true
            )
            assertTrue(result.usedMockMode, "Fallback mode flagged")
            assertEqual(result.suggestions.first?.persona, .sweetFlirt, "Fallback respects persona")
            print("  [PASS] testAPIClientFallsBackToOfflineWhenServerUnavailable")
        } catch {
            fputs("FAIL APIClient fallback error: \(error)\n", stderr)
            exit(1)
        }

        print("All 4 CharmKeyCore Swift tests passed!")
    }
}
EOF

swiftc -swift-version 5 \
  "$CORE_SRC/Models.swift" \
  "$CORE_SRC/VisionBubbleParser.swift" \
  "$CORE_SRC/AppGroupStore.swift" \
  "$CORE_SRC/OfflineCharmEngine.swift" \
  "$CORE_SRC/CharmKeyAPIClient.swift" \
  "$TMP_MAIN" \
  -o "$TMP_BIN"

"$TMP_BIN"
rm -f "$TMP_BIN" "$TMP_MAIN"

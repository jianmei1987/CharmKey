import AppIntents
import UIKit
import UniformTypeIdentifiers
import CharmKeyCore

/// iOS 16+ App Intent invoked by Apple Shortcuts (bound to Settings -> Accessibility -> Touch -> Back Tap).
/// Flow: Double-Tap Back of iPhone -> Take Screenshot -> Run `AnalyzeChatScreenshotIntent`
/// -> Vision OCR + Backend Vision LLM -> Save to App Group -> Keyboard Extension updates immediately.
struct AnalyzeChatScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "分析聊天截屏并生成高情商回复"
    static var description = IntentDescription("自动识别聊天截屏中的对话记录，通过高情商引擎生成回复并同步到 CharmKey 键盘。")
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "聊天截屏",
        description: "传入快捷指令「截屏」动作生成的图片"
    )
    var screenshot: IntentFile

    @Parameter(title: "回复风格（可选）")
    var personaName: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = AppGroupStore.shared
        let config = store.loadConfig()
        let ocrService = ScreenshotOCRService()
        let apiClient = CharmKeyAPIClient()

        guard let image = UIImage(data: screenshot.data) else {
            return .result(dialog: "未能读取到截屏图片，请重试轻点背面。")
        }

        let ocrResult = try await ocrService.process(
            image: image,
            includeBase64: !config.preferOnDeviceOCR
        )

        let matchedCrush = store.matchOrDefaultProfile(contactName: ocrResult.transcript.contactName)
        let chosenPersona = resolvePersona(from: personaName) ?? config.defaultPersona

        let analysis = try await apiClient.analyzeScreenshot(
            imageBase64: ocrResult.compressedImageBase64,
            ocrMessages: ocrResult.transcript.messages,
            detectedContactName: ocrResult.transcript.contactName,
            crush: matchedCrush,
            persona: chosenPersona,
            intensity: config.flirtingIntensity,
            config: config,
            fallbackToOfflineOnError: true
        )

        let finalContactName = analysis.detectedContactName ?? ocrResult.transcript.contactName ?? matchedCrush.nickname

        // Update crush profile's recent messages memory
        var updatedCrush = matchedCrush
        if !analysis.messages.isEmpty {
            updatedCrush.recentMessages = Array(analysis.messages.suffix(12))
            updatedCrush.updatedAt = Date()
            try? store.upsertProfile(updatedCrush)
        }

        let snapshot = SharedKeyboardSnapshot(
            activeCrushID: updatedCrush.id,
            contactName: finalContactName,
            stage: updatedCrush.stage,
            selectedPersona: chosenPersona,
            intensity: config.flirtingIntensity,
            messages: analysis.messages,
            insight: analysis.insight,
            suggestions: analysis.suggestions,
            updatedAt: Date(),
            captureMethod: "back_tap_screenshot"
        )
        try store.saveSnapshot(snapshot)

        let topReply = analysis.suggestions.first?.text ?? "已生成高情商回复"
        return .result(
            dialog: "✨ 已识图「\(finalContactName)」(\(analysis.insight.herMood))，键盘已就绪：\(topReply)"
        )
    }

    private func resolvePersona(from raw: String?) -> ReplyPersona? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        return ReplyPersona.allCases.first { $0.title == raw || $0.shortTitle == raw || $0.rawValue == raw }
    }
}

struct CharmKeyShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AnalyzeChatScreenshotIntent(),
            phrases: [
                "用 \(.applicationName) 分析聊天截屏",
                "用 \(.applicationName) 生成高情商回复"
            ],
            shortTitle: "截屏生成高情商回复",
            systemImageName: "sparkles.rectangle.stack"
        )
    }
}

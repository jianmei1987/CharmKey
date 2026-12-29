import SwiftUI
import UIKit
import CharmKeyCore

@MainActor
final class KeyboardViewModel: ObservableObject {
    @Published var snapshot: SharedKeyboardSnapshot?
    @Published var selectedPersona: ReplyPersona = .humorousTease
    @Published var intensity: Int = 3
    @Published var isRefreshing = false
    @Published var statusBanner: String?

    private let store = AppGroupStore.shared
    private let apiClient = CharmKeyAPIClient(timeoutInterval: 10.0)
    private let offlineEngine = OfflineCharmEngine()

    init() {
        reloadFromAppGroup()
    }

    func reloadFromAppGroup() {
        let config = store.loadConfig()
        if let saved = store.loadSnapshot() {
            snapshot = saved
            selectedPersona = saved.selectedPersona
            intensity = saved.intensity
            statusBanner = nil
        } else {
            // Seed with sample profile so the keyboard is immediately useful on first launch
            let crush = store.loadProfiles().first ?? CrushProfile.sampleProfiles[0]
            let generated = offlineEngine.generate(
                messages: crush.recentMessages,
                crush: crush,
                persona: config.defaultPersona,
                intensity: config.flirtingIntensity
            )
            selectedPersona = config.defaultPersona
            intensity = config.flirtingIntensity
            snapshot = SharedKeyboardSnapshot(
                activeCrushID: crush.id,
                contactName: crush.nickname,
                stage: crush.stage,
                selectedPersona: config.defaultPersona,
                intensity: config.flirtingIntensity,
                messages: crush.recentMessages,
                insight: generated.insight,
                suggestions: generated.suggestions,
                captureMethod: "initial_demo"
            )
        }
    }

    func syncLatestFromCloud(hasFullAccess: Bool) async {
        guard hasFullAccess else {
            statusBanner = "请先在系统设置开启「允许完全访问」以自动拉取云端识图结果"
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }

        let config = store.loadConfig()
        do {
            if let cloudSnap = try await apiClient.fetchLatestSnapshot(config: config) {
                try? store.saveSnapshot(cloudSnap)
                snapshot = cloudSnap
                selectedPersona = cloudSnap.selectedPersona
                intensity = cloudSnap.intensity
                statusBanner = nil
            }
        } catch {
            // Keep existing local snapshot if offline
            statusBanner = "云端同步暂不可用，已显示本地缓存"
        }
    }

    func switchPersona(_ persona: ReplyPersona) async {
        selectedPersona = persona
        await refreshReplies(customMessage: nil)
    }

    func cycleIntensity() async {
        intensity = intensity >= 5 ? 1 : intensity + 1
        await refreshReplies(customMessage: nil)
    }

    func readClipboardAndGenerate(hasFullAccess: Bool) async {
        guard hasFullAccess else {
            statusBanner = "请先在系统设置中开启「允许完全访问」"
            return
        }
        guard let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            statusBanner = "剪贴板为空，可轻点手机背面直接截屏识图"
            return
        }
        statusBanner = "已读取剪贴板，正在生成高情商回复..."
        await refreshReplies(customMessage: ChatMessage(speaker: .her, text: text))
    }

    func recordSentReply(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let crushID = snapshot?.activeCrushID else { return }
        let msg = ChatMessage(speaker: .me, text: trimmed)
        let config = store.loadConfig()
        Task {
            _ = try? await apiClient.appendMessages(
                profileID: crushID,
                messages: [msg],
                source: "keyboard_sent",
                config: config
            )
        }
    }

    func refreshReplies(customMessage: ChatMessage? = nil) async {
        isRefreshing = true
        defer { isRefreshing = false }

        let config = store.loadConfig()
        let crush = store.matchOrDefaultProfile(contactName: snapshot?.contactName)
        var messages = snapshot?.messages ?? crush.recentMessages
        if let custom = customMessage {
            messages.append(custom)
        }

        do {
            let result = try await apiClient.generateReplies(
                messages: messages,
                crush: crush,
                persona: selectedPersona,
                intensity: intensity,
                config: config,
                fallbackToOfflineOnError: true
            )
            let updated = SharedKeyboardSnapshot(
                activeCrushID: crush.id,
                contactName: result.detectedContactName ?? crush.nickname,
                stage: crush.stage,
                selectedPersona: selectedPersona,
                intensity: intensity,
                messages: messages,
                insight: result.insight,
                suggestions: result.suggestions,
                updatedAt: Date(),
                captureMethod: customMessage != nil ? "clipboard_quick_read" : "keyboard_refresh"
            )
            try? store.saveSnapshot(updated)
            snapshot = updated
            statusBanner = result.usedMockMode ? "离线高情商引擎已更新" : "AI 回复已刷新"
        } catch {
            statusBanner = "刷新失败：\(error.localizedDescription)"
        }
    }
}

import SwiftUI
import CharmKeyCore

@MainActor
final class CharmKeyAppViewModel: ObservableObject {
    @Published var config: ServerConfig
    @Published var profiles: [CrushProfile]
    @Published var selectedCrushID: String
    @Published var selectedPersona: ReplyPersona
    @Published var intensity: Int
    @Published var latestSnapshot: SharedKeyboardSnapshot?
    @Published var isAnalyzing = false
    @Published var healthStatusText = "未检测"
    @Published var healthOK = false
    @Published var errorMessage: String?

    private let store = AppGroupStore.shared
    private let apiClient = CharmKeyAPIClient()
    private let ocrService = ScreenshotOCRService()

    init() {
        let loadedConfig = store.loadConfig()
        let loadedProfiles = store.loadProfiles()
        self.config = loadedConfig
        self.profiles = loadedProfiles
        self.selectedCrushID = loadedProfiles.first?.id ?? ""
        self.selectedPersona = loadedConfig.defaultPersona
        self.intensity = loadedConfig.flirtingIntensity
        self.latestSnapshot = store.loadSnapshot()
    }

    var activeCrush: CrushProfile {
        profiles.first(where: { $0.id == selectedCrushID }) ?? profiles.first ?? CrushProfile.sampleProfiles[0]
    }

    func saveConfig() {
        var updated = config
        updated.defaultPersona = selectedPersona
        updated.flirtingIntensity = intensity
        config = updated
        try? store.saveConfig(updated)
    }

    func testServerHealth() async {
        saveConfig()
        healthStatusText = "连接中..."
        do {
            let health = try await apiClient.checkHealth(config: config)
            healthOK = (health.status == "ok")
            let modeLabel = health.mode == "live_llm" ? "真实大模型 (\(health.chatModel))" : "本地高情商演示引擎"
            healthStatusText = "已连接 · \(modeLabel)"
        } catch {
            healthOK = false
            healthStatusText = "连接失败：\(error.localizedDescription)"
        }
    }

    func analyzeScreenshotImage(_ image: UIImage) async {
        isAnalyzing = true
        errorMessage = nil
        defer { isAnalyzing = false }

        do {
            let ocr = try await ocrService.process(image: image, includeBase64: !config.preferOnDeviceOCR)
            let matched = store.matchOrDefaultProfile(contactName: ocr.transcript.contactName)
            let crush = ocr.transcript.contactName != nil ? matched : activeCrush

            let result = try await apiClient.analyzeScreenshot(
                imageBase64: ocr.compressedImageBase64,
                ocrMessages: ocr.transcript.messages,
                detectedContactName: ocr.transcript.contactName,
                crush: crush,
                persona: selectedPersona,
                intensity: intensity,
                config: config,
                fallbackToOfflineOnError: true
            )

            persistResult(result, for: crush, method: "app_screenshot_upload")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func generateForActiveCrush() async {
        isAnalyzing = true
        errorMessage = nil
        defer { isAnalyzing = false }

        do {
            let crush = activeCrush
            let result = try await apiClient.generateReplies(
                messages: crush.recentMessages,
                crush: crush,
                persona: selectedPersona,
                intensity: intensity,
                config: config,
                fallbackToOfflineOnError: true
            )
            persistResult(result, for: crush, method: "manual_context")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func upsertProfile(_ profile: CrushProfile) {
        try? store.upsertProfile(profile)
        profiles = store.loadProfiles()
        selectedCrushID = profile.id
        Task {
            if let synced = try? await apiClient.syncProfile(profile, config: config) {
                try? store.upsertProfile(synced)
                profiles = store.loadProfiles()
            }
        }
    }

    func syncProfilesFromCloud() async {
        if let cloudProfiles = try? await apiClient.fetchProfiles(config: config), !cloudProfiles.isEmpty {
            try? store.saveProfiles(cloudProfiles)
            profiles = cloudProfiles
            if !profiles.contains(where: { $0.id == selectedCrushID }) {
                selectedCrushID = profiles.first?.id ?? ""
            }
        }
    }

    func reloadFromAppGroup() {
        profiles = store.loadProfiles()
        latestSnapshot = store.loadSnapshot()
    }

    private func persistResult(_ result: ScreenshotAnalysisResult, for crush: CrushProfile, method: String) {
        var updatedCrush = crush
        if !result.messages.isEmpty {
            updatedCrush.recentMessages = Array(result.messages.suffix(12))
            updatedCrush.updatedAt = Date()
            try? store.upsertProfile(updatedCrush)
            profiles = store.loadProfiles()
        }

        let snapshot = SharedKeyboardSnapshot(
            activeCrushID: updatedCrush.id,
            contactName: result.detectedContactName ?? updatedCrush.nickname,
            stage: updatedCrush.stage,
            selectedPersona: selectedPersona,
            intensity: intensity,
            messages: result.messages,
            insight: result.insight,
            suggestions: result.suggestions,
            updatedAt: Date(),
            captureMethod: method
        )
        try? store.saveSnapshot(snapshot)
        latestSnapshot = snapshot
    }
}

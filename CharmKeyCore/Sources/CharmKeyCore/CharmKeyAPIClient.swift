import Foundation

public enum CharmKeyAPIError: Error, LocalizedError, Sendable {
    case invalidURL(String)
    case httpError(Int, String)
    case decodingError(String)
    case networkError(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let url): return "服务端地址无效：\(url)"
        case .httpError(let code, let body): return "服务返回异常 (\(code))：\(body)"
        case .decodingError(let msg): return "响应解析失败：\(msg)"
        case .networkError(let msg): return "网络请求失败：\(msg)"
        }
    }
}

public struct ServerHealthResponse: Codable, Sendable, Equatable {
    public let status: String
    public let mode: String
    public let chatModel: String
    public let visionModel: String
    public let version: String
}

public struct ScreenshotToRepliesRequest: Codable, Sendable {
    public let imageBase64: String?
    public let ocrMessages: [ChatMessage]?
    public let detectedContactName: String?
    public let crushProfile: CrushProfile
    public let persona: ReplyPersona
    public let intensity: Int

    public init(
        imageBase64: String?,
        ocrMessages: [ChatMessage]?,
        detectedContactName: String?,
        crushProfile: CrushProfile,
        persona: ReplyPersona,
        intensity: Int
    ) {
        self.imageBase64 = imageBase64
        self.ocrMessages = ocrMessages
        self.detectedContactName = detectedContactName
        self.crushProfile = crushProfile
        self.persona = persona
        self.intensity = intensity
    }
}

public struct GenerateRepliesRequest: Codable, Sendable {
    public let messages: [ChatMessage]
    public let crushProfile: CrushProfile
    public let persona: ReplyPersona
    public let intensity: Int

    public init(
        messages: [ChatMessage],
        crushProfile: CrushProfile,
        persona: ReplyPersona,
        intensity: Int
    ) {
        self.messages = messages
        self.crushProfile = crushProfile
        self.persona = persona
        self.intensity = intensity
    }
}

public struct ProfilesListResponse: Codable, Sendable {
    public let profiles: [CrushProfile]
}

public struct ProfileSingleResponse: Codable, Sendable {
    public let profile: CrushProfile
}

public struct AppendMessagesPayload: Codable, Sendable {
    public let messages: [ChatMessage]
    public let source: String
}

public struct SnapshotEnvelope: Codable, Sendable {
    public let snapshot: SharedKeyboardSnapshot?
}

public final class CharmKeyAPIClient: @unchecked Sendable {
    private let session: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let fallbackEngine = OfflineCharmEngine()

    public init(timeoutInterval: TimeInterval = 18.0) {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = timeoutInterval
        config.timeoutIntervalForResource = timeoutInterval + 5.0
        self.session = URLSession(configuration: config)

        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601

        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    public func checkHealth(config: ServerConfig) async throws -> ServerHealthResponse {
        let url = try makeURL(base: config.baseURL, path: "/api/v1/health")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyAuth(to: &request, config: config)
        return try await perform(request, as: ServerHealthResponse.self)
    }

    /// Fetches the latest Back-Tap screenshot & replies snapshot from cloud storage.
    /// Allows Free Personal Apple IDs to sync between Shortcut/App and Keyboard Extension without App Groups!
    public func fetchLatestSnapshot(config: ServerConfig) async throws -> SharedKeyboardSnapshot? {
        let url = try makeURL(base: config.baseURL, path: "/api/v1/snapshot/latest")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyAuth(to: &request, config: config)
        let envelope = try await perform(request, as: SnapshotEnvelope.self)
        return envelope.snapshot
    }

    public func pushSnapshot(_ snapshot: SharedKeyboardSnapshot, config: ServerConfig) async throws {
        let url = try makeURL(base: config.baseURL, path: "/api/v1/snapshot/latest")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyAuth(to: &request, config: config)
        request.httpBody = try encoder.encode(SnapshotEnvelope(snapshot: snapshot))
        _ = try await perform(request, as: SnapshotEnvelope.self)
    }

    public func fetchProfiles(config: ServerConfig) async throws -> [CrushProfile] {
        let url = try makeURL(base: config.baseURL, path: "/api/v1/profiles")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyAuth(to: &request, config: config)
        let response = try await perform(request, as: ProfilesListResponse.self)
        return response.profiles
    }

    public func syncProfile(_ profile: CrushProfile, config: ServerConfig) async throws -> CrushProfile {
        let url = try makeURL(base: config.baseURL, path: "/api/v1/profiles")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyAuth(to: &request, config: config)
        request.httpBody = try encoder.encode(profile)
        let response = try await perform(request, as: ProfileSingleResponse.self)
        return response.profile
    }

    public func appendMessages(
        profileID: String,
        messages: [ChatMessage],
        source: String = "keyboard",
        config: ServerConfig
    ) async throws -> CrushProfile {
        let encodedID = profileID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? profileID
        let url = try makeURL(base: config.baseURL, path: "/api/v1/profiles/\(encodedID)/messages")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyAuth(to: &request, config: config)
        request.httpBody = try encoder.encode(AppendMessagesPayload(messages: messages, source: source))
        let response = try await perform(request, as: ProfileSingleResponse.self)
        return response.profile
    }

    public func analyzeScreenshot(
        imageBase64: String?,
        ocrMessages: [ChatMessage]?,
        detectedContactName: String?,
        crush: CrushProfile,
        persona: ReplyPersona,
        intensity: Int,
        config: ServerConfig,
        fallbackToOfflineOnError: Bool = true
    ) async throws -> ScreenshotAnalysisResult {
        let payload = ScreenshotToRepliesRequest(
            imageBase64: imageBase64,
            ocrMessages: ocrMessages,
            detectedContactName: detectedContactName,
            crushProfile: crush,
            persona: persona,
            intensity: intensity
        )

        do {
            let url = try makeURL(base: config.baseURL, path: "/api/v1/screenshot-to-replies")
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            applyAuth(to: &request, config: config)
            request.httpBody = try encoder.encode(payload)
            return try await perform(request, as: ScreenshotAnalysisResult.self)
        } catch {
            guard fallbackToOfflineOnError else { throw error }
            let msgs = (ocrMessages?.isEmpty == false) ? ocrMessages! : crush.recentMessages
            let generated = fallbackEngine.generate(
                messages: msgs,
                crush: crush,
                persona: persona,
                intensity: intensity
            )
            return ScreenshotAnalysisResult(
                detectedContactName: detectedContactName ?? crush.nickname,
                messages: msgs,
                insight: generated.insight,
                suggestions: generated.suggestions,
                capturedAt: Date(),
                sourceAppHint: "OfflineFallback",
                usedMockMode: true
            )
        }
    }

    public func generateReplies(
        messages: [ChatMessage],
        crush: CrushProfile,
        persona: ReplyPersona,
        intensity: Int,
        config: ServerConfig,
        fallbackToOfflineOnError: Bool = true
    ) async throws -> ScreenshotAnalysisResult {
        let payload = GenerateRepliesRequest(
            messages: messages,
            crushProfile: crush,
            persona: persona,
            intensity: intensity
        )

        do {
            let url = try makeURL(base: config.baseURL, path: "/api/v1/generate-replies")
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            applyAuth(to: &request, config: config)
            request.httpBody = try encoder.encode(payload)
            return try await perform(request, as: ScreenshotAnalysisResult.self)
        } catch {
            guard fallbackToOfflineOnError else { throw error }
            let generated = fallbackEngine.generate(
                messages: messages,
                crush: crush,
                persona: persona,
                intensity: intensity
            )
            return ScreenshotAnalysisResult(
                detectedContactName: crush.nickname,
                messages: messages,
                insight: generated.insight,
                suggestions: generated.suggestions,
                capturedAt: Date(),
                sourceAppHint: "OfflineFallback",
                usedMockMode: true
            )
        }
    }

    private func makeURL(base: String, path: String) throws -> URL {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: trimmed + path) else {
            throw CharmKeyAPIError.invalidURL(base)
        }
        return url
    }

    private func applyAuth(to request: inout URLRequest, config: ServerConfig) {
        let token = config.accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
    }

    private func perform<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw CharmKeyAPIError.networkError(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw CharmKeyAPIError.networkError("无效的 HTTP 响应")
        }

        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw CharmKeyAPIError.httpError(http.statusCode, body)
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw CharmKeyAPIError.decodingError(error.localizedDescription)
        }
    }
}

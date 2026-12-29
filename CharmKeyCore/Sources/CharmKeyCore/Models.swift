import Foundation

public enum ChatSpeaker: String, Codable, Sendable, Equatable {
    case her
    case me
    case system

    public var displayName: String {
        switch self {
        case .her: return "她"
        case .me: return "我"
        case .system: return "系统"
        }
    }
}

public struct ChatMessage: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let speaker: ChatSpeaker
    public let text: String
    public let timestamp: String?
    public let confidence: Double

    public init(
        id: String = UUID().uuidString,
        speaker: ChatSpeaker,
        text: String,
        timestamp: String? = nil,
        confidence: Double = 1.0
    ) {
        self.id = id
        self.speaker = speaker
        self.text = text
        self.timestamp = timestamp
        self.confidence = confidence
    }
}

public enum RelationshipStage: String, Codable, CaseIterable, Sendable, Identifiable {
    case justMet = "just_met"
    case playfulBanter = "playful_banter"
    case flirtingWarmup = "flirting_warmup"
    case askingOut = "asking_out"
    case comforting = "comforting"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .justMet: return "初识破冰"
        case .playfulBanter: return "轻松拉扯"
        case .flirtingWarmup: return "暧昧升温"
        case .askingOut: return "顺势邀约"
        case .comforting: return "哄人化解"
        }
    }

    public var emoji: String {
        switch self {
        case .justMet: return "✨"
        case .playfulBanter: return "😏"
        case .flirtingWarmup: return "🔥"
        case .askingOut: return "🍷"
        case .comforting: return "🫶"
        }
    }

    public var strategyHint: String {
        switch self {
        case .justMet: return "自然松弛、建立好奇心，避免查户口式提问"
        case .playfulBanter: return "轻度调侃+情绪推拉，制造轻松上头的互动感"
        case .flirtingWarmup: return "适当释放好感信号，留白和暧昧张力并存"
        case .askingOut: return "低压力模糊邀约或给二选一，顺理成章见面"
        case .comforting: return "先共情接住情绪，再幽默转移或给具体行动"
        }
    }
}

public enum ReplyPersona: String, Codable, CaseIterable, Sendable, Identifiable {
    case humorousTease = "humorous_tease"
    case warmEmpathy = "warm_empathy"
    case pushPull = "push_pull"
    case sweetFlirt = "sweet_flirt"
    case smoothInvite = "smooth_invite"
    case iceBreaker = "ice_breaker"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .humorousTease: return "幽默拉扯"
        case .warmEmpathy: return "温柔共情"
        case .pushPull: return "欲擒故纵"
        case .sweetFlirt: return "嘴甜反撩"
        case .smoothInvite: return "顺势邀约"
        case .iceBreaker: return "高分破冰"
        }
    }

    public var shortTitle: String {
        switch self {
        case .humorousTease: return "幽默"
        case .warmEmpathy: return "温柔"
        case .pushPull: return "推拉"
        case .sweetFlirt: return "反撩"
        case .smoothInvite: return "邀约"
        case .iceBreaker: return "破冰"
        }
    }

    public var iconName: String {
        switch self {
        case .humorousTease: return "sparkles"
        case .warmEmpathy: return "heart.text.square"
        case .pushPull: return "flame"
        case .sweetFlirt: return "bolt.heart"
        case .smoothInvite: return "calendar.badge.plus"
        case .iceBreaker: return "wand.and.stars"
        }
    }

    public var accentHex: String {
        switch self {
        case .humorousTease: return "#FF6B6B"
        case .warmEmpathy: return "#FF8FAB"
        case .pushPull: return "#9B5DE5"
        case .sweetFlirt: return "#F15BB5"
        case .smoothInvite: return "#00BBF9"
        case .iceBreaker: return "#00C49A"
        }
    }
}

public struct StyleProfile: Codable, Sendable, Equatable {
    public var preferredPersona: ReplyPersona
    public var preferredIntensity: Int
    public var herVibe: String
    public var replyToneGuide: String
    public var taboos: [String]
    public var memoryFacts: [String]

    public init(
        preferredPersona: ReplyPersona = .humorousTease,
        preferredIntensity: Int = 3,
        herVibe: String = "自然松弛型 · 边聊边摸清她的节奏与笑点",
        replyToneGuide: String = "幽默自然、提供情绪价值，避免查户口",
        taboos: [String] = ["避免查户口", "忌油腻土味情话"],
        memoryFacts: [String] = []
    ) {
        self.preferredPersona = preferredPersona
        self.preferredIntensity = max(1, min(5, preferredIntensity))
        self.herVibe = herVibe
        self.replyToneGuide = replyToneGuide
        self.taboos = taboos
        self.memoryFacts = memoryFacts
    }
}

public struct CrushProfile: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public var nickname: String
    public var stage: RelationshipStage
    public var personalityTags: [String]
    public var interests: [String]
    public var notes: String
    public var styleProfile: StyleProfile
    public var recentMessages: [ChatMessage]
    public var chatHistory: [ChatMessage]
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        nickname: String,
        stage: RelationshipStage = .playfulBanter,
        personalityTags: [String] = [],
        interests: [String] = [],
        notes: String = "",
        styleProfile: StyleProfile = StyleProfile(),
        recentMessages: [ChatMessage] = [],
        chatHistory: [ChatMessage] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.nickname = nickname
        self.stage = stage
        self.personalityTags = personalityTags
        self.interests = interests
        self.notes = notes
        self.styleProfile = styleProfile
        self.recentMessages = recentMessages.isEmpty ? Array(chatHistory.suffix(12)) : recentMessages
        self.chatHistory = chatHistory.isEmpty ? recentMessages : chatHistory
        self.updatedAt = updatedAt
    }

    public static let sampleProfiles: [CrushProfile] = [
        CrushProfile(
            id: "crush-xiaolu",
            nickname: "小鹿",
            stage: .flirtingWarmup,
            personalityTags: ["慢热文艺", "嘴硬心软", "喜欢猫"],
            interests: ["探店", "胶片摄影", "微醺清吧"],
            notes: "上周聊过想去那家法式甜品店",
            styleProfile: StyleProfile(
                preferredPersona: .warmEmpathy,
                preferredIntensity: 3,
                herVibe: "慢热文艺型 · 吃情绪共鸣、细节记忆和温柔偏爱",
                replyToneGuide: "语气温柔松弛、自然带一点宠溺，多呼应她提过的生活细节",
                taboos: ["别讲大道理说教", "忌油腻土味情话"],
                memoryFacts: ["家里养了一只银渐层小猫", "上周提过想去法式甜品店"]
            ),
            recentMessages: [
                ChatMessage(speaker: .her, text: "刚洗完澡准备躺平了，今天上班累死"),
                ChatMessage(speaker: .me, text: "辛苦打工人，今晚奖励自己点什么？"),
                ChatMessage(speaker: .her, text: "啥也没点，突然觉得一个人有点无聊，你睡了吗")
            ]
        ),
        CrushProfile(
            id: "crush-susu",
            nickname: "苏苏",
            stage: .playfulBanter,
            personalityTags: ["外向爱笑", "毒舌傲娇", "爱接梗"],
            interests: ["脱口秀", "手冲咖啡", "滑雪"],
            notes: "刚加上微信第三天，喜欢势均力敌的互怼拉扯",
            styleProfile: StyleProfile(
                preferredPersona: .humorousTease,
                preferredIntensity: 4,
                herVibe: "外向互怼型 · 吃幽默反杀、轻度调侃与推拉",
                replyToneGuide: "节奏轻快有梗，面对试探绝不自证清白，直接幽默反将一军",
                taboos: ["别回复太长像写作文", "别一本正经解释"],
                memoryFacts: ["周末喜欢去听脱口秀", "资深手冲咖啡控"]
            ),
            recentMessages: [
                ChatMessage(speaker: .her, text: "你这么会说话，是不是平时对每个女生都这样啊？")
            ]
        )
    ]
}

public struct SubtextInsight: Codable, Sendable, Equatable {
    public let herMood: String
    public let intentSummary: String
    public let temperatureScore: Int
    public let doAdvice: String
    public let dontAdvice: String

    public init(
        herMood: String,
        intentSummary: String,
        temperatureScore: Int,
        doAdvice: String,
        dontAdvice: String
    ) {
        self.herMood = herMood
        self.intentSummary = intentSummary
        self.temperatureScore = max(0, min(100, temperatureScore))
        self.doAdvice = doAdvice
        self.dontAdvice = dontAdvice
    }
}

public struct ReplySuggestion: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let text: String
    public let persona: ReplyPersona
    public let styleTag: String
    public let rationale: String
    public let charmScore: Int
    public let intensity: Int

    public init(
        id: String = UUID().uuidString,
        text: String,
        persona: ReplyPersona,
        styleTag: String,
        rationale: String,
        charmScore: Int = 92,
        intensity: Int = 3
    ) {
        self.id = id
        self.text = text
        self.persona = persona
        self.styleTag = styleTag
        self.rationale = rationale
        self.charmScore = max(0, min(100, charmScore))
        self.intensity = max(1, min(5, intensity))
    }
}

public struct ScreenshotAnalysisResult: Codable, Sendable, Equatable {
    public let detectedContactName: String?
    public let messages: [ChatMessage]
    public let insight: SubtextInsight
    public let suggestions: [ReplySuggestion]
    public let capturedAt: Date
    public let sourceAppHint: String?
    public let usedMockMode: Bool

    public init(
        detectedContactName: String? = nil,
        messages: [ChatMessage],
        insight: SubtextInsight,
        suggestions: [ReplySuggestion],
        capturedAt: Date = Date(),
        sourceAppHint: String? = "WeChat",
        usedMockMode: Bool = false
    ) {
        self.detectedContactName = detectedContactName
        self.messages = messages
        self.insight = insight
        self.suggestions = suggestions
        self.capturedAt = capturedAt
        self.sourceAppHint = sourceAppHint
        self.usedMockMode = usedMockMode
    }
}

public struct ServerConfig: Codable, Sendable, Equatable {
    public var baseURL: String
    public var accessToken: String
    public var defaultPersona: ReplyPersona
    public var flirtingIntensity: Int
    public var preferOnDeviceOCR: Bool
    public var allowClipboardQuickRead: Bool

    public init(
        baseURL: String = "http://118.25.44.163/charmkey",
        accessToken: String = "charmkey-dev-token",
        defaultPersona: ReplyPersona = .humorousTease,
        flirtingIntensity: Int = 3,
        preferOnDeviceOCR: Bool = false,
        allowClipboardQuickRead: Bool = true
    ) {
        self.baseURL = baseURL
        self.accessToken = accessToken
        self.defaultPersona = defaultPersona
        self.flirtingIntensity = max(1, min(5, flirtingIntensity))
        self.preferOnDeviceOCR = preferOnDeviceOCR
        self.allowClipboardQuickRead = allowClipboardQuickRead
    }
}

public struct SharedKeyboardSnapshot: Codable, Sendable, Equatable {
    public let activeCrushID: String?
    public let contactName: String
    public let stage: RelationshipStage
    public let selectedPersona: ReplyPersona
    public let intensity: Int
    public let messages: [ChatMessage]
    public let insight: SubtextInsight
    public let suggestions: [ReplySuggestion]
    public let updatedAt: Date
    public let captureMethod: String

    public init(
        activeCrushID: String? = nil,
        contactName: String,
        stage: RelationshipStage,
        selectedPersona: ReplyPersona,
        intensity: Int,
        messages: [ChatMessage],
        insight: SubtextInsight,
        suggestions: [ReplySuggestion],
        updatedAt: Date = Date(),
        captureMethod: String = "back_tap_screenshot"
    ) {
        self.activeCrushID = activeCrushID
        self.contactName = contactName
        self.stage = stage
        self.selectedPersona = selectedPersona
        self.intensity = intensity
        self.messages = messages
        self.insight = insight
        self.suggestions = suggestions
        self.updatedAt = updatedAt
        self.captureMethod = captureMethod
    }
}

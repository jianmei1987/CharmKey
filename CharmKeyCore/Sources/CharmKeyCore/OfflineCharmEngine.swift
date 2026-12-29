import Foundation

/// On-device high-EQ fallback engine used when the proxy server is unreachable
/// or when the user tests offline without network access.
public struct OfflineCharmEngine: Sendable {
    public init() {}

    public func generate(
        messages: [ChatMessage],
        crush: CrushProfile,
        persona: ReplyPersona,
        intensity: Int
    ) -> (insight: SubtextInsight, suggestions: [ReplySuggestion]) {
        let lastHerMessage = messages.last(where: { $0.speaker == .her })?.text
            ?? messages.last?.text
            ?? ""

        let scenario = detectScenario(from: lastHerMessage)
        let insight = buildInsight(for: scenario, nickname: crush.nickname)
        let allSuggestions = buildSuggestions(
            for: scenario,
            nickname: crush.nickname,
            persona: persona,
            intensity: intensity
        )
        return (insight, allSuggestions)
    }

    private enum Scenario {
        case wasteTest        // "你是不是对每个女生都这样"
        case lateNightLonely  // "睡了吗 / 睡不着 / 好无聊"
        case tiredOrVenting   // "累死了 / 加班 / 好烦"
        case selfieOrLook     // "好看吗 / 照片 / 刚剪头发"
        case inviteHesitation // "看情况 / 再说吧 / 改天"
        case general
    }

    private func detectScenario(from text: String) -> Scenario {
        let t = text.lowercased()
        if t.contains("每个女生") || t.contains("很会") || t.contains("海王") || t.contains("套路") {
            return .wasteTest
        }
        if t.contains("睡了吗") || t.contains("睡不着") || t.contains("无聊") || t.contains("失眠") {
            return .lateNightLonely
        }
        if t.contains("累") || t.contains("加班") || t.contains("烦") || t.contains("委屈") {
            return .tiredOrVenting
        }
        if t.contains("好看") || t.contains("自拍") || t.contains("剪头") || t.contains("新衣服") {
            return .selfieOrLook
        }
        if t.contains("看情况") || t.contains("再说") || t.contains("不一定") || t.contains("改天") {
            return .inviteHesitation
        }
        return .general
    }

    private func buildInsight(for scenario: Scenario, nickname: String) -> SubtextInsight {
        switch scenario {
        case .wasteTest:
            return SubtextInsight(
                herMood: "嘴硬试探 · 暗暗心动",
                intentSummary: "\(nickname)其实已经被你逗开心了，但用「废物测试」试探你是不是认真的，别急着自证清白。",
                temperatureScore: 81,
                doAdvice: "顺势调侃或把球踢回去，稳住框架再给一点专属偏爱",
                dontAdvice: "千万别认真解释「我真不是，我只对你这样」，会瞬间掉价"
            )
        case .lateNightLonely:
            return SubtextInsight(
                herMood: "深夜卸防 · 主动递台阶",
                intentSummary: "深夜主动发「无聊/睡了吗」，是对你安全感和好感很高的信号，正适合拉近距离。",
                temperatureScore: 86,
                doAdvice: "用轻松带点暧昧的语气接住，甚至可以自然升级到语音连麦",
                dontAdvice: "别回「还没呢，咋了」这种把天聊死的直男回答"
            )
        case .tiredOrVenting:
            return SubtextInsight(
                herMood: "求抱抱求安抚 · 需要情绪价值",
                intentSummary: "她在向你分享脆弱和疲惫，想要的是被偏爱和松弛感，不是听你讲大道理。",
                temperatureScore: 74,
                doAdvice: "先站她这边宠着夸一句，再用具体好吃/好玩的小期待把心情拉起来",
                dontAdvice: "别说「早点睡吧」「多喝热水」「工作都这样」"
            )
        case .selfieOrLook:
            return SubtextInsight(
                herMood: "期待被夸 · 展示高光时刻",
                intentSummary: "愿意发照片给你看，说明很在意你的审美和反馈，夸细节比干巴巴说「好看」有效十倍。",
                temperatureScore: 84,
                doAdvice: "夸张一点的幽默夸法，或先抑后扬制造记忆点",
                dontAdvice: "别只回两个字「好看」或发个干瘪的大拇指"
            )
        case .inviteHesitation:
            return SubtextInsight(
                herMood: "轻微矜持 · 降低压力中",
                intentSummary: "不是直接拒绝，多半是怕太快答应显得不矜持，或者对安排还不够有画面感。",
                temperatureScore: 63,
                doAdvice: "大气退半步给台阶，顺带埋一个有趣的小诱饵让她好奇",
                dontAdvice: "别追问「那你什么时候有空」显得急切有压迫感"
            )
        case .general:
            return SubtextInsight(
                herMood: "互动开放 · 节奏舒适",
                intentSummary: "目前聊天氛围比较自然，适合通过轻度推拉或有趣的话题切入制造情绪波动。",
                temperatureScore: 72,
                doAdvice: "多用陈述句+画面感回应，减少机械式一问一答",
                dontAdvice: "避免查户口式提问或大段说教"
            )
        }
    }

    private func buildSuggestions(
        for scenario: Scenario,
        nickname: String,
        persona: ReplyPersona,
        intensity: Int
    ) -> [ReplySuggestion] {
        var list: [ReplySuggestion]
        switch scenario {
        case .wasteTest:
            list = [
                ReplySuggestion(
                    text: "本来想一视同仁的，结果你这边表现太突出了，逼得我只能开小灶",
                    persona: .humorousTease,
                    styleTag: "幽默破测试",
                    rationale: "不自证、不防御，既接住调侃又悄悄给了她「偏爱感」。",
                    charmScore: 95,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "看人下菜碟嘛，遇到有趣的人，我的隐藏话痨模式才会自动解锁",
                    persona: .pushPull,
                    styleTag: "高价值推拉",
                    rationale: "把原因归结于她很有趣，顺带体现你平时高冷有门槛。",
                    charmScore: 93,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "那倒没有，主要是跟你聊天不用过脑子，怎么接都挺舒服的",
                    persona: .warmEmpathy,
                    styleTag: "真诚走心",
                    rationale: "用松弛真诚化解戒心，比油腻表白更容易戳中慢热女生。",
                    charmScore: 90,
                    intensity: max(1, intensity - 1)
                ),
                ReplySuggestion(
                    text: "你要是不信，这周末出来亲自考察一下我平时有多闷骚？",
                    persona: .smoothInvite,
                    styleTag: "借力邀约",
                    rationale: "顺着她的质疑顺势抛出轻松邀约，化被动为主动。",
                    charmScore: 91,
                    intensity: min(5, intensity + 1)
                )
            ]
        case .lateNightLonely:
            list = [
                ReplySuggestion(
                    text: "本来准备睡了，结果收到某人的深夜信号，现在清醒得像喝了双份美式",
                    persona: .sweetFlirt,
                    styleTag: "深夜暧昧",
                    rationale: "直接点出她的影响力，不油腻但暧昧氛围瞬间拉满。",
                    charmScore: 96,
                    intensity: min(5, intensity + 1)
                ),
                ReplySuggestion(
                    text: "抓到一只深夜emo小猫，需要文字陪聊，还是直接语音哄睡服务？",
                    persona: .humorousTease,
                    styleTag: "二选一升级",
                    rationale: "可爱昵称+二选一推进，自然把文字聊天升级成连麦。",
                    charmScore: 94,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "刚好我也还没睡，给你三分钟吐槽今天最烦的事，我当你的专属树洞",
                    persona: .warmEmpathy,
                    styleTag: "情绪兜底",
                    rationale: "有边界感（三分钟）又有陪伴感，让女生毫无负担地倾诉。",
                    charmScore: 91,
                    intensity: max(2, intensity - 1)
                ),
                ReplySuggestion(
                    text: "大半夜找我聊天，你是准备对我负责，还是单纯馋我讲冷笑话？",
                    persona: .pushPull,
                    styleTag: "俏皮拉扯",
                    rationale: "用轻松玩笑制造暧昧张力，她不管怎么回都很好接。",
                    charmScore: 93,
                    intensity: min(5, intensity + 1)
                )
            ]
        case .tiredOrVenting:
            list = [
                ReplySuggestion(
                    text: "今天这份班谁爱上谁上，反正我们\(nickname)已经超额完成可爱指标了",
                    persona: .sweetFlirt,
                    styleTag: "宠溺嘴甜",
                    rationale: "先站队替她出气，再顺嘴一夸，瞬间把疲惫变笑意。",
                    charmScore: 94,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "允许你现在原地摆烂，作为补偿，周末带你去吃顿好的回回血",
                    persona: .smoothInvite,
                    styleTag: "共情+埋邀约",
                    rationale: "不讲道理直接给「情绪许可+美食期待」，顺滑推进见面。",
                    charmScore: 95,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "听起来今天能量条见底了，快躺好，我负责逗你笑三分钟充个电",
                    persona: .warmEmpathy,
                    styleTag: "温柔治愈",
                    rationale: "有画面感且主动提供情绪价值，不给对方回复压力。",
                    charmScore: 92,
                    intensity: max(1, intensity - 1)
                ),
                ReplySuggestion(
                    text: "老板扣你的能量，我双倍补给你——不过利息得用你下次的好心情来还",
                    persona: .pushPull,
                    styleTag: "轻度推拉",
                    rationale: "既暖心又带一点调皮的小条件，让互动更有来有回。",
                    charmScore: 90,
                    intensity: intensity
                )
            ]
        case .selfieOrLook:
            list = [
                ReplySuggestion(
                    text: "完了，原本觉得自己眼光挺挑的，看到这张直接宣布审美投降",
                    persona: .humorousTease,
                    styleTag: "高级花式夸",
                    rationale: "避免单调的「真好看」，用幽默反差让她嘴角压不住。",
                    charmScore: 95,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "实话实说，这张氛围感拉得有点过分了，发朋友圈怕是要收门票",
                    persona: .pushPull,
                    styleTag: "先抑后扬",
                    rationale: "开头「实话实说」制造轻微悬念，落脚夸氛围感更显懂她。",
                    charmScore: 93,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "光看照片感觉眼神特别亮，今天是不是遇到什么开心事了？",
                    persona: .warmEmpathy,
                    styleTag: "细节观察",
                    rationale: "抓眼神细节夸奖并顺势延伸话题，展示你的细心和真诚。",
                    charmScore: 91,
                    intensity: max(1, intensity - 1)
                )
            ]
        case .inviteHesitation:
            list = [
                ReplySuggestion(
                    text: "哈哈别有压力，你先忙自己的，那家宝藏小店我先替你留着名额",
                    persona: .pushPull,
                    styleTag: "退一步高姿态",
                    rationale: "立刻撤掉压迫感，同时保留稀缺感，反而让她更想主动定时间。",
                    charmScore: 94,
                    intensity: max(2, intensity - 1)
                ),
                ReplySuggestion(
                    text: "行，那我先单方面把周六下午标成「待定惊喜」，你随时空降",
                    persona: .humorousTease,
                    styleTag: "松弛留钩子",
                    rationale: "轻松有趣不卑不亢，把决定权优雅地交给她。",
                    charmScore: 92,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "没事呀，本来也只是顺路想起你喜欢吃甜品，等你哪天状态好咱们再碰头",
                    persona: .warmEmpathy,
                    styleTag: "细节体贴",
                    rationale: "透露你记得她的喜好，低需求感反而最容易加分。",
                    charmScore: 91,
                    intensity: max(1, intensity - 1)
                )
            ]
        case .general:
            list = [
                ReplySuggestion(
                    text: "你每次接话都挺出人意料的，我发现跟你聊天比刷短视频还上头",
                    persona: .humorousTease,
                    styleTag: "轻松拉扯",
                    rationale: "用生活化比喻表达欣赏，自然不油腻，容易引发她好奇反问。",
                    charmScore: 92,
                    intensity: intensity
                ),
                ReplySuggestion(
                    text: "听你这么说我都跟着好奇了，展开讲讲，我搬好小板凳了",
                    persona: .iceBreaker,
                    styleTag: "引导分享欲",
                    rationale: "用有画面感的动作激发对方继续表达的欲望。",
                    charmScore: 90,
                    intensity: max(1, intensity - 1)
                ),
                ReplySuggestion(
                    text: "别光在手机里聊得这么开心了，感觉咱们线下聊能笑出腹肌",
                    persona: .smoothInvite,
                    styleTag: "种草见面",
                    rationale: "先在潜意识里植入「线下见面会很开心」的预期，不急着逼问时间。",
                    charmScore: 93,
                    intensity: min(5, intensity + 1)
                ),
                ReplySuggestion(
                    text: "先声明啊，你要是继续这么可爱，我可就不保证只做普通朋友了",
                    persona: .sweetFlirt,
                    styleTag: "暧昧试探",
                    rationale: "半开玩笑式推进关系，进可攻退可守，最适合升温期。",
                    charmScore: 94,
                    intensity: min(5, intensity + 1)
                )
            ]
        }

        // Prioritize the user's selected persona at the top of the list
        list.sort { lhs, rhs in
            if lhs.persona == persona && rhs.persona != persona { return true }
            if rhs.persona == persona && lhs.persona != persona { return false }
            return lhs.charmScore > rhs.charmScore
        }
        return list
    }
}

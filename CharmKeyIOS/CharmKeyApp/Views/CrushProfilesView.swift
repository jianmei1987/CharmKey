import SwiftUI
import CharmKeyCore

struct CrushProfilesView: View {
    @EnvironmentObject private var viewModel: CharmKeyAppViewModel
    @State private var showingNewSheet = false
    @State private var editingProfile: CrushProfile?

    var body: some View {
        NavigationStack {
            List {
                ForEach(viewModel.profiles) { profile in
                    NavigationLink {
                        CrushDetailMemoryView(profile: profile) { updated in
                            viewModel.upsertProfile(updated)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("\(profile.stage.emoji) \(profile.nickname)")
                                    .font(.headline)
                                Spacer()
                                Text("\(profile.chatHistory.count)条记忆")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.purple.opacity(0.14))
                                    .foregroundStyle(.purple)
                                    .clipShape(Capsule())
                                Text(profile.stage.title)
                                    .font(.caption2)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.pink.opacity(0.14))
                                    .foregroundStyle(.pink)
                                    .clipShape(Capsule())
                            }
                            Text("画风：\(profile.styleProfile.herVibe)")
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            HStack(spacing: 6) {
                                Text("推荐风格：\(profile.styleProfile.preferredPersona.title)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.pink)
                                Text("·")
                                Text("拉扯 Lv.\(profile.styleProfile.preferredIntensity)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("心动档案 · 千人千面")
            .refreshable {
                await viewModel.syncProfilesFromCloud()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await viewModel.syncProfilesFromCloud() }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNewSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewSheet) {
                EditCrushProfileSheet(existing: nil) { newProfile in
                    viewModel.upsertProfile(newProfile)
                }
            }
            .sheet(item: $editingProfile) { target in
                EditCrushProfileSheet(existing: target) { updated in
                    viewModel.upsertProfile(updated)
                }
            }
        }
    }
}

private struct CrushDetailMemoryView: View {
    @State var profile: CrushProfile
    @State private var showingEditor = false
    let onSave: (CrushProfile) -> Void

    var body: some View {
        List {
            Section("她的专属风格画像") {
                LabeledContent("推荐主打风格", value: profile.styleProfile.preferredPersona.title)
                LabeledContent("专属拉扯强度", value: "Lv.\(profile.styleProfile.preferredIntensity) / 5")
                VStack(alignment: .leading, spacing: 4) {
                    Text("她的聊天画风").font(.caption).foregroundStyle(.secondary)
                    Text(profile.styleProfile.herVibe).font(.subheadline)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("专属回复准则").font(.caption).foregroundStyle(.secondary)
                    Text(profile.styleProfile.replyToneGuide).font(.subheadline)
                }
                if !profile.styleProfile.taboos.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("绝对雷区").font(.caption).foregroundStyle(.orange)
                        Text(profile.styleProfile.taboos.joined(separator: " · ")).font(.footnote)
                    }
                }
            }

            Section("长期记忆点（自动沉淀）") {
                if profile.styleProfile.memoryFacts.isEmpty {
                    Text("随着截屏识图和聊天增加，AI 会自动记录她提过的爱好与细节。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(profile.styleProfile.memoryFacts, id: \.self) { fact in
                        Label(fact, systemImage: "brain.head.profile")
                            .font(.footnote)
                    }
                }
            }

            Section("云端聊天记录时间线 (\(profile.chatHistory.count) 条)") {
                ForEach(profile.chatHistory) { msg in
                    HStack {
                        if msg.speaker == .me { Spacer(minLength: 40) }
                        VStack(alignment: msg.speaker == .me ? .trailing : .leading, spacing: 2) {
                            Text(msg.text)
                                .font(.footnote)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(msg.speaker == .me ? Color.green.opacity(0.22) : Color(.tertiarySystemFill))
                                .clipShape(RoundedRectangle(cornerRadius: 11))
                        }
                        if msg.speaker == .her { Spacer(minLength: 40) }
                    }
                }
            }
        }
        .navigationTitle("\(profile.stage.emoji) \(profile.nickname)")
        .toolbar {
            Button("编辑风格") { showingEditor = true }
        }
        .sheet(isPresented: $showingEditor) {
            EditCrushProfileSheet(existing: profile) { updated in
                profile = updated
                onSave(updated)
            }
        }
    }
}

private struct EditCrushProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    let existing: CrushProfile?
    let onSave: (CrushProfile) -> Void

    @State private var nickname: String
    @State private var stage: RelationshipStage
    @State private var preferredPersona: ReplyPersona
    @State private var preferredIntensity: Int
    @State private var herVibe: String
    @State private var replyToneGuide: String
    @State private var taboosText: String
    @State private var memoryFactsText: String
    @State private var interestsText: String

    init(existing: CrushProfile?, onSave: @escaping (CrushProfile) -> Void) {
        self.existing = existing
        self.onSave = onSave
        _nickname = State(initialValue: existing?.nickname ?? "")
        _stage = State(initialValue: existing?.stage ?? .justMet)
        _preferredPersona = State(initialValue: existing?.styleProfile.preferredPersona ?? .humorousTease)
        _preferredIntensity = State(initialValue: existing?.styleProfile.preferredIntensity ?? 3)
        _herVibe = State(initialValue: existing?.styleProfile.herVibe ?? "慢热文艺型 · 吃细节共鸣与温柔偏爱")
        _replyToneGuide = State(initialValue: existing?.styleProfile.replyToneGuide ?? "语气温柔松弛、自然带一点小幽默")
        _taboosText = State(initialValue: (existing?.styleProfile.taboos ?? ["别说教", "忌油腻"]).joined(separator: ", "))
        _memoryFactsText = State(initialValue: (existing?.styleProfile.memoryFacts ?? []).joined(separator: "\n"))
        _interestsText = State(initialValue: (existing?.interests ?? ["咖啡", "探店"]).joined(separator: ", "))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息（昵称与微信备注一致可自动匹配）") {
                    TextField("她的昵称 / 微信备注", text: $nickname)
                    Picker("当前关系阶段", selection: $stage) {
                        ForEach(RelationshipStage.allCases) { s in
                            Text("\(s.emoji) \(s.title)").tag(s)
                        }
                    }
                }
                Section("她的专属风格攻略") {
                    Picker("最适合她的回复风格", selection: $preferredPersona) {
                        ForEach(ReplyPersona.allCases) { p in
                            Text(p.title).tag(p)
                        }
                    }
                    Stepper("专属拉扯强度：Lv.\(preferredIntensity)", value: $preferredIntensity, in: 1...5)
                    TextField("她的性格画风（如：外向互怼/慢热文艺）", text: $herVibe)
                    TextField("针对她的回复语气准则", text: $replyToneGuide)
                    TextField("她的雷区（逗号分隔）", text: $taboosText)
                }
                Section("兴趣爱好与长期记忆（每行一条记忆）") {
                    TextField("兴趣标签（逗号分隔）", text: $interestsText)
                    TextEditor(text: $memoryFactsText)
                        .frame(minHeight: 80)
                }
            }
            .navigationTitle(existing == nil ? "新增心动档案" : "编辑专属风格")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存并同步云端") {
                        let style = StyleProfile(
                            preferredPersona: preferredPersona,
                            preferredIntensity: preferredIntensity,
                            herVibe: herVibe,
                            replyToneGuide: replyToneGuide,
                            taboos: splitTags(taboosText),
                            memoryFacts: memoryFactsText
                                .split(whereSeparator: \.isNewline)
                                .map { String($0).trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                        )
                        let saved = CrushProfile(
                            id: existing?.id ?? UUID().uuidString,
                            nickname: nickname.trimmingCharacters(in: .whitespacesAndNewlines),
                            stage: stage,
                            personalityTags: existing?.personalityTags ?? [],
                            interests: splitTags(interestsText),
                            notes: existing?.notes ?? "",
                            styleProfile: style,
                            recentMessages: existing?.recentMessages ?? [],
                            chatHistory: existing?.chatHistory ?? [],
                            updatedAt: Date()
                        )
                        onSave(saved)
                        dismiss()
                    }
                    .disabled(nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func splitTags(_ text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0 == "，" })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

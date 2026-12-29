import SwiftUI
import PhotosUI
import CharmKeyCore

struct ScreenshotStudioView: View {
    @EnvironmentObject private var viewModel: CharmKeyAppViewModel
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var copiedReplyID: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroUploadCard
                    personaAndIntensityPanel

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                    }

                    if let snapshot = viewModel.latestSnapshot {
                        insightCard(snapshot.insight, contactName: snapshot.contactName)
                        parsedChatCard(snapshot.messages)
                        suggestionsSection(snapshot.suggestions)
                    }
                }
                .padding()
            }
            .navigationTitle("CharmKey 识图僚机")
            .background(Color(.systemGroupedBackground))
            .onChange(of: selectedPhoto) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        previewImage = image
                        await viewModel.analyzeScreenshotImage(image)
                    }
                }
            }
        }
    }

    private var heroUploadCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("截屏一键识别聊天记录")
                        .font(.headline)
                    Text("平时在微信里轻点手机背面两下即可自动同步到键盘，也可以在这里直接选截屏调试。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Color(red: 0.96, green: 0.34, blue: 0.54))
            }

            if let image = previewImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            HStack(spacing: 10) {
                PhotosPicker(selection: $selectedPhoto, matching: .screenshots) {
                    Label("选择聊天截屏", systemImage: "photo.on.rectangle.angled")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color(red: 0.96, green: 0.34, blue: 0.54))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Button {
                    Task { await viewModel.generateForActiveCrush() }
                } label: {
                    Label("用档案记录生成", systemImage: "wand.and.stars")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color(.secondarySystemFill))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            if viewModel.isAnalyzing {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在识图解析聊天气泡与她的潜台词...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var personaAndIntensityPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("当前对象")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Picker("当前对象", selection: $viewModel.selectedCrushID) {
                    ForEach(viewModel.profiles) { profile in
                        Text("\(profile.stage.emoji) \(profile.nickname) · \(profile.stage.title)")
                            .tag(profile.id)
                    }
                }
                .pickerStyle(.menu)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ReplyPersona.allCases) { persona in
                        let selected = persona == viewModel.selectedPersona
                        Button {
                            viewModel.selectedPersona = persona
                            viewModel.saveConfig()
                        } label: {
                            Label(persona.title, systemImage: persona.iconName)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(selected ? Color(red: 0.96, green: 0.34, blue: 0.54) : Color(.tertiarySystemFill))
                                .foregroundStyle(selected ? .white : .primary)
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("暧昧推拉强度")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("Lv.\(viewModel.intensity) / 5")
                        .font(.caption.bold())
                        .foregroundStyle(Color(red: 0.96, green: 0.34, blue: 0.54))
                }
                Slider(
                    value: Binding(
                        get: { Double(viewModel.intensity) },
                        set: { viewModel.intensity = Int($0.rounded()); viewModel.saveConfig() }
                    ),
                    in: 1...5,
                    step: 1
                )
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func insightCard(_ insight: SubtextInsight, contactName: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("潜台词雷达 · \(contactName)")
                    .font(.subheadline.bold())
                Spacer()
                Text("好感温度 \(insight.temperatureScore)°")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.pink.opacity(0.14))
                    .foregroundStyle(.pink)
                    .clipShape(Capsule())
            }
            Text("她的状态：\(insight.herMood)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.pink)
            Text(insight.intentSummary)
                .font(.footnote)
            Divider()
            Label("建议：\(insight.doAdvice)", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
            Label("避雷：\(insight.dontAdvice)", systemImage: "xmark.octagon.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func parsedChatCard(_ messages: [ChatMessage]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("识别到的聊天上下文 (\(messages.count) 条)")
                .font(.subheadline.bold())
            ForEach(messages) { msg in
                HStack {
                    if msg.speaker == .me { Spacer(minLength: 40) }
                    Text(msg.text)
                        .font(.footnote)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(msg.speaker == .me ? Color.green.opacity(0.22) : Color(.tertiarySystemFill))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    if msg.speaker == .her { Spacer(minLength: 40) }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func suggestionsSection(_ suggestions: [ReplySuggestion]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("已同步至 CharmKey 键盘的回复")
                .font(.subheadline.bold())
            ForEach(suggestions) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(item.styleTag)
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.pink.opacity(0.15))
                            .foregroundStyle(.pink)
                            .clipShape(Capsule())
                        Spacer()
                        Text("高情商 \(item.charmScore)分")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(item.text)
                        .font(.body)
                    Text("解析：\(item.rationale)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button {
                        UIPasteboard.general.string = item.text
                        copiedReplyID = item.id
                    } label: {
                        Label(copiedReplyID == item.id ? "已复制" : "复制回复", systemImage: copiedReplyID == item.id ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}

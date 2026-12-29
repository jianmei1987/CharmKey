import SwiftUI
import CharmKeyCore

struct SettingsView: View {
    @EnvironmentObject private var viewModel: CharmKeyAppViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("后端代理服务（API Key 安全保存在服务端）") {
                    TextField("服务地址（如 http://192.168.1.10:8787）", text: $viewModel.config.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("服务端访问令牌 (Bearer Token)", text: $viewModel.config.accessToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button {
                        Task { await viewModel.testServerHealth() }
                    } label: {
                        HStack {
                            Label("测试后端连通性", systemImage: "antenna.radiowaves.left.and.right")
                            Spacer()
                            Text(viewModel.healthStatusText)
                                .font(.caption)
                                .foregroundStyle(viewModel.healthOK ? .green : .secondary)
                        }
                    }
                }

                Section("识图与隐私策略") {
                    Toggle("仅上传端侧 OCR 文本（不上传截屏原图）", isOn: $viewModel.config.preferOnDeviceOCR)
                    Toggle("允许键盘快捷读取剪贴板补充上下文", isOn: $viewModel.config.allowClipboardQuickRead)
                }

                Section("免 App Group 云端同步（免费 Apple ID 专用）") {
                    Text("已默认启用免 App Groups 的云端快照桥接：轻点背面截屏由快捷指令上传至云端后，切到 CharmKey 键盘自动拉取最新回复，免费个人 Apple ID 也可零报错直接安装到真机。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("服务与键盘设置")
            .onChange(of: viewModel.config) { _ in
                viewModel.saveConfig()
            }
        }
    }
}

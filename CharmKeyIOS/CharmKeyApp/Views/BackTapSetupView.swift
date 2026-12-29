import SwiftUI

struct BackTapSetupView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("第一步：启用 CharmKey 高情商键盘") {
                    stepRow(number: "1", title: "添加第三方键盘", detail: "前往 iPhone「设置」→「通用」→「键盘」→「键盘」→「添加新键盘」→ 选择「CharmKey」。")
                    stepRow(number: "2", title: "开启「允许完全访问」", detail: "点进「CharmKey」并打开「允许完全访问」，以便键盘读取共享截屏结果并联网刷新回复。")
                }

                Section("第二步：创建「轻点背面截屏识图」快捷指令") {
                    stepRow(number: "3", title: "新建快捷指令", detail: "打开苹果自带「快捷指令」App，点右上角 +，命名为「高情商识图」。")
                    stepRow(number: "4", title: "添加第 1 个动作：截屏", detail: "搜索并添加系统动作「截屏（Take Screenshot）」。")
                    stepRow(number: "5", title: "添加第 2 个动作：CharmKey 识图", detail: "搜索「CharmKey」，选择「分析聊天截屏并生成高情商回复」，参数「聊天截屏」自动承接上一步的「截屏」。")
                }

                Section("第三步：绑定 iPhone「轻点背面」") {
                    stepRow(number: "6", title: "绑定轻点两下", detail: "前往「设置」→「辅助功能」→「触控」→ 滑到底部「轻点背面」→「轻点两下」→ 选择刚才创建的「高情商识图」。")
                }

                Section("实战体验") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("在微信/探探/Soul 里聊天卡壳时：")
                            .font(.subheadline.bold())
                        Text("1. 手机背面轻点两下（咚咚）\n2. 顶部灵动岛提示「已识图，键盘已就绪」\n3. 切到 CharmKey 键盘，点选最戳她的回复直接上屏！")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("轻点背面配置向导")
        }
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .frame(width: 24, height: 24)
                .background(Color(red: 0.96, green: 0.34, blue: 0.54))
                .foregroundStyle(.white)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

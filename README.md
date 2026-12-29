# CharmKey · iOS 自动高情商回复输入法（轻点背面截屏识图版）

一个完整的原生 **iOS 高情商回复输入法（Keyboard Extension）** + **iPhone 轻点背面快捷指令截屏识图（AppIntents + Vision OCR）** + **轻量后端代理服务（API Key 服务端托管）** + **可立即运行的 iPhone 微信/键盘交互模拟器**。

## 架构总览

```text
CharmKey/
├── CharmKeyCore/                  # Swift Package（跨 App、Shortcut、Keyboard 共享核心引擎）
│   ├── Sources/CharmKeyCore/
│   │   ├── Models.swift           # 对话记录、心动档案、6大高情商人设、潜台词洞察模型
│   │   ├── VisionBubbleParser.swift # 微信/探探/Soul 气泡坐标解析（左=她、右=我、自动合并多行气泡）
│   │   ├── AppGroupStore.swift    # App Group 跨进程数据共享 + Darwin 实时推送通知
│   │   ├── CharmKeyAPIClient.swift # 对接轻量后端代理（含断网自动切换离线引擎）
│   │   └── OfflineCharmEngine.swift # 端侧离线高情商兜底话术引擎
│   └── Tests/CharmKeyCoreTests/
├── CharmKeyIOS/                   # 原生 iOS Xcode 工程（iOS 16+）
│   ├── CharmKey.xcodeproj/        # 可直接在 Xcode 15/16 中打开并真机运行
│   ├── project.yml                # XcodeGen 工程描述文件
│   ├── CharmKeyApp/               # SwiftUI 宿主 App + Apple Vision OCR + AppIntents 快捷指令动作
│   └── CharmKeyKeyboard/          # UIInputViewController 第三方键盘扩展（支持一键上屏）
├── server/                        # 零依赖 Node.js 轻量后端代理服务
│   ├── index.mjs                  # REST API + Bearer 鉴权 + 静态托管交互预览页
│   ├── charmEngine.mjs            # 通用 OpenAI 兼容视觉/对话大模型接入 + 内置高情商引擎
│   ├── .env.example               # 服务端大模型密钥配置模板
│   └── test_api.mjs               # 后端 API 自动化测试
└── web-preview/                   # 高还原 iPhone 16 Pro 微信 + CharmKey 键盘交互模拟器
```

## 1. 立即启动后端代理与 iPhone 交互预览

本服务无需 `npm install`（零外部依赖，直接基于 Node.js 24 原生运行）：

```bash
cd CharmKey/server
# （可选）配置真实大模型 API Key（支持 DeepSeek / 通义千问 / 豆包 / OpenAI / Gemini）
cp .env.example .env

# 启动服务（默认监听 http://127.0.0.1:8787）
node index.mjs
```

启动后在浏览器打开 `http://127.0.0.1:8787`，即可直接体验：
- 点击 **「模拟轻点背面两下（截屏识图）」**，观察 iOS 截屏闪光 + 灵动岛状态提示 + 键盘秒出 4 条高情商回复
- 切换 6 种高情商人设（幽默拉扯 / 温柔共情 / 欲擒故纵 / 嘴甜反撩 / 顺势邀约 / 高分破冰）和 5 档拉扯强度
- 点选回复一键上屏到微信输入框并发送，模拟女生还会根据你的话术真实回应，支持多轮连聊！

## 2. 在 Xcode 中编译运行到真实 iPhone

1. 在已安装完整版 Xcode 的 Mac 上打开 `CharmKey/CharmKeyIOS/CharmKey.xcodeproj`。
2. 分别为 `CharmKeyApp` 和 `CharmKeyKeyboard` 两个 Target 选择你的 Apple Developer Team，并确保 App Group ID（`group.com.charmkey.shared`）在两个 Target 中一致。
3. 将 `CharmKeyApp` 安装到 iPhone，打开 App → 「服务设置」填入局域网或公网后端地址（例如 `http://你的Mac局域网IP:8787`）与 Token。
4. 在 iPhone 开启键盘：
   - **设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → CharmKey**
   - 点进 **CharmKey** 打开 **允许完全访问**
5. 配置 **轻点背面一键截屏识图**：
   - 打开「快捷指令」App → 新建「高情商识图」→ 添加动作 1 **截屏** → 添加动作 2 **CharmKey：分析聊天截屏并生成高情商回复**
   - 前往 **设置 → 辅助功能 → 触控 → 轻点背面 → 轻点两下** → 选择「高情商识图」

## 3. 运行自动化测试

```bash
# 后端代理 API 测试（鉴权、识图管线、人设排序、多轮模拟）
cd CharmKey/server && node test_api.mjs
```

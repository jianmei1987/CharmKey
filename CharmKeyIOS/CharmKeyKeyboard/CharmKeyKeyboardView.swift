import SwiftUI
import CharmKeyCore

struct CharmKeyKeyboardView: View {
    @ObservedObject var viewModel: KeyboardViewModel
    let hasFullAccess: Bool
    let needsInputModeSwitchKey: Bool
    let onInsertText: (String) -> Void
    let onDeleteBackward: () -> Void
    let onNextKeyboard: () -> Void

    private let quickEmojis = ["😏", "🤭", "🥹", "✨", "🫶", "😌"]

    var body: some View {
        VStack(spacing: 6) {
            topInsightHeader
            personaStrip
            suggestionsList
            bottomControlBar
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(.systemGroupedBackground))
    }

    private var topInsightHeader: some View {
        HStack(spacing: 6) {
            if let snap = viewModel.snapshot {
                HStack(spacing: 4) {
                    Text("✨ \(snap.contactName)")
                        .font(.caption.bold())
                        .lineLimit(1)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(snap.insight.herMood)
                        .font(.caption2)
                        .foregroundStyle(.pink)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("\(snap.insight.temperatureScore)°")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.pink.opacity(0.16))
                    .foregroundStyle(.pink)
                    .clipShape(Capsule())
            } else {
                Text("轻点背面两下截屏，自动出高情商回复")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Button {
                Task { await viewModel.cycleIntensity() }
            } label: {
                Text("拉扯Lv.\(viewModel.intensity)")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color(.tertiarySystemFill))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                Task { await viewModel.readClipboardAndGenerate(hasFullAccess: hasFullAccess) }
            } label: {
                Image(systemName: "doc.on.clipboard")
                    .font(.caption)
                    .padding(5)
                    .background(Color(.tertiarySystemFill))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                Task { await viewModel.refreshReplies() }
            } label: {
                if viewModel.isRefreshing {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 22, height: 22)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .padding(5)
                        .background(Color(.tertiarySystemFill))
                        .clipShape(Circle())
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var personaStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ReplyPersona.allCases) { persona in
                    let active = persona == viewModel.selectedPersona
                    Button {
                        Task { await viewModel.switchPersona(persona) }
                    } label: {
                        Text(persona.title)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(active ? Color(red: 0.96, green: 0.34, blue: 0.54) : Color(.secondarySystemGroupedBackground))
                            .foregroundStyle(active ? .white : .primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var suggestionsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 6) {
                if let banner = viewModel.statusBanner {
                    Text(banner)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                ForEach(viewModel.snapshot?.suggestions ?? []) { item in
                    Button {
                        onInsertText(item.text)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(item.styleTag)
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.pink.opacity(0.14))
                                    .foregroundStyle(.pink)
                                    .clipShape(Capsule())
                                Text(item.rationale)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Spacer()
                                Text("点击上屏")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.pink)
                            }
                            Text(item.text)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 176)
    }

    private var bottomControlBar: some View {
        HStack(spacing: 6) {
            if needsInputModeSwitchKey {
                Button(action: onNextKeyboard) {
                    Image(systemName: "globe")
                        .font(.system(size: 15))
                        .frame(width: 36, height: 32)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 4) {
                ForEach(quickEmojis, id: \.self) { emoji in
                    Button {
                        onInsertText(emoji)
                    } label: {
                        Text(emoji)
                            .font(.system(size: 15))
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }

            Button(action: onDeleteBackward) {
                Image(systemName: "delete.left")
                    .font(.system(size: 14))
                    .frame(width: 40, height: 32)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            Button {
                onInsertText("\n")
            } label: {
                Text("发送")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 32)
                    .background(Color(red: 0.96, green: 0.34, blue: 0.54))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        }
    }
}

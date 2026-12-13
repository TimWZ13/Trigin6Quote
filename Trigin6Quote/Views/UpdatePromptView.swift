import SwiftUI
import AppKit

/// 更新提示弹窗 — 展示版本号、更新说明、下载进度
/// ©️Trigin · v1.3.0 新增
struct UpdatePromptView: View {
    @EnvironmentObject var checker: UpdateChecker
    @Environment(\.colorScheme) private var colorScheme

    private let releasesPageURL = URL(string: "https://github.com/TimWZ13/Trigin6Quote/releases")!

    private var isBusy: Bool {
        checker.phase == .downloading || checker.phase == .installing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            Divider().overlay(AppTheme.cardBorder(for: colorScheme))
            content
            Spacer(minLength: 0)
            footer
        }
        .padding(24)
        .frame(width: 520, height: 470)
        .background(AppTheme.solidBackground(for: colorScheme))
        .interactiveDismissDisabled(isBusy)
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: headerIcon)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(AppTheme.accent)

            VStack(alignment: .leading, spacing: 3) {
                Text(headerTitle)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary(for: colorScheme))
                Text("Trigin6Quote · ©️Trigin")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
            }

            Spacer()
        }
    }

    private var headerIcon: String {
        switch checker.phase {
        case .updateAvailable: return "arrow.down.circle.fill"
        case .upToDate: return "checkmark.seal.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .checking, .downloading, .installing: return "arrow.triangle.2.circlepath"
        case .idle: return "arrow.triangle.2.circlepath"
        }
    }

    private var headerTitle: String {
        switch checker.phase {
        case .updateAvailable: return "发现新版本"
        case .upToDate: return "已是最新版本"
        case .failed: return "更新未完成"
        case .checking: return "正在检查更新"
        case .downloading: return "正在下载新版本"
        case .installing: return "正在安装"
        case .idle: return "检查更新"
        }
    }

    // MARK: - 内容

    @ViewBuilder
    private var content: some View {
        switch checker.phase {
        case .checking:
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("正在检查 GitHub 上的最新版本…")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text("检查或安装过程中遇到问题：")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary(for: colorScheme))
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Text("你也可以前往 GitHub Releases 页面手动下载安装包。")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .downloading:
            VStack(alignment: .leading, spacing: 12) {
                Text("正在从 GitHub 下载 v\(checker.availableUpdate?.version ?? "")…")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary(for: colorScheme))

                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(AppTheme.accentText(for: colorScheme))

                Text("下载完成后将自动替换应用并重启，收藏、设置等本地数据会完整保留。")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .installing:
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("安装完成，应用即将自动重启…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary(for: colorScheme))
                }
                Text("如果应用没有自动重新打开，请手动从「应用程序」文件夹启动。")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .updateAvailable:
            if let update = checker.availableUpdate {
                updateDetails(update)
            }

        case .upToDate:
            VStack(alignment: .leading, spacing: 8) {
                Text("当前版本 v\(AppInfo.version) 已是最新版本。")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
                Text("你可以在 GitHub Releases 页面查看历史版本。")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .idle:
            EmptyView()
        }
    }

    private func updateDetails(_ update: UpdateInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("v\(AppInfo.version)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                Image(systemName: "arrow.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                Text("v\(update.version)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.accentText(for: colorScheme))
                Spacer()
                if update.assetSize > 0 {
                    Text(ByteCountFormatter.string(fromByteCount: update.assetSize, countStyle: .file))
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                }
            }

            Text("更新内容")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary(for: colorScheme))

            ScrollView {
                Text(update.notes.isEmpty ? "暂无更新说明。" : update.notes)
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: 170)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(AppTheme.cardBackground(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(AppTheme.cardBorder(for: colorScheme), lineWidth: 1)
            )

            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.accentText(for: colorScheme))
                Text("收藏、设置等本地数据会保留，安装完成后自动重启。")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
            }
        }
    }

    // MARK: - 底部按钮

    @ViewBuilder
    private var footer: some View {
        HStack(spacing: 10) {
            Spacer()

            switch checker.phase {
            case .updateAvailable:
                Button("稍后") {
                    checker.showPrompt = false
                }
                Button("查看发布页") {
                    if let url = checker.availableUpdate?.pageURL {
                        _ = NSWorkspace.shared.open(url)
                    }
                }
                Button("下载并安装") {
                    Task { await checker.downloadAndInstall() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accentText(for: colorScheme))

            case .failed:
                Button("查看发布页") {
                    _ = NSWorkspace.shared.open(releasesPageURL)
                }
                Button("重试") {
                    Task { await checker.checkForUpdates(manual: true) }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accentText(for: colorScheme))
                Button("关闭") {
                    checker.showPrompt = false
                }

            case .upToDate:
                Button("查看发布页") {
                    _ = NSWorkspace.shared.open(releasesPageURL)
                }
                Button("好的") {
                    checker.showPrompt = false
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accentText(for: colorScheme))

            case .checking, .downloading, .installing, .idle:
                EmptyView()
            }
        }
    }
}

import SwiftUI
import AppKit
import ServiceManagement

/// 设置视图 — 外观、字号、分享等实际可配置项
/// ©️Trigin
struct SettingsView: View {
    @EnvironmentObject var store: QuoteStore
    @EnvironmentObject var updateChecker: UpdateChecker
    @ObservedObject private var appearance = AppearanceStore.shared
    @Environment(\.colorScheme) private var colorScheme

    // 外观模式：0=跟随系统 1=浅色 2=深色
    @AppStorage("appearanceMode") private var appearanceMode: Int = 0
    // 字号：0=小 1=中 2=大
    @AppStorage("quoteFontSize") private var quoteFontSize: Int = 1
    // 分享时附带应用签名
    @AppStorage("shareWithSignature") private var shareWithSignature: Bool = true
    // 开机自启动 — 通过 SMAppService 注册（macOS 13+，沙盒/App Store 兼容）
    @AppStorage("launchAtLogin") private var launchAtLogin: Bool = false
    // v1.3.0 新增：启动时自动检查 GitHub 新版本
    @AppStorage("autoCheckUpdates") private var autoCheckUpdates: Bool = true

    // v1.1.0 新增
    @State private var showChangelog = false
    @State private var expandCategoryBreakdown = false

    var body: some View {
        TabView {
            generalSettings
                .tabItem {
                    Label("通用", systemImage: "gearshape")
                }

            aboutSettings
                .tabItem {
                    Label("关于", systemImage: "info.circle")
                }
        }
        .frame(width: 500, height: 580)
        .sheet(isPresented: $showChangelog) {
            ChangelogView(scheme: colorScheme)
        }
        .alert("背景图片", isPresented: Binding(
            get: { appearance.errorMessage != nil },
            set: { if !$0 { appearance.errorMessage = nil } }
        )) {
            Button("好") { appearance.errorMessage = nil }
        } message: {
            Text(appearance.errorMessage ?? "")
        }
    }

    // MARK: - 通用设置

    private var generalSettings: some View {
        Form {
            Section("外观") {
                Picker("显示模式", selection: $appearanceMode) {
                    Text("跟随系统").tag(0)
                    Text("浅色模式").tag(1)
                    Text("深色模式").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: appearanceMode) { _, newValue in
                    // 通知 App 重新应用配色
                    NotificationCenter.default.post(name: .appearanceDidChange, object: nil)
                }

                Picker("语录字号", selection: $quoteFontSize) {
                    Text("小").tag(0)
                    Text("中").tag(1)
                    Text("大").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: quoteFontSize) { _, _ in
                    NotificationCenter.default.post(name: .fontSizeDidChange, object: nil)
                }
            }

            // v2.3.0 背景自定义；默认仍为宣纸米黄
            Section("背景") {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7),
                    spacing: 10
                ) {
                    ForEach(BackgroundTheme.allCases) { theme in
                        backgroundSwatch(theme)
                    }
                }
                .padding(.vertical, 4)

                if appearance.theme == .custom {
                    ColorPicker(
                        "自定义底色",
                        selection: Binding(
                            get: { appearance.customColor },
                            set: { appearance.customColor = $0 }
                        ),
                        supportsOpacity: false
                    )
                }

                if appearance.theme == .image {
                    HStack {
                        Button("选择图片…") { appearance.chooseImage() }
                        if appearance.imageFilename != nil {
                            Button("移除图片", role: .destructive) { appearance.removeImage() }
                        }
                        Spacer()
                    }
                    Text("图片会复制到应用支持目录；浅色/深色模式下都会自动添加可读性遮罩。")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                }

                Button("恢复默认米黄背景") { appearance.resetToDefault() }
                    .disabled(appearance.theme == .parchment)
            }

            Section("分享") {
                Toggle("分享时附带应用签名", isOn: $shareWithSignature)
                    .onChange(of: shareWithSignature) { _, _ in
                        NotificationCenter.default.post(name: .sharePreferenceDidChange, object: nil)
                    }
            }

            Section("启动") {
                Toggle("开机自启动", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        guard AppInfo.isProperlyBundled else {
                            print("开机自启动仅在打包为 .app 后可用（当前为调试模式）")
                            return
                        }
                        do {
                            if newValue {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = !newValue
                            print("开机自启动设置失败: \(error.localizedDescription)")
                        }
                    }
                    .onAppear {
                        guard AppInfo.isProperlyBundled else { return }
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
            }

            // v1.3.0 新增：GitHub Releases 自动更新 ©️Trigin
            Section("更新") {
                Toggle("启动时自动检查更新", isOn: $autoCheckUpdates)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("当前版本")
                            .foregroundStyle(AppTheme.textPrimary(for: colorScheme))
                        Text("v\(AppInfo.version)")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                    }

                    Spacer()

                    Button {
                        Task { await updateChecker.checkForUpdates(manual: true) }
                    } label: {
                        if updateChecker.phase == .checking {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("检查中…")
                            }
                        } else {
                            Text("检查更新")
                        }
                    }
                    .disabled(
                        updateChecker.phase == .checking
                            || updateChecker.phase == .downloading
                            || updateChecker.phase == .installing
                    )
                }

                Text("更新包从 GitHub Releases 下载，收藏与设置等本地数据会自动保留。")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
            }

            Section("语录数据") {
                HStack {
                    Text("总语录数")
                    Spacer()
                    Text("\(store.totalQuoteCount) 条")
                        .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                }
                HStack {
                    Text("每日展示")
                    Spacer()
                    Text("6 条")
                        .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                }
                HStack {
                    Text("已收藏")
                    Spacer()
                    Text("\(store.favorites.count) 条")
                        .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                }

                // v1.1.0 新增：分类计数（可折叠）
                DisclosureGroup(isExpanded: $expandCategoryBreakdown) {
                    VStack(spacing: 6) {
                        ForEach(store.categoryCounts, id: \.category) { item in
                            HStack {
                                Text(item.category)
                                    .font(.system(size: 12))
                                    .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
                                Spacer()
                                Text("\(item.count)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.accentText(for: colorScheme))
                            }
                        }
                    }
                    .padding(.top, 6)
                } label: {
                    HStack {
                        Text("分类分布")
                            .foregroundStyle(AppTheme.textPrimary(for: colorScheme))
                        Spacer()
                        Text("\(store.categoryCounts.count) 类")
                            .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
                    }
                }
            }
        }
        .padding()
    }

    // MARK: - 背景色板

    private func backgroundSwatch(_ theme: BackgroundTheme) -> some View {
        let selected = appearance.theme == theme
        return Button {
            guard theme != .image else {
                if appearance.imageFilename != nil {
                    appearance.theme = .image
                } else {
                    // 取消选图时保留原主题，避免留下“图片模式但没有图片”的空白状态。
                    appearance.chooseImage()
                }
                return
            }
            appearance.theme = theme
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: theme.previewColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    if theme == .custom {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    } else if theme == .image {
                        Image(systemName: "photo")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    }

                    if selected {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(AppTheme.accentText(for: colorScheme), lineWidth: 2)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.accentText(for: colorScheme))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .padding(4)
                    }
                }
                .frame(height: 38)

                Text(theme.title)
                    .font(.system(size: 10))
                    .foregroundStyle(
                        selected
                            ? AppTheme.accentText(for: colorScheme)
                            : AppTheme.textTertiary(for: colorScheme)
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 关于

    private var aboutSettings: some View {
        VStack(spacing: 16) {
            Image(systemName: "6.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(AppTheme.accent)

            Text("Trigin6Quote")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppTheme.textPrimary(for: colorScheme))

            Text("每天六句精选语录，激励你不断前行")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary(for: colorScheme))
                .multilineTextAlignment(.center)

            Text("共 \(store.totalQuoteCount) 条精选语录 · \(store.categoryCounts.count) 个分类")
                .font(.caption)
                .foregroundStyle(AppTheme.textTertiary(for: colorScheme))

            Spacer()
                .frame(height: 4)

            // v1.1.0 新增：版本更新日志按钮
            Button {
                showChangelog = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 12))
                    Text("版本更新日志 (CHANGELOG)")
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.buttonBackground(for: colorScheme, isHovering: false))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(AppTheme.buttonBorder(for: colorScheme, isHovering: false), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .help("查看当前版本与历史版本的更新说明")

            Spacer()

            Text("\(AppInfo.copyright)  v\(AppInfo.version)")
                .font(.caption)
                .foregroundStyle(AppTheme.textTertiary(for: colorScheme))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - CHANGELOG 弹窗视图
// ©️Trigin

struct ChangelogView: View {
    let scheme: ColorScheme
    @Environment(\.dismiss) private var dismiss

    /// 版本更新记录（最新在最前）
    private let entries: [(version: String, date: String, title: String, items: [String])] = [
        (
            version: "v2.3.1.10",
            date: "2026-12-12",
            title: "背景自定义、界面精简与稳定性修复",
            items: [
                "【界面】主窗口改为更轻的悬浮工具条，弱化重复边框与按钮，突出语录正文",
                "【界面】新增低饱和预设背景，默认保留首次使用的宣纸米黄",
                "【新功能】支持自定义背景颜色，或选择本地图片作为背景（自动复制到应用支持目录）",
                "【新功能】「随机一句」从完整语录库抽取，不再局限于今日 6 条",
                "【新功能】语录可复制或保存为 1200×1500 PNG 图片，长语录自动缩放排版",
                "【体验】长语录正文改为卡片内滚动，避免小窗口溢出；操作反馈改为轻量 Toast",
                "【兼容】菜单栏、收藏页、聊天室同步应用背景偏好；新增随机与图片复制快捷键",
                "【修复】收藏改用跨启动稳定的正文键，修复重启后心形状态丢失，并清理重复收藏",
                "【修复】校验每日语录存档索引，异常时自动重建，避免空白或越界",
                "【修复】首次启动的默认字号与分享签名开关现在和实际读取一致",
                "【修复】取消选择背景图片时保留原主题，不再进入无图的图片模式",
                "【修复】收紧更新包域名校验，并避免随机连续命中同一条语录",
                "【修复】离开语录页时取消 Toast 延时任务，避免过期提示"
            ]
        ),
        (
            version: "v1.3.2",
            date: "2026-12-08",
            title: "代码检查与安装脚本修复",
            items: [
                "【修复】UpdateChecker 补充 Combine 导入，避免 ObservableObject / @Published 无法解析",
                "【修复】安装脚本在 pipefail 下可能因 grep / head 管道提前关闭而误退出",
                "【修复】安装脚本改用通配符查找 .app，不再依赖 find -maxdepth",
                "【优化】DMG 打包使用 ditto 复制，完整保留代码签名与资源分支",
                "【检查】全部 Swift 文件语法解析、脚本 bash -n、安装与打包流程模拟均已通过"
            ]
        ),
        (
            version: "v1.3.1",
            date: "2026-12-08",
            title: "免签名安装优化",
            items: [
                "【优化】打包时为 App 执行免费的 ad-hoc 签名，避免 Apple Silicon 提示「已损坏」",
                "【优化】新增 scripts/install.sh，一条命令完成下载、安装、清除隔离与签名",
                "【优化】无 /Applications 写入权限时自动安装到 ~/Applications，无需管理员密码",
                "【优化】自动更新在非「应用程序」目录运行时自动迁移到可写位置",
                "【说明】ad-hoc 签名无法替代 Apple 付费公证，首次安装仍需使用安装脚本绕过 Gatekeeper"
            ]
        ),
        (
            version: "v1.3.0",
            date: "2026-12-08",
            title: "新增 GitHub Releases 自动更新",
            items: [
                "【新功能】启动时自动检查 GitHub 最新 Release，发现新版本主动提示",
                "【新功能】点击「下载并安装」后自动下载 DMG、替换应用并重新启动",
                "【新功能】设置页新增「检查更新」按钮与「启动时自动检查更新」开关",
                "【新功能】应用菜单新增「检查更新…」入口",
                "【体验】更新弹窗展示版本号、更新说明、安装包大小与数据保留说明",
                "【安全】仅接受 HTTPS 且来自 github.com / githubusercontent.com 的下载地址",
                "【数据】收藏、设置、分类偏好等 UserDefaults 数据在升级后完整保留"
            ]
        ),
        (
            version: "v1.2.3",
            date: "2026-09-13",
            title: "新增欢迎页 + 修复并发隔离",
            items: [
                "【新功能】首次启动时弹出动画欢迎页，展示品牌形象",
                "【动画】幕布拉开 → 文字浮现 → 流光溢彩 → 开始按钮，完整开场序列",
                "【技术】原生 SwiftUI Canvas + TimelineView 实现流光和条纹动画",
                "【体验】仅在首次启动时显示，之后不再打扰；用户可随时在设置中重置",
                "【修复】修复 QuoteStore 中逃逸捕获 self 导致的并发编译错误",
                "【修复】修复聊天室 WebView 代理方法与 JS 消息回调的主 actor 隔离错误",
                "【优化】代理方法标记 nonisolated，统一在主队列更新 UI，符合 Swift 并发隔离规范"
            ]
        ),
        (
            version: "v1.1.0",
            date: "2026-07-29",
            title: "功能更新：收藏导出/导入 + 分类筛选",
            items: [
                "【新功能】收藏页新增 JSON 导出 / 导入，支持「合并」和「替换」两种策略",
                "【新功能】主界面顶部新增分类 Chip 筛选栏，可按分类查看今日 6 条",
                "【新功能】收藏页新增收藏内分类 Chip 筛选，带每类数量显示",
                "【新功能】设置页「通用」新增分类分布统计（可折叠查看每类语录数）",
                "【新功能】设置页「关于」新增 CHANGELOG 版本更新日志入口",
                "【体验】导入/导出结果、写入失败等操作统一使用底部 Toast 提示",
                "【优化】用户选择的主界面分类筛选偏好会持久化，下次启动自动恢复",
                "【规范】版本号规则确定：第1位=界面大更新，第2位=功能更新，第3位=修复问题"
            ]
        ),
        (
            version: "v1.0.0",
            date: "2026-07-29",
            title: "首个正式版本发布",
            items: [
                "每天随机 6 条精选语录卡片浏览，每日结果固定",
                "收藏 / 取消收藏、复制、系统分享（AirDrop/备忘录等）",
                "侧边栏：每日语录、聊天室、我的收藏、全部语录（搜索+分类筛选）",
                "菜单栏扩展：快捷打开主窗口 / 聊天室 / 下一条 / 收藏",
                "设置：外观（跟随/浅色/深色）、语录字号、开机自启动、分享签名",
                "聊天室 WebView：遮挡右上角系统关闭按钮，防止误关",
                "每日语录与收藏状态自动持久化到 UserDefaults"
            ]
        )
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("版本更新日志")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary(for: scheme))
                    Text("©️Trigin · 版本编号：界面.功能.优化.修复")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textTertiary(for: scheme))
                }
                Spacer()
                Button("关闭") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Divider().overlay(AppTheme.cardBorder(for: scheme))

            // 列表
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(entries, id: \.version) { entry in
                        versionEntry(entry)
                    }
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 560, height: 540)
        .background(AppTheme.solidBackground(for: scheme))
    }

    private func versionEntry(_ entry: (version: String, date: String, title: String, items: [String])) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(entry.version)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(scheme == .light ? .black : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(AppTheme.accent)
                    )
                Text(entry.date)
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary(for: scheme))
                Spacer()
            }

            Text(entry.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary(for: scheme))

            VStack(alignment: .leading, spacing: 6) {
                ForEach(entry.items, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("·")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(AppTheme.accent)
                        Text(item)
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary(for: scheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.leading, 2)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppTheme.cardBackground(for: scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(AppTheme.cardBorder(for: scheme), lineWidth: 1)
        )
    }
}

// MARK: - 通知名称

extension Notification.Name {
    static let appearanceDidChange = Notification.Name("appearanceDidChange")
    static let fontSizeDidChange = Notification.Name("fontSizeDidChange")
    static let sharePreferenceDidChange = Notification.Name("sharePreferenceDidChange")
}

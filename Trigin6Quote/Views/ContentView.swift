import SwiftUI
import AppKit

/// 主内容视图 - 侧边栏 + 内容区
/// 根据选中 Tab 切换不同的功能模块
/// ©️Trigin
struct ContentView: View {
    @EnvironmentObject var store: QuoteStore
    @EnvironmentObject var windowOpener: WindowOpener
    @EnvironmentObject var updateChecker: UpdateChecker
    // 根视图观察外观变化，使侧边栏、收藏页等子界面的卡片配色同步刷新。
    // 顶部背景按钮所需的 openSettings 仍定义在实际使用它的 QuoteView 中。
    @ObservedObject private var appearance = AppearanceStore.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedTab: SidebarTab = .quotes
    @State private var showFavorites = false

    var body: some View {
        NavigationSplitView {
            SidebarView(selectedTab: $selectedTab)
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 220)
        } detail: {
            mainContentView
                .frame(minWidth: 600, minHeight: 500)
        }
        .navigationSplitViewStyle(.balanced)
        // v1.3.0 自动更新提示 ©️Trigin
        .sheet(isPresented: $updateChecker.showPrompt) {
            UpdatePromptView()
                .environmentObject(updateChecker)
        }
        .task {
            // 捕获 openWindow，主窗口关闭后仍可重新打开
            windowOpener.openMain = {
                openWindow(id: "main")
                NSApp.activate()
            }

            // 启动后延迟自动检查，避免打断欢迎页动画
            let autoCheck = UserDefaults.standard.object(forKey: "autoCheckUpdates") as? Bool ?? true
            guard autoCheck else { return }
            try? await Task.sleep(for: .seconds(3))
            await updateChecker.autoCheckIfNeeded()
        }
    }

    // MARK: - 主内容切换
    @ViewBuilder
    private var mainContentView: some View {
        switch selectedTab {
        case .quotes:
            QuoteView(
                store: store,
                showFavorites: $showFavorites
            )
        case .chat:
            ChatMainView()
        case .favorites:
            FavoritesView(store: store)
        }
    }
}

// MARK: - 语录视图（从原 ContentView 抽取）

struct QuoteView: View {
    @ObservedObject var store: QuoteStore
    @Binding var showFavorites: Bool
    @ObservedObject private var appearance = AppearanceStore.shared
    @Environment(\.openSettings) private var openSettings
    @Environment(\.colorScheme) private var colorScheme

    @State private var toast: QuoteToast?
    @State private var toastTask: Task<Void, Never>?
    @State private var cardAppeared = false

    private var scheme: ColorScheme { colorScheme }
    private var categories: [String] { QuoteData.allCategories }

    var body: some View {
        ZStack {
            AppBackgroundView()

            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 44)
                    .padding(.top, 28)

                categoryChipBar
                    .padding(.top, 14)
                    .padding(.bottom, 8)

                Spacer(minLength: 12)

                dailyIndicator
                    .padding(.bottom, 18)

                quoteCardView
                    .padding(.horizontal, 60)
                    .opacity(cardAppeared ? 1 : 0)
                    .offset(y: cardAppeared ? 0 : 10)

                Spacer(minLength: 16)

                quoteToolbar
                    .padding(.bottom, 30)
            }
        }
        .sheet(isPresented: $showFavorites) { FavoritesView(store: store) }
        .overlay(alignment: .bottom) {
            if let toast {
                QuoteToastView(toast: toast, scheme: scheme)
                    .padding(.bottom, 118)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.45)) { cardAppeared = true }
        }
        .onDisappear {
            toastTask?.cancel()
            toastTask = nil
            toast = nil
        }
    }

    // MARK: - 分类 Chip 栏（主界面用）

    private var categoryChipBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                CategoryChip(
                    label: "全部",
                    isSelected: store.selectedDailyCategory == nil,
                    scheme: scheme
                ) {
                    store.selectedDailyCategory = nil
                }

                ForEach(categories, id: \.self) { cat in
                    CategoryChip(
                        label: cat,
                        isSelected: store.selectedDailyCategory == cat,
                        scheme: scheme
                    ) {
                        store.selectedDailyCategory = cat
                    }
                }
            }
            .padding(.horizontal, 44)
        }
    }

    // MARK: - 顶部栏
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date().formattedDate)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AppTheme.textTertiary(for: scheme))
                    .tracking(0.5)
                Text("Trigin6Quote")
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(AppTheme.textPrimary(for: scheme))
            }

            Spacer()

            HStack(spacing: 10) {
                HeaderButton(
                    icon: appearance.theme == .image ? "photo" : "paintpalette",
                    tooltip: "背景与外观",
                    scheme: scheme
                ) { openSettings() }

                HeaderButton(
                    icon: "bookmark.fill",
                    tooltip: "我的收藏",
                    color: AppTheme.accent,
                    scheme: scheme
                ) { showFavorites = true }
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: - 每日指示器
    private var dailyIndicator: some View {
        Group {
            if store.isShowingRandomQuote {
                Text("随机一句")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.accentText(for: scheme))
                    .tracking(1.2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(AppTheme.accent.opacity(0.18)))
            } else {
                HStack(spacing: 10) {
                    ForEach(0..<min(6, store.dailyQuotes.count), id: \.self) { idx in
                        Circle()
                            .fill(idx == store.currentIndex ? AppTheme.accentDeep : AppTheme.textTertiary(for: scheme).opacity(0.25))
                            .frame(width: idx == store.currentIndex ? 9 : 5, height: idx == store.currentIndex ? 9 : 5)
                            .animation(.easeInOut(duration: 0.25), value: store.currentIndex)
                    }
                }
            }
        }
        .frame(height: 18)
    }

    // MARK: - 语录卡片
    private var quoteCardView: some View {
        VStack(spacing: 22) {
            HStack {
                Image(systemName: "quote.opening")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(AppTheme.accentDeep.opacity(0.75))
                Spacer()
                Text(QuoteData.normalizedCategory(for: store.currentQuote))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.textTertiary(for: scheme))
                    .tracking(1.4)
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    Text(store.currentQuote.text)
                        .font(.system(size: store.quoteFontSize, weight: .medium, design: .serif))
                        .foregroundStyle(AppTheme.textPrimary(for: scheme))
                        .multilineTextAlignment(.center)
                        .lineSpacing(13)
                        .frame(maxWidth: 560)
                        .fixedSize(horizontal: false, vertical: true)

                    if let translation = store.currentQuote.translation, !translation.isEmpty {
                        Text(translation)
                            .font(.system(size: 14, weight: .regular, design: .default))
                            .foregroundStyle(AppTheme.textSecondary(for: scheme).opacity(0.88))
                            .italic()
                            .multilineTextAlignment(.center)
                            .lineSpacing(6)
                            .frame(maxWidth: 500)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
            }
            .frame(maxHeight: 200)

            VStack(spacing: 8) {
                Rectangle()
                    .fill(AppTheme.accentDeep.opacity(0.38))
                    .frame(width: 32, height: 1)

                Text(store.currentQuote.author)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AppTheme.accentText(for: scheme))
            }
        }
        .padding(.horizontal, 46)
        .padding(.vertical, 34)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .fill(.ultraThinMaterial)
        )
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .fill(AppTheme.cardBackground(for: scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .strokeBorder(AppTheme.cardBorder(for: scheme), lineWidth: 1)
        )
        .shadow(
            color: scheme == .light ? Color.black.opacity(0.07) : Color.black.opacity(0.38),
            radius: scheme == .light ? 32 : 46,
            y: scheme == .light ? 14 : 18
        )
    }

    // MARK: - 悬浮工具条

    private var quoteToolbar: some View {
        HStack(spacing: 3) {
            toolbarIcon("chevron.left", help: "上一条（⌘L）") {
                store.previousQuote()
            }
            toolbarIcon("chevron.right", help: "下一条（⌘R）") {
                store.nextQuote()
            }

            Rectangle()
                .fill(AppTheme.cardBorder(for: scheme))
                .frame(width: 1, height: 20)
                .padding(.horizontal, 7)

            Button {
                store.randomQuote()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "shuffle")
                        .font(.system(size: 13, weight: .medium))
                    Text("随机一句")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(AppTheme.accentText(for: scheme))
                .padding(.horizontal, 12)
                .frame(height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("从完整语录库随机抽取")

            Rectangle()
                .fill(AppTheme.cardBorder(for: scheme))
                .frame(width: 1, height: 20)
                .padding(.horizontal, 7)

            toolbarIcon(
                store.isFavorite(store.currentQuote) ? "heart.fill" : "heart",
                help: "收藏（⌘F）",
                tint: store.isFavorite(store.currentQuote) ? AppTheme.accentText(for: scheme) : nil
            ) {
                store.toggleFavorite(store.currentQuote)
            }

            toolbarIcon("doc.on.doc", help: "复制文字（⌘⇧C）") {
                store.copyQuote(store.currentQuote)
                showToast("已复制语录", symbol: "checkmark.circle.fill")
            }

            Menu {
                Button {
                    copyQuoteImage()
                } label: {
                    Label("复制为图片", systemImage: "photo.on.rectangle")
                }

                Button {
                    saveQuoteImage()
                } label: {
                    Label("保存图片…", systemImage: "square.and.arrow.down")
                }

                Divider()

                Button {
                    showShareSheet()
                } label: {
                    Label("系统分享…", systemImage: "square.and.arrow.up")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary(for: scheme))
                    .frame(width: 36, height: 34)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 36)
            .help("图片与分享")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(AppTheme.cardBorder(for: scheme), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(scheme == .light ? 0.07 : 0.28), radius: 18, y: 8)
    }

    private func toolbarIcon(_ icon: String, help: String, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        ToolbarIconButton(icon: icon, help: help, tint: tint, scheme: scheme, action: action)
    }

    // MARK: - 操作反馈

    private func showToast(_ message: String, symbol: String, isError: Bool = false) {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.18)) {
            toast = QuoteToast(message: message, symbol: symbol, isError: isError)
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.22)) { toast = nil }
        }
    }

    private func copyQuoteImage() {
        if QuoteImageExporter.copyToPasteboard(store.currentQuote, fontSize: store.quoteFontSize) {
            showToast("已复制为图片", symbol: "photo.on.rectangle.angled")
        } else {
            showToast("图片生成失败", symbol: "exclamationmark.triangle.fill", isError: true)
        }
    }

    private func saveQuoteImage() {
        switch QuoteImageExporter.saveWithPanel(store.currentQuote, fontSize: store.quoteFontSize) {
        case .saved:
            showToast("图片已保存", symbol: "checkmark.circle.fill")
        case .failed:
            showToast("图片保存失败", symbol: "exclamationmark.triangle.fill", isError: true)
        case .cancelled:
            break
        }
    }

    private func showShareSheet() {
        let text = store.shareText(for: store.currentQuote)
        guard let window = NSApp.keyWindow,
              let contentView = window.contentView else {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            showToast("已复制语录", symbol: "checkmark.circle.fill")
            return
        }
        let picker = NSSharingServicePicker(items: [text])
        picker.show(relativeTo: contentView.bounds, of: contentView, preferredEdge: .minY)
    }
}

// MARK: - 工具条按钮

private struct ToolbarIconButton: View {
    let icon: String
    let help: String
    var tint: Color?
    let scheme: ColorScheme
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tint ?? AppTheme.textSecondary(for: scheme))
                .frame(width: 36, height: 34)
                .contentShape(Rectangle())
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(AppTheme.buttonBackground(for: scheme, isHovering: hovering))
                        .opacity(hovering ? 1 : 0)
                )
                .scaleEffect(hovering ? 1.04 : 1)
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
    }
}

// MARK: - 轻提示

private struct QuoteToast: Equatable {
    let message: String
    let symbol: String
    let isError: Bool
}

private struct QuoteToastView: View {
    let toast: QuoteToast
    let scheme: ColorScheme

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: toast.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(toast.isError ? Color.red : AppTheme.accentText(for: scheme))
            Text(toast.message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary(for: scheme))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Capsule(style: .continuous).fill(.ultraThinMaterial))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(AppTheme.cardBorder(for: scheme), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 16, y: 6)
    }
}

// MARK: - 顶部按钮

struct HeaderButton: View {
    let icon: String
    let tooltip: String
    var color: Color? = nil
    let scheme: ColorScheme
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(color ?? AppTheme.textSecondary(for: scheme))
                .frame(width: 38, height: 38)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(AppTheme.buttonBackground(for: scheme, isHovering: hovering))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(AppTheme.buttonBorder(for: scheme, isHovering: hovering), lineWidth: 1)
                )
                .scaleEffect(hovering ? 1.08 : 1.0)
                .animation(.easeOut(duration: 0.15), value: hovering)
        }
        .buttonStyle(.plain)
        .help(tooltip)
        .onHover { hovering = $0 }
    }
}

// MARK: - 预览

#if DEBUG
#Preview {
    ContentView()
        .environmentObject(QuoteStore())
        .environmentObject(WindowOpener())
        .environmentObject(UpdateChecker())
        .frame(width: 900, height: 650)
}
#endif

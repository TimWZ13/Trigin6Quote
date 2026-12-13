# Trigin6Quote · 每日六语录

> 每天六句精选语录，激励你不断前行。
> macOS 菜单栏常驻 · 主窗口沉浸阅读 · 内嵌公共聊天室

![macOS 14+](https://img.shields.io/badge/platform-macOS%2014%2B-blue)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-purple)
![License: MIT](https://img.shields.io/badge/License-MIT-green)
![Version](https://img.shields.io/badge/version-2.3.1.10-brightgreen)

---

## ✨ 功能特性

- **每日六条精选语录** — 基于日期种子确定性生成，同一天内容稳定，次日自动刷新
- **多分类语录库** — 古典、现代、哲思、励志等多分类，支持分类筛选与全文搜索
- **主界面分类筛选** — 顶部 Chip 栏按分类筛选今日 6 条，偏好自动持久化
- **收藏管理** — 一键收藏/取消，收藏数据持久化于 UserDefaults
- **收藏导出 / 导入** — 支持 JSON 导出与导入，可选「合并（跳过重复）」或「替换」两种策略
- **收藏内分类筛选** — 收藏页按分类 Chip 过滤，每类带数量统计
- **菜单栏常驻** — `MenuBarExtra` 实现，点击图标即可预览今日语录、快速操作
- **内嵌聊天室** — 基于 WKWebView 内嵌公共聊天室（由 [Chatango](https://chatango.com) 提供），无需开浏览器即可交流
- **主窗口沉浸阅读** — `NavigationSplitView` 双栏布局：侧边栏 / 语录正文
- **外观自适应** — 跟随系统深浅色，也可在设置中强制指定
- **字号调节** — 小 / 中 / 大 三档，实时生效
- **开机自启动** — 基于 `SMAppService.mainApp`（macOS 13+ 官方 API，沙盒兼容）
- **键盘快捷键** — `⌘R` 下一条 / `⌘L` 上一条 / `⌘⇧D` 随机一句 / `⌘F` 收藏 / `⌘⇧C` 复制 / `⌘⌥C` 复制为图片 / `⌘0` 显示主窗口
- **分类分布统计** — 设置页可折叠查看各分类语录数量
- **CHANGELOG 入口** — 设置页内置版本更新日志，随时查看历史变更
- **自定义背景** — 宣纸米黄（默认）、雾白、青野、海岚、暮紫、自定义颜色与本地图片背景，设置自动持久化
- **语录图片** — 一键复制或保存为 1200×1500 PNG，长文本自动缩放排版
- **自动检查更新** — 启动时检查 GitHub Releases，发现新版本可一键下载并自动安装，收藏与设置完整保留

## 🍎 免签名安装（无需修改系统设置）

本项目没有 Apple 付费开发者签名，直接双击从网上下载的 App 会被 Gatekeeper 拦截。在不购买签名、不修改系统安全设置的前提下，请使用下面的方式安装。

### 方式一：一条命令安装（推荐）

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimWZ13/Trigin6Quote/main/scripts/install.sh)"
```

脚本会自动完成：下载最新 DMG → 复制到「应用程序」（无写入权限时用 `~/Applications`）→ 清除隔离属性 → ad-hoc 签名 → 启动应用。

### 方式二：已下载 DMG 时

1. 双击 DMG 打开
2. 打开「终端」，把 DMG 里的 `install.sh` 拖进终端，回车：

```bash
bash "/Volumes/Trigin6Quote/install.sh"
```

### 为什么不能完全零提示

Gatekeeper 在 App 启动之前由系统检查，应用自身代码无法关闭它。ad-hoc 签名是免费的，但 Apple 公证（Notarization）必须付费加入开发者计划。

上面的脚本通过 `curl` 下载并主动清除 `com.apple.quarantine`，所以不会弹出「无法验证开发者」，也不需要去「隐私与安全性」里点「仍要打开」。安装完成后的应用内自动更新也会自动清除隔离属性，不会再被拦截。

## 🚀 构建

### 方式一：SwiftPM 命令行（调试用）

```bash
git clone https://github.com/TimWZ13/Trigin6Quote.git
cd Trigin6Quote
swift build
```

产物：`.build/debug/Trigin6Quote`（裸可执行文件，**非 `.app` 包**）。

### 方式二：生成 `.app` 包（推荐分发用）

```bash
swift build -c release
# 生成 .app 包结构
mkdir -p Trigin6Quote.app/Contents/MacOS
cp .build/release/Trigin6Quote Trigin6Quote.app/Contents/MacOS/
# 补 Info.plist 与图标（见下方模板）
```

复制完成后建议执行免费的 ad-hoc 签名，否则 Apple Silicon 可能提示「应用已损坏」：

```bash
codesign --force --deep --sign - Trigin6Quote.app
```

最小 `Info.plist` 模板：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Trigin6Quote</string>
    <key>CFBundleName</key>
    <string>Trigin6Quote</string>
    <key>CFBundleIdentifier</key>
    <string>com.trigin.trigin6quote</string>
    <key>CFBundleVersion</key>
    <string>23110</string>
    <key>CFBundleShortVersionString</key>
    <string>2.3.1</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <false/>
</dict>
</plist>
```

### 方式三：发布打包（ad-hoc 签名 + DMG）

```bash
./scripts/build-release.sh
```

产物：`dist/Trigin6Quote.v<version>.dmg`，App 已完成免费的 ad-hoc 签名，并附带一键安装脚本 `install.sh`。

### 方式四：Xcode（推荐开发用）

```bash
open Package.swift
```

Xcode 会识别 `Package.swift` 自动创建项目，`⌘R` 直接运行调试。

## 📁 项目结构

```
Trigin6Quote/
├── Package.swift                  # SwiftPM 清单
├── README.md
├── LICENSE
├── scripts/
│   ├── build-release.sh           # Release 打包 + ad-hoc 签名 + DMG
│   └── install.sh                 # 一条命令免签安装（清除隔离 + 签名）
└── Trigin6Quote/
    ├── Trigin6QuoteApp.swift      # App 入口、Scene、AppDelegate
    ├── QuoteData.swift            # 语录数据库（内置数百条）
    ├── Models/
    │   └── Quote.swift            # 数据模型
    ├── Stores/
    │   └── QuoteStore.swift       # 状态管理（每日生成、收藏、导出/导入、分类筛选、字号缓存）
    ├── Support/
    │   ├── AppTheme.swift         # 主题配色（深浅色自适应）
    │   ├── ChatWebView.swift      # WKWebView 聊天室封装
    │   ├── AppearanceStore.swift  # 背景主题、自定义颜色与图片持久化
    │   ├── QuoteImageExporter.swift # 语录 PNG 绘制 / 复制 / 保存
    │   ├── Date+Extensions.swift  # 日期工具（缓存 DateFormatter）
    │   └── UpdateChecker.swift    # GitHub Releases 自动更新（检查/下载/安装）
    └── Views/
        ├── ContentView.swift      # 主窗口根视图 + 分类 Chip 筛选栏
        ├── SidebarView.swift      # 侧边栏
        ├── FavoritesView.swift    # 收藏 / 全部语录（导出/导入 + 收藏内分类筛选）
        ├── MenuBarView.swift      # 菜单栏视图（语录预览 + 聊天室）
        ├── SettingsView.swift     # 设置面板（背景、分类分布、CHANGELOG、更新）
        ├── UpdatePromptView.swift # 更新提示弹窗（版本说明 + 下载进度）
        └── Chat/
            └── ChatMainView.swift # 主窗口内聊天室视图
```

## 🎨 设计理念

- **米黄 + 冷白 / 深炭** 的克制配色，避免纯黑纯白的廉价感
- 衬线字体承载语录正文，无衬线字体承载 UI 文案，形成阅读层次
- `MenuBarExtra` 让应用常驻而不打扰，需要时一点即开

## 🔖 版本编号规则

| 位置 | 含义 | 示例 |
|------|------|------|
| 第 1 位 | 界面大更新 | 主窗口重构、主题重做 |
| 第 2 位 | 功能更新 | 新增导出/导入、分类筛选 |
| 第 3 位 | 现有基础优化 | 交互、性能与细节优化 |
| 第 4 位 | Bug 修复 | 稳定性与边界问题修复 |

当前应用内与 GitHub Release 使用完整版本号 `v2.3.1.10`；Apple 的 `CFBundleShortVersionString` 使用前三段 `2.3.1`，`CFBundleVersion` 使用去掉点的 `23110`。

## 📝 版本历史

- **v2.3.1.10** — 界面精简与背景自定义：宣纸/雾白/青野/海岚/暮紫/自定义颜色/本地图片背景；新增随机一句、复制/保存语录图片、轻量工具条与长文滚动排版；修复收藏跨启动失效、每日存档异常、首次启动默认值及背景选图取消等问题
- **v1.3.2** — 代码检查与修复：补充 Combine 导入、修复安装脚本管道退出与 `find -maxdepth` 兼容问题、DMG 打包保留签名
- **v1.3.1** — 免签名安装优化：ad-hoc 签名打包、一条命令安装脚本、无管理员权限时自动安装到 `~/Applications`
- **v1.3.0** — 新增 GitHub Releases 自动检查更新：启动时检查、弹窗提示、一键下载 DMG、自动替换安装并重启，收藏与设置完整保留
- **v1.2.3** — 修复并发隔离问题（QuoteStore 逃逸捕获 self、ChatWebView 代理方法与 JS 消息回调的主 actor 隔离）
- **v1.1.0** — 收藏 JSON 导出/导入 + 主界面分类筛选 Chip + 收藏内分类筛选 + 分类分布统计 + CHANGELOG 入口
- **v1.0.0** — 首个正式版本：每日六语录、收藏、复制、分享、菜单栏、聊天室、设置面板

## ⚠️ 关于聊天室

本应用内嵌的聊天室由第三方服务 **Chatango** 提供，聊天室内容、稳定性、 moderation 均由 Chatango 平台负责，本项目不维护聊天室后端。请在聊天室内遵守相关法律法规，文明交流。

## 📜 版权

```
©️Trigin 2026
MIT License
```

本项目采用 [MIT License](./LICENSE) 开源。代码中的 `©️Trigin` 版权声明用于标识原作者，不影响 MIT 协议授予的使用、修改、分发权利。

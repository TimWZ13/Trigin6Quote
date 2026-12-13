import Foundation
import Combine
import AppKit

// MARK: - 更新信息
// ©️Trigin · v1.3.0 新增 GitHub Releases 自动更新
struct UpdateInfo: Identifiable {
    let id = UUID()
    let version: String
    let notes: String
    let pageURL: URL
    let assetURL: URL
    let assetSize: Int64
}

// MARK: - 更新错误

enum UpdateError: LocalizedError {
    case badStatus(Int)
    case noAsset
    case downloadFailed(Int)
    case mountFailed
    case appNotFound
    case noWritePermission(String)

    var errorDescription: String? {
        switch self {
        case .badStatus(let code):
            return "无法获取版本信息（HTTP \(code)）"
        case .noAsset:
            return "该版本没有提供可下载的安装包（.dmg）"
        case .downloadFailed(let code):
            return "下载安装包失败（HTTP \(code)）"
        case .mountFailed:
            return "无法挂载下载的安装包"
        case .appNotFound:
            return "安装包中未找到应用程序"
        case .noWritePermission(let path):
            return "没有写入权限：\(path)，请手动将应用拖入「应用程序」文件夹"
        }
    }
}

// MARK: - 更新检查器
/// 通过 GitHub Releases API 检查、下载并安装新版本。
/// 收藏、设置等数据保存在 UserDefaults（按 Bundle Identifier 区分），
/// 覆盖安装不会清除，因此升级后自动保留。©️Trigin
@MainActor
final class UpdateChecker: ObservableObject {

    enum Phase: Equatable {
        case idle
        case checking
        case upToDate
        case updateAvailable
        case downloading
        case installing
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var availableUpdate: UpdateInfo?
    @Published var showPrompt = false

    private let owner = "TimWZ13"
    private let repository = "Trigin6Quote"
    private let lastAutoCheckKey = "lastAutoCheckDate"
    private var hasAutoChecked = false

    private var apiURL: URL {
        URL(string: "https://api.github.com/repos/\(owner)/\(repository)/releases/latest")!
    }

    // MARK: - 检查更新

    /// 启动时自动检查：每个会话只执行一次，且 1 小时内不重复请求
    func autoCheckIfNeeded() async {
        guard !hasAutoChecked else { return }
        hasAutoChecked = true

        if let last = UserDefaults.standard.object(forKey: lastAutoCheckKey) as? Date,
           Date().timeIntervalSince(last) < 3600 {
            return
        }
        await checkForUpdates(manual: false)
    }

    /// 检查 GitHub 最新 Release
    /// - Parameter manual: 手动检查时无论结果如何都弹窗反馈
    func checkForUpdates(manual: Bool = false) async {
        switch phase {
        case .checking, .downloading, .installing:
            return
        default:
            break
        }

        phase = .checking
        availableUpdate = nil

        do {
            var request = URLRequest(url: apiURL)
            request.httpMethod = "GET"
            request.timeoutInterval = 20
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("Trigin6Quote/\(AppInfo.version)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw UpdateError.badStatus(-1)
            }
            guard http.statusCode == 200 else {
                throw UpdateError.badStatus(http.statusCode)
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let latestVersion = Self.normalizedVersion(release.tagName)

            if Self.isVersion(latestVersion, newerThan: AppInfo.version) {
                guard let asset = Self.pickAsset(from: release.assets) else {
                    throw UpdateError.noAsset
                }
                guard let assetURL = URL(string: asset.browserDownloadURL),
                      assetURL.scheme == "https",
                      let host = assetURL.host,
                      host == "github.com"
                        || host.hasSuffix(".github.com")
                        || host == "githubusercontent.com"
                        || host.hasSuffix(".githubusercontent.com") else {
                    throw UpdateError.noAsset
                }

                availableUpdate = UpdateInfo(
                    version: latestVersion,
                    notes: release.body ?? "",
                    pageURL: URL(string: release.htmlURL) ?? apiURL,
                    assetURL: assetURL,
                    assetSize: asset.size
                )
                phase = .updateAvailable
                UserDefaults.standard.set(Date(), forKey: lastAutoCheckKey)
                presentPrompt()
            } else {
                phase = .upToDate
                UserDefaults.standard.set(Date(), forKey: lastAutoCheckKey)
                if manual { presentPrompt() }
            }
        } catch {
            phase = .failed(error.localizedDescription)
            if manual { presentPrompt() }
        }
    }

    // MARK: - 下载并安装

    func downloadAndInstall() async {
        guard let update = availableUpdate else { return }
        guard phase != .downloading, phase != .installing else { return }

        // 开发模式下（swift run 的裸可执行文件）无法安全替换自身，改为打开发布页
        guard AppInfo.isProperlyBundled else {
            _ = NSWorkspace.shared.open(update.pageURL)
            phase = .failed("当前为开发模式（非 .app 包），已为你打开发布页，请手动下载安装。")
            return
        }

        phase = .downloading

        do {
            let (tempURL, response) = try await URLSession.shared.download(from: update.assetURL)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                throw UpdateError.downloadFailed((response as? HTTPURLResponse)?.statusCode ?? -1)
            }

            // 移动到带扩展名的固定临时路径，便于 hdiutil 挂载
            let dmgURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("Trigin6Quote-\(update.version)-\(UUID().uuidString).dmg")
            try? FileManager.default.removeItem(at: dmgURL)
            try FileManager.default.moveItem(at: tempURL, to: dmgURL)

            try install(dmgURL: dmgURL)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// 挂载 DMG，替换当前 .app，然后由后台脚本在应用退出后重启
    private func install(dmgURL: URL) throws {
        phase = .installing

        let mountPoint = try attach(dmgURL)
        guard let sourceApp = findApp(in: mountPoint) else {
            try? detach(mountPoint)
            throw UpdateError.appNotFound
        }

        let currentBundle = Bundle.main.bundleURL
        let currentPath = currentBundle.path
        let isTranslocated = currentPath.contains("/AppTranslocation/")
        let currentParent = currentBundle.deletingLastPathComponent().standardizedFileURL.path
        let homeApplications = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)

        // 只有已经位于「应用程序」目录且可写时才原位替换；
        // 从 DMG、下载目录或只读位置运行时，迁移到可写的「应用程序」目录。
        let applicationParents = ["/Applications", homeApplications.standardizedFileURL.path]
        let targetApp: URL
        if currentPath.hasSuffix(".app"),
           !currentPath.hasPrefix("/Volumes/"),
           !isTranslocated,
           applicationParents.contains(currentParent),
           FileManager.default.isWritableFile(atPath: currentParent) {
            targetApp = currentBundle
        } else {
            let systemApplications = URL(fileURLWithPath: "/Applications", isDirectory: true)
            let baseDirectory: URL
            if FileManager.default.isWritableFile(atPath: systemApplications.path) {
                baseDirectory = systemApplications
            } else {
                // 无管理员权限时退回到 ~/Applications，避免要求输入密码
                baseDirectory = homeApplications
                try? FileManager.default.createDirectory(
                    at: baseDirectory,
                    withIntermediateDirectories: true
                )
            }
            targetApp = baseDirectory.appendingPathComponent(sourceApp.lastPathComponent)
        }

        let parentDirectory = targetApp.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parentDirectory.path) else {
            try? detach(mountPoint)
            _ = NSWorkspace.shared.open(dmgURL)
            throw UpdateError.noWritePermission(parentDirectory.path)
        }

        let pid = ProcessInfo.processInfo.processIdentifier
        let scriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("trigin6quote-update-\(UUID().uuidString).sh")

        // 脚本会等待本进程退出，再替换应用、清除隔离属性并重新打开
        let script = """
        #!/bin/sh
        while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done
        /bin/rm -rf \(shellQuote(targetApp.path))
        /usr/bin/ditto \(shellQuote(sourceApp.path)) \(shellQuote(targetApp.path))
        /usr/bin/xattr -dr com.apple.quarantine \(shellQuote(targetApp.path)) 2>/dev/null || true
        /usr/bin/hdiutil detach \(shellQuote(mountPoint.path)) -quiet 2>/dev/null || true
        /bin/rm -f \(shellQuote(dmgURL.path))
        /usr/bin/open \(shellQuote(targetApp.path))
        /bin/rm -f \(shellQuote(scriptURL.path))
        """

        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: scriptURL.path
        )

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [scriptURL.path]
        try process.run()

        // 留出脚本启动时间后退出应用，由脚本完成替换与重启
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            NSApp.terminate(nil)
        }
    }

    // MARK: - 弹窗调度

    private func presentPrompt() {
        NSApp.activate()

        // 首次启动欢迎页占用 sheet 时，稍后重试，避免两个 sheet 冲突
        if let main = NSApp.windows.first(where: { $0.title == AppInfo.appName }),
           main.attachedSheet != nil {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                self.presentPrompt()
            }
            return
        }

        if let main = NSApp.windows.first(where: { $0.title == AppInfo.appName }) {
            main.makeKeyAndOrderFront(nil)
            showPrompt = true
        } else {
            WindowOpener.shared?.openMain?()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                self.showPrompt = true
            }
        }
    }

    // MARK: - DMG 挂载 / 卸载

    private func attach(_ dmgURL: URL) throws -> URL {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["attach", "-plist", "-nobrowse", "-noverify", "-noautoopen", "-readonly", dmgURL.path]
        let pipe = Pipe()
        process.standardOutput = pipe
        // stderr 单独丢弃，避免警告文本混入 plist 输出导致解析失败
        process.standardError = FileHandle.nullDevice
        try process.run()
        // 先读到 EOF，避免输出较大时子进程写满管道造成死锁
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw UpdateError.mountFailed
        }

        guard let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let entities = plist["system-entities"] as? [[String: Any]],
              let mountPath = entities.compactMap({ $0["mount-point"] as? String }).first else {
            throw UpdateError.mountFailed
        }
        return URL(fileURLWithPath: mountPath)
    }

    private func detach(_ mountPoint: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["detach", mountPoint.path, "-quiet"]
        try process.run()
        process.waitUntilExit()
    }

    private func findApp(in directory: URL) -> URL? {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )) ?? []
        return contents.first { $0.pathExtension.lowercased() == "app" }
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    // MARK: - 版本比较

    /// 去掉前缀 v / V，得到纯版本号
    nonisolated static func normalizedVersion(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while let first = value.first, first == "v" || first == "V" {
            value.removeFirst()
        }
        return value
    }

    /// 按数字段比较，1.10.0 > 1.9.9
    nonisolated static func isVersion(_ lhs: String, newerThan rhs: String) -> Bool {
        let left = numericComponents(lhs)
        let right = numericComponents(rhs)
        let count = max(left.count, right.count)
        for index in 0..<count {
            let a = index < left.count ? left[index] : 0
            let b = index < right.count ? right[index] : 0
            if a != b { return a > b }
        }
        return false
    }

    private nonisolated static func numericComponents(_ version: String) -> [Int] {
        let core = version.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: true).first.map(String.init) ?? version
        return core.split(separator: ".").map { part in
            Int(String(part.prefix { $0.isNumber })) ?? 0
        }
    }

    /// 优先选择名称匹配的 .dmg 资源
    private nonisolated static func pickAsset(from assets: [GitHubRelease.Asset]) -> GitHubRelease.Asset? {
        let dmgs = assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        return dmgs.first { $0.name.lowercased().contains("trigin6quote") } ?? dmgs.first
    }
}

// MARK: - GitHub API 数据模型

private struct GitHubRelease: Decodable {
    let tagName: String
    let body: String?
    let htmlURL: String
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case body
        case htmlURL = "html_url"
        case assets
    }

    struct Asset: Decodable {
        let name: String
        let browserDownloadURL: String
        let size: Int64

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
            case size
        }
    }
}

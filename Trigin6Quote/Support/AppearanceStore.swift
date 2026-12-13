import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// 背景主题 — 默认「宣纸米黄」，首次启动无需任何设置。
/// ©️Trigin · v2.3.0
enum BackgroundTheme: String, CaseIterable, Identifiable {
    case parchment
    case porcelain
    case sage
    case ocean
    case dusk
    case custom
    case image

    var id: String { rawValue }

    var title: String {
        switch self {
        case .parchment: return "宣纸"
        case .porcelain: return "雾白"
        case .sage: return "青野"
        case .ocean: return "海岚"
        case .dusk: return "暮紫"
        case .custom: return "自定义"
        case .image: return "图片"
        }
    }

    /// 设置页色板预览
    var previewColors: [Color] {
        switch self {
        case .parchment:
            return [Color(hex: "#F5EFE4"), Color(hex: "#E8DCC9")]
        case .porcelain:
            return [Color(hex: "#F7F7F8"), Color(hex: "#ECECEF")]
        case .sage:
            return [Color(hex: "#EDF2EC"), Color(hex: "#D8E2D7")]
        case .ocean:
            return [Color(hex: "#EAF1F4"), Color(hex: "#D5E2EA")]
        case .dusk:
            return [Color(hex: "#F0EDF4"), Color(hex: "#DED6E7")]
        case .custom:
            return [Color(hex: "#E7D7BC"), Color(hex: "#C9B18A")]
        case .image:
            return [Color(hex: "#B9C6BC"), Color(hex: "#6E7D72")]
        }
    }
}

/// 外观偏好存储。AppTheme 直接读取 UserDefaults，保证所有静态配色函数可用；
/// 所有背景视图通过本对象监听变化。©️Trigin
@MainActor
final class AppearanceStore: ObservableObject {
    static let shared = AppearanceStore()

    enum Keys {
        static let theme = "backgroundTheme"
        static let customHex = "customBackgroundHex"
        static let imageFilename = "backgroundImageFilename"
    }

    @Published var theme: BackgroundTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }

    @Published var customColor: Color {
        didSet {
            defaults.set(customColor.hexString, forKey: Keys.customHex)
        }
    }

    @Published private(set) var imageFilename: String? {
        didSet { defaults.set(imageFilename, forKey: Keys.imageFilename) }
    }

    @Published var errorMessage: String?

    private let defaults = UserDefaults.standard
    private let imageDirectoryName = "Backgrounds"

    private init() {
        let raw = defaults.string(forKey: Keys.theme) ?? BackgroundTheme.parchment.rawValue
        theme = BackgroundTheme(rawValue: raw) ?? .parchment

        let hex = defaults.string(forKey: Keys.customHex) ?? "#D8C3A0"
        customColor = Color(hex: hex)

        imageFilename = defaults.string(forKey: Keys.imageFilename)
    }

    // MARK: - 图片背景

    var backgroundImage: NSImage? {
        guard let url = imageURL else { return nil }
        return NSImage(contentsOf: url)
    }

    private var imageURL: URL? {
        guard let imageFilename else { return nil }
        return backgroundDirectory.appendingPathComponent(imageFilename)
    }

    private var backgroundDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let directory = base
            .appendingPathComponent("Trigin6Quote", isDirectory: true)
            .appendingPathComponent(imageDirectoryName, isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// 选择本地图片并复制到 Application Support，避免原图移动后背景失效。
    /// - Returns: 是否成功导入；取消或失败时不会改变当前背景主题。
    @discardableResult
    func chooseImage() -> Bool {
        let panel = NSOpenPanel()
        panel.title = "选择背景图片"
        panel.message = "建议选择清晰度较高的横版图片"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.image]

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return false }

        let didStartAccessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        guard let selectedImage = NSImage(contentsOf: sourceURL), selectedImage.size.width > 0 else {
            errorMessage = "所选文件不是有效图片，请换一张重试。"
            return false
        }

        do {
            let directory = backgroundDirectory
            let filename = "background-\(UUID().uuidString).\(sourceURL.pathExtension.isEmpty ? "jpg" : sourceURL.pathExtension)"
            let destination = directory.appendingPathComponent(filename)
            try FileManager.default.copyItem(at: sourceURL, to: destination)

            if let oldURL = imageURL {
                try? FileManager.default.removeItem(at: oldURL)
            }
            imageFilename = filename
            theme = .image
            errorMessage = nil
            return true
        } catch {
            errorMessage = "背景图片导入失败：\(error.localizedDescription)"
            return false
        }
    }

    func removeImage() {
        if let url = imageURL {
            try? FileManager.default.removeItem(at: url)
        }
        imageFilename = nil
        if theme == .image {
            theme = .parchment
        }
    }

    func resetToDefault() {
        theme = .parchment
        customColor = Color(hex: "#D8C3A0")
        removeImage()
    }
}

// MARK: - 十六进制颜色

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let r: Double
        let g: Double
        let b: Double
        let a: Double
        switch cleaned.count {
        case 3:
            r = Double((value >> 8) & 0xF) / 15
            g = Double((value >> 4) & 0xF) / 15
            b = Double(value & 0xF) / 15
            a = 1
        case 8:
            // CSS 约定：#RRGGBBAA
            r = Double((value >> 24) & 0xFF) / 255
            g = Double((value >> 16) & 0xFF) / 255
            b = Double((value >> 8) & 0xFF) / 255
            a = Double(value & 0xFF) / 255
        default:
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
            a = 1
        }
        self.init(red: r, green: g, blue: b, opacity: a)
    }

    /// 转为 #RRGGBB，供 UserDefaults 持久化
    var hexString: String {
        let nsColor = NSColor(self).usingColorSpace(.sRGB) ?? NSColor(red: 0.85, green: 0.76, blue: 0.63, alpha: 1)
        return String(
            format: "#%02X%02X%02X",
            Int((nsColor.redComponent * 255).rounded()),
            Int((nsColor.greenComponent * 255).rounded()),
            Int((nsColor.blueComponent * 255).rounded())
        )
    }
}

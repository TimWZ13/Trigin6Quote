import SwiftUI

/// 自适应主题。默认采用低饱和「宣纸米黄」，并支持用户自定义底色与图片背景。
/// 所有方法直接读取已持久化的偏好；界面通过 AppearanceStore 触发刷新。
/// ©️Trigin · v2.3.0
enum AppTheme {

    // MARK: - 品牌强调色

    static let accent = Color(red: 0.91, green: 0.80, blue: 0.61)
    static let accentDeep = Color(red: 0.80, green: 0.66, blue: 0.43)

    static func accentText(for scheme: ColorScheme) -> Color {
        switch scheme {
        case .light: return Color(red: 0.47, green: 0.34, blue: 0.14)
        default: return Color(red: 0.93, green: 0.83, blue: 0.65)
        }
    }

    // MARK: - 背景

    static func solidBackground(for scheme: ColorScheme) -> Color {
        palette(for: scheme).top
    }

    static func backgroundGradient(for scheme: ColorScheme) -> LinearGradient {
        let colors = palette(for: scheme)
        return LinearGradient(
            colors: [colors.top, colors.bottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// 图片背景上的可读性遮罩颜色
    static func imageScrim(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.white : Color.black
    }

    // MARK: - 卡片与描边

    static func cardBackground(for scheme: ColorScheme) -> Color {
        let isImage = currentTheme == .image
        switch scheme {
        case .light:
            return Color.white.opacity(isImage ? 0.82 : 0.66)
        default:
            return Color(red: 0.16, green: 0.15, blue: 0.14)
                .opacity(isImage ? 0.82 : 0.68)
        }
    }

    static func cardBorder(for scheme: ColorScheme) -> Color {
        switch scheme {
        case .light: return Color.black.opacity(0.08)
        default: return Color.white.opacity(0.10)
        }
    }

    // MARK: - 文字

    static func textPrimary(for scheme: ColorScheme) -> Color {
        switch scheme {
        case .light: return Color(red: 0.12, green: 0.11, blue: 0.10)
        default: return Color(red: 0.97, green: 0.95, blue: 0.92)
        }
    }

    static func textSecondary(for scheme: ColorScheme) -> Color {
        switch scheme {
        case .light: return Color(red: 0.32, green: 0.30, blue: 0.27)
        default: return Color(red: 0.76, green: 0.73, blue: 0.69)
        }
    }

    static func textTertiary(for scheme: ColorScheme) -> Color {
        switch scheme {
        case .light: return Color(red: 0.47, green: 0.44, blue: 0.39)
        default: return Color(red: 0.57, green: 0.54, blue: 0.50)
        }
    }

    // MARK: - 控件底色

    static func buttonBackground(for scheme: ColorScheme, isHovering: Bool) -> Color {
        switch scheme {
        case .light:
            return isHovering ? Color.black.opacity(0.075) : Color.black.opacity(0.035)
        default:
            return isHovering ? Color.white.opacity(0.10) : Color.white.opacity(0.045)
        }
    }

    static func buttonBorder(for scheme: ColorScheme, isHovering: Bool) -> Color {
        switch scheme {
        case .light:
            return isHovering ? Color.black.opacity(0.14) : Color.black.opacity(0.07)
        default:
            return isHovering ? Color.white.opacity(0.18) : Color.white.opacity(0.08)
        }
    }

    // MARK: - 圆角与间距

    static let cornerRadius: CGFloat = 12
    static let cardCornerRadius: CGFloat = 28
}

// MARK: - 背景视图

/// 统一背景：图片模式使用本地图片 + 柔和遮罩，其余模式使用双色渐变。
/// ©️Trigin · v2.3.0
struct AppBackgroundView: View {
    @ObservedObject private var appearance = AppearanceStore.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if appearance.theme == .image, let image = appearance.backgroundImage {
            GeometryReader { proxy in
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [
                                AppTheme.imageScrim(for: colorScheme).opacity(colorScheme == .light ? 0.50 : 0.42),
                                AppTheme.imageScrim(for: colorScheme).opacity(colorScheme == .light ? 0.68 : 0.62)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            }
            .ignoresSafeArea()
        } else {
            AppTheme.backgroundGradient(for: colorScheme)
                .ignoresSafeArea()
        }
    }
}

// MARK: - 配色计算

private extension AppTheme {
    struct RGB {
        let r: Double
        let g: Double
        let b: Double

        var color: Color { Color(red: r, green: g, blue: b) }

        func mixed(with other: RGB, amount: Double) -> RGB {
            let t = min(max(amount, 0), 1)
            return RGB(
                r: r * (1 - t) + other.r * t,
                g: g * (1 - t) + other.g * t,
                b: b * (1 - t) + other.b * t
            )
        }
    }

    struct Palette {
        let top: Color
        let bottom: Color
    }

    static var currentTheme: BackgroundTheme {
        let raw = UserDefaults.standard.string(forKey: AppearanceStore.Keys.theme)
            ?? BackgroundTheme.parchment.rawValue
        return BackgroundTheme(rawValue: raw) ?? .parchment
    }

    static func palette(for scheme: ColorScheme) -> Palette {
        let theme = currentTheme

        if theme == .custom {
            let hex = UserDefaults.standard.string(forKey: AppearanceStore.Keys.customHex) ?? "#D8C3A0"
            let base = rgb(hex)
            switch scheme {
            case .light:
                return Palette(
                    top: base.mixed(with: rgb("#FFFFFF"), amount: 0.60).color,
                    bottom: base.mixed(with: rgb("#FFFFFF"), amount: 0.34).color
                )
            default:
                return Palette(
                    top: base.mixed(with: rgb("#000000"), amount: 0.84).color,
                    bottom: base.mixed(with: rgb("#000000"), amount: 0.72).color
                )
            }
        }

        let colors: (String, String)
        switch theme {
        case .parchment, .image:
            colors = scheme == .light ? ("#F7F1E7", "#EADFCF") : ("#171411", "#241D17")
        case .porcelain:
            colors = scheme == .light ? ("#F8F8F9", "#EAEAED") : ("#111214", "#1B1D21")
        case .sage:
            colors = scheme == .light ? ("#F1F5EF", "#DCE6DA") : ("#111713", "#1C261F")
        case .ocean:
            colors = scheme == .light ? ("#EEF4F7", "#D9E5EB") : ("#10161A", "#1A252C")
        case .dusk:
            colors = scheme == .light ? ("#F3EFF6", "#E3DCE9") : ("#16121A", "#231B29")
        case .custom:
            colors = ("#F7F1E7", "#EADFCF")
        }

        return Palette(top: rgb(colors.0).color, bottom: rgb(colors.1).color)
    }

    static func rgb(_ hex: String) -> RGB {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        return RGB(
            r: Double((value >> 16) & 0xFF) / 255,
            g: Double((value >> 8) & 0xFF) / 255,
            b: Double(value & 0xFF) / 255
        )
    }
}

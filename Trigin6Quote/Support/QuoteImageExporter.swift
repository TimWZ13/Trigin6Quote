import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// 将语录渲染为适合分享的图片，并复制到剪贴板 / 保存为 PNG。
/// 使用固定逻辑尺寸绘制，避免依赖窗口当前外观。©️Trigin · v2.3.0
enum QuoteImageSaveResult {
    case saved
    case cancelled
    case failed
}

@MainActor
enum QuoteImageExporter {

    @discardableResult
    static func copyToPasteboard(_ quote: Quote, fontSize: CGFloat) -> Bool {
        guard let image = render(quote, fontSize: fontSize) else { return false }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.writeObjects([image])
    }

    static func saveWithPanel(_ quote: Quote, fontSize: CGFloat) -> QuoteImageSaveResult {
        guard let image = render(quote, fontSize: fontSize),
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            return .failed
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let safeAuthor = quote.author
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = "语录-\(safeAuthor)-\(Int(Date().timeIntervalSince1970)).png"
        panel.title = "保存语录图片"
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }

        do {
            try png.write(to: url, options: .atomic)
            return .saved
        } catch {
            return .failed
        }
    }

    // MARK: - 绘制

    private static func render(_ quote: Quote, fontSize: CGFloat) -> NSImage? {
        let size = NSSize(width: 1200, height: 1500)
        let image = NSImage(size: size)
        image.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            image.unlockFocus()
            return nil
        }

        let rect = NSRect(origin: .zero, size: size)

        // 纸张底色与细腻光晕
        NSColor(red: 0.965, green: 0.937, blue: 0.886, alpha: 1).setFill()
        context.fill(rect)

        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [
                NSColor(red: 0.99, green: 0.97, blue: 0.93, alpha: 1).cgColor,
                NSColor(red: 0.90, green: 0.84, blue: 0.74, alpha: 1).cgColor
            ] as CFArray,
            locations: [0, 1]
        ) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: size.height),
                end: CGPoint(x: size.width, y: 0),
                options: []
            )
        }

        // 外框
        let border = NSBezierPath(roundedRect: rect.insetBy(dx: 54, dy: 54), xRadius: 28, yRadius: 28)
        NSColor(red: 0.55, green: 0.42, blue: 0.22, alpha: 0.20).setStroke()
        border.lineWidth = 2
        border.stroke()

        drawText(
            "TRIGIN6QUOTE  ·  DAILY SIX",
            in: NSRect(x: 120, y: 1320, width: 960, height: 34),
            font: .systemFont(ofSize: 22, weight: .medium),
            color: NSColor(red: 0.55, green: 0.45, blue: 0.30, alpha: 1),
            alignment: .center,
            lineSpacing: 4
        )

        drawText(
            "“",
            in: NSRect(x: 120, y: 1190, width: 960, height: 100),
            font: .systemFont(ofSize: 110, weight: .light),
            color: NSColor(red: 0.72, green: 0.58, blue: 0.36, alpha: 0.55),
            alignment: .center,
            lineSpacing: 0
        )

        let scale: CGFloat = fontSize <= 22 ? 0.82 : (fontSize >= 34 ? 1.08 : 0.95)
        var quoteSize = 54 * scale
        var quoteFont = NSFont(name: "Songti SC Semibold", size: quoteSize)
            ?? .systemFont(ofSize: quoteSize, weight: .medium)
        var quoteHeight = height(for: quote.text, width: 880, font: quoteFont, lineSpacing: 18)

        let hasTranslation = !(quote.translation ?? "").isEmpty
        var translationSize: CGFloat = 27
        var translationFont = NSFont(name: "Georgia-Italic", size: translationSize)
            ?? NSFontManager.shared.convert(
                .systemFont(ofSize: translationSize), toHaveTrait: .italicFontMask
            )
        var translationHeight: CGFloat = 0
        if let translation = quote.translation, hasTranslation {
            translationHeight = height(for: translation, width: 820, font: translationFont, lineSpacing: 8)
        }

        // 长语录自动缩小字号，保证作者与分类始终在画布内
        let heightLimit: CGFloat = hasTranslation ? 690 : 760
        while quoteHeight + translationHeight > heightLimit, quoteSize > 28 {
            quoteSize -= 2
            quoteFont = NSFont(name: "Songti SC Semibold", size: quoteSize)
                ?? .systemFont(ofSize: quoteSize, weight: .medium)
            quoteHeight = height(for: quote.text, width: 880, font: quoteFont, lineSpacing: 18)

            if translationSize > 20 {
                translationSize -= 1
                translationFont = NSFont(name: "Georgia-Italic", size: translationSize)
                    ?? NSFontManager.shared.convert(
                        .systemFont(ofSize: translationSize), toHaveTrait: .italicFontMask
                    )
                if let translation = quote.translation {
                    translationHeight = height(for: translation, width: 820, font: translationFont, lineSpacing: 8)
                }
            }
        }

        let quoteTop: CGFloat = 1120
        drawText(
            quote.text,
            in: NSRect(x: 160, y: quoteTop - quoteHeight, width: 880, height: quoteHeight + 12),
            font: quoteFont,
            color: NSColor(red: 0.13, green: 0.11, blue: 0.09, alpha: 1),
            alignment: .center,
            lineSpacing: 18
        )

        var authorY = quoteTop - quoteHeight - 90

        if let translation = quote.translation, !translation.isEmpty {
            drawText(
                translation,
                in: NSRect(x: 190, y: authorY - translationHeight, width: 820, height: translationHeight + 12),
                font: translationFont,
                color: NSColor(red: 0.38, green: 0.34, blue: 0.29, alpha: 0.88),
                alignment: .center,
                lineSpacing: 8
            )
            authorY -= translationHeight + 70
        }

        // 分隔线与作者
        NSColor(red: 0.62, green: 0.49, blue: 0.29, alpha: 0.45).setFill()
        context.fill(CGRect(x: 570, y: authorY + 24, width: 60, height: 2))

        drawText(
            "—— \(quote.author)",
            in: NSRect(x: 160, y: authorY - 26, width: 880, height: 44),
            font: .systemFont(ofSize: 30, weight: .medium),
            color: NSColor(red: 0.47, green: 0.34, blue: 0.14, alpha: 1),
            alignment: .center,
            lineSpacing: 0
        )

        drawText(
            QuoteData.normalizedCategory(for: quote),
            in: NSRect(x: 160, y: 142, width: 880, height: 30),
            font: .systemFont(ofSize: 20, weight: .regular),
            color: NSColor(red: 0.50, green: 0.45, blue: 0.38, alpha: 1),
            alignment: .center,
            lineSpacing: 0
        )

        image.unlockFocus()
        return image
    }

    // MARK: - 文本工具

    private static func paragraphStyle(alignment: NSTextAlignment, lineSpacing: CGFloat) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineSpacing = lineSpacing
        return style
    }

    private static func attributes(font: NSFont, color: NSColor, alignment: NSTextAlignment, lineSpacing: CGFloat) -> [NSAttributedString.Key: Any] {
        [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraphStyle(alignment: alignment, lineSpacing: lineSpacing)
        ]
    }

    private static func height(for text: String, width: CGFloat, font: NSFont, lineSpacing: CGFloat) -> CGFloat {
        let attr = NSAttributedString(
            string: text,
            attributes: attributes(font: font, color: .black, alignment: .center, lineSpacing: lineSpacing)
        )
        let size = attr.boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        ).size
        return ceil(size.height)
    }

    private static func drawText(
        _ text: String,
        in rect: NSRect,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment,
        lineSpacing: CGFloat
    ) {
        NSAttributedString(
            string: text,
            attributes: attributes(font: font, color: color, alignment: alignment, lineSpacing: lineSpacing)
        ).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    }
}

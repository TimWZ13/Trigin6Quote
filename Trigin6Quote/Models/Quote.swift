import Foundation

struct Quote: Identifiable, Codable, Hashable {
    let id: UUID
    let text: String
    let author: String
    let category: String
    /// 英文原文（可选）。为空表示当前 text 已是唯一语言版本。
    var translation: String? = nil

    /// 跨启动稳定的业务标识。
    /// 内置 Quote 的 UUID 会在每次启动重新生成，不能用于判断收藏；
    /// 语录库本身按正文去重，因此使用清理首尾空白后的正文作为稳定键。
    /// ©️Trigin · v2.3.1.10
    var stableKey: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init(id: UUID = UUID(), text: String, author: String, category: String, translation: String? = nil) {
        self.id = id
        self.text = text
        self.author = author
        self.category = category
        self.translation = translation
    }
}

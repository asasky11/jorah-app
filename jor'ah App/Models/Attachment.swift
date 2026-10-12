import Foundation

/// مرفق طبي مربوط بموعد أو دواء: صورة أشعة، تقرير PDF، تذكرة موعد…
struct Attachment: Identifiable, Equatable, Codable {
    enum Kind: String, Codable, Equatable {
        case image
        case pdf

        var symbolName: String {
            switch self {
            case .image: "photo.fill"
            case .pdf: "doc.richtext.fill"
            }
        }

        var title: String {
            switch self {
            case .image: "صورة"
            case .pdf: "ملف PDF"
            }
        }
    }

    let id: UUID
    var kind: Kind
    var title: String
    var data: Data
    var createdAt: Date

    init(id: UUID = UUID(), kind: Kind, title: String, data: Data, createdAt: Date = .now) {
        self.id = id
        self.kind = kind
        self.title = title
        self.data = data
        self.createdAt = createdAt
    }
}

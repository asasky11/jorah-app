import Foundation

/// المخزن المحلي لجدول التذكيرات وبطاقات الأدوية ومرفقاتها على قرص الجهاز.
///
/// البيانات الوصفية (العناصر، الأدوية، وصف المرفقات) تُكتب في ملف JSON واحد بشكل ذرّي داخل
/// مجلد Application Support، بينما يُحفظ محتوى كل مرفق (صورة أو PDF) في ملف مستقل باسم معرّفه،
/// فلا يُعاد ترميز الميغابايتات مع كل تغيير صغير، وتبقى المرفقات بعد إعادة التشغيل.
final class ReminderStore {
    /// ما يُقرأ من القرص عند الإقلاع أو يُكتب إليه عند التغيير.
    struct Contents {
        var items: [ReminderItem]
        var medications: [MedicationInfo]
        /// وقت آخر تغيير محلي، لمقارنة حداثة البيانات مع لقطة السحاب.
        var updatedAt: Date
    }

    static let `default` = ReminderStore(directory: defaultDirectory)

    private let directory: URL
    private let queue = DispatchQueue(label: "jorah.reminder-store", qos: .utility)

    init(directory: URL) {
        self.directory = directory
    }

    private var snapshotURL: URL { directory.appendingPathComponent("reminders.json") }
    private var attachmentsDirectory: URL { directory.appendingPathComponent("Attachments", isDirectory: true) }

    /// مجلد خاص بالتطبيق داخل Application Support (يُنسخ احتياطياً مع الجهاز ولا يحذفه النظام كالمؤقتات).
    private static var defaultDirectory: URL {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Jorah", isDirectory: true)
    }

    // MARK: - القراءة

    /// يقرأ البيانات المحفوظة ومرفقاتها؛ يعيد لا شيء عند أول تشغيل أو إن تعذرت القراءة.
    func load() -> Contents? {
        let corruptURL = directory.appendingPathComponent("reminders.corrupt.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970

        var file: SnapshotFile?
        if let data = try? Data(contentsOf: snapshotURL) {
            file = try? decoder.decode(SnapshotFile.self, from: data)
            if file == nil {
                // لا نكتب فوق ملف تالف بصمت؛ نحتفظ به جانباً ليُسترجع تلقائياً عندما يفهمه إصدار لاحق.
                try? FileManager.default.removeItem(at: corruptURL)
                try? FileManager.default.moveItem(at: snapshotURL, to: corruptURL)
            }
        }

        // استرجاع تلقائي: ملف سابق تعذّرت قراءته بإصدار أقدم (مثل حقول جديدة غير اختيارية) يُقرأ الآن
        // بفك الترميز المتسامح، ويُعتمد إن كان الملف الحالي مفقوداً أو فارغاً أو أقدم منه.
        if let corruptData = try? Data(contentsOf: corruptURL), let recovered = try? decoder.decode(SnapshotFile.self, from: corruptData) {
            let currentIsEmpty = file.map { $0.items.isEmpty && $0.medications.isEmpty } ?? true
            if currentIsEmpty || recovered.updatedAt > (file?.updatedAt ?? .distantPast) {
                file = recovered
            }
            try? FileManager.default.removeItem(at: corruptURL)
        }

        guard let file else { return nil }

        let items = file.items.map { stored -> ReminderItem in
            var item = stored.item
            // المرفق الذي فُقد ملفه يُستبعد بدل أن يظهر فارغاً.
            item.attachments = stored.attachments.compactMap { record in
                guard let payload = try? Data(contentsOf: attachmentURL(for: record.id)) else { return nil }
                return Attachment(id: record.id, kind: record.kind, title: record.title, data: payload, createdAt: record.createdAt)
            }
            return item
        }
        return Contents(items: items, medications: file.medications, updatedAt: file.updatedAt)
    }

    // MARK: - الكتابة

    /// يحفظ في الخلفية دون انتظار (الاستخدام المعتاد بعد كل تغيير).
    func save(_ contents: Contents) {
        guard let job = makeWriteJob(for: contents) else { return }
        queue.async { job.run() }
    }

    /// يحفظ وينتظر اكتمال الكتابة (عند الانتقال إلى الخلفية حتى لا يُقتل التطبيق قبل الحفظ).
    func saveAndWait(_ contents: Contents) {
        guard let job = makeWriteJob(for: contents) else { return }
        queue.sync { job.run() }
    }

    /// يرمّز البيانات الوصفية على الخيط الرئيسي (صغيرة الحجم) ويجمع محتوى المرفقات لكتابته في الخلفية.
    private func makeWriteJob(for contents: Contents) -> WriteJob? {
        let file = SnapshotFile(
            schemaVersion: 1,
            updatedAt: contents.updatedAt,
            items: contents.items.map { item in
                StoredItem(
                    item: item,
                    attachments: item.attachments.map {
                        AttachmentRecord(id: $0.id, kind: $0.kind, title: $0.title, createdAt: $0.createdAt)
                    }
                )
            },
            medications: contents.medications
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let json = try? encoder.encode(file) else { return nil }

        var payloads: [UUID: Data] = [:]
        for item in contents.items {
            for attachment in item.attachments {
                payloads[attachment.id] = attachment.data
            }
        }
        return WriteJob(
            directory: directory,
            snapshotURL: snapshotURL,
            attachmentsDirectory: attachmentsDirectory,
            json: json,
            attachments: payloads
        )
    }

    private func attachmentURL(for id: UUID) -> URL {
        attachmentsDirectory.appendingPathComponent(id.uuidString).appendingPathExtension("bin")
    }
}

// MARK: - الكتابة على القرص خارج الخيط الرئيسي

/// حزمة قيم جاهزة للكتابة؛ تُنفَّذ على طابور المخزن ولا تلمس أي حالة مشتركة.
private nonisolated struct WriteJob: Sendable {
    let directory: URL
    let snapshotURL: URL
    let attachmentsDirectory: URL
    let json: Data
    let attachments: [UUID: Data]

    /// الترتيب مهم لسلامة البيانات عند الانقطاع: المرفقات أولاً، ثم الفهرس، ثم تنظيف الملفات اليتيمة.
    func run() {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)

        for (id, data) in attachments {
            let url = attachmentsDirectory.appendingPathComponent(id.uuidString).appendingPathExtension("bin")
            guard !fileManager.fileExists(atPath: url.path) else { continue }
            try? data.write(to: url, options: .atomic)
        }

        try? json.write(to: snapshotURL, options: .atomic)

        let keep = Set(attachments.keys.map { "\($0.uuidString).bin" })
        let existing = (try? fileManager.contentsOfDirectory(at: attachmentsDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in existing where !keep.contains(url.lastPathComponent) {
            try? fileManager.removeItem(at: url)
        }
    }
}

// MARK: - صيغة الملف

/// محتوى `reminders.json`؛ فك الترميز متسامح مع الحقول الناقصة لتبقى الملفات القديمة قابلة للقراءة.
private struct SnapshotFile: Codable {
    var schemaVersion: Int
    var updatedAt: Date
    var items: [StoredItem]
    var medications: [MedicationInfo]

    init(schemaVersion: Int, updatedAt: Date, items: [StoredItem], medications: [MedicationInfo]) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.items = items
        self.medications = medications
    }

    private enum CodingKeys: String, CodingKey { case schemaVersion, updatedAt, items, medications }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
        items = try container.decodeIfPresent([StoredItem].self, forKey: .items) ?? []
        medications = try container.decodeIfPresent([MedicationInfo].self, forKey: .medications) ?? []
    }
}

/// عنصر تذكير مع وصف مرفقاته؛ محتوى المرفقات في ملفات مستقلة.
private struct StoredItem: Codable {
    var item: ReminderItem
    var attachments: [AttachmentRecord]

    init(item: ReminderItem, attachments: [AttachmentRecord]) {
        self.item = item
        self.attachments = attachments
    }

    private enum CodingKeys: String, CodingKey { case item, attachments }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        item = try container.decode(ReminderItem.self, forKey: .item)
        attachments = try container.decodeIfPresent([AttachmentRecord].self, forKey: .attachments) ?? []
    }
}

/// وصف مرفق واحد دون محتواه.
private struct AttachmentRecord: Codable {
    var id: UUID
    var kind: Attachment.Kind
    var title: String
    var createdAt: Date
}

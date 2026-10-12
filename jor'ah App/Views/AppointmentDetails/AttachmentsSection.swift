import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// قسم المرفقات الطبية: شبكة مصغّرات للصور وملفات PDF، وزر إضافة يفتح نافذة اختيار المصدر.
struct AttachmentsSection: View {
    let attachments: [Attachment]
    let onAdd: (Attachment) -> Void
    let onRemove: (Attachment.ID) -> Void
    let onPreview: (Attachment) -> Void

    @State private var isChoosingSource = false
    @State private var isPhotoPickerPresented = false
    @State private var isFileImporterPresented = false
    @State private var isScannerPresented = false
    @State private var photoSelection: PhotosPickerItem?

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "paperclip")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(width: 28, height: 28)
                    .background(JorahColor.tint.opacity(0.14), in: Circle())
                Text("المرفقات الطبية")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                if !attachments.isEmpty {
                    Text("\(attachments.count)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.tint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(JorahColor.tint.opacity(0.14), in: Capsule())
                }
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(attachments) { attachment in
                    AttachmentTile(attachment: attachment)
                        .onTapGesture { onPreview(attachment) }
                        .contextMenu {
                            Button("حذف المرفق", systemImage: "trash", role: .destructive) {
                                onRemove(attachment.id)
                            }
                        }
                }
                AddAttachmentTile { isChoosingSource = true }
            }

            Text(attachments.isEmpty
                 ? "أضف تذكرة الموعد أو التحويل الطبي أو صور الأشعة والتحاليل."
                 : "اضغط على المرفق لمعاينته، أو اضغط مطولاً لحذفه.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
        .centeredModal(isPresented: $isChoosingSource) {
            AttachmentSourceWindow(
                onCamera: {
                    isChoosingSource = false
                    isScannerPresented = true
                },
                onPhotos: {
                    isChoosingSource = false
                    isPhotoPickerPresented = true
                },
                onFiles: {
                    isChoosingSource = false
                    isFileImporterPresented = true
                },
                onDismiss: { isChoosingSource = false }
            )
        }
        .photosPicker(isPresented: $isPhotoPickerPresented, selection: $photoSelection, matching: .images)
        .onChange(of: photoSelection) {
            guard let photoSelection else { return }
            Task {
                if let data = await ProfileImageLoader.thumbnailData(from: photoSelection, maxSize: 1600) {
                    onAdd(Attachment(kind: .image, title: "صورة \(attachments.count + 1)", data: data))
                }
                self.photoSelection = nil
            }
        }
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.pdf, .image],
            allowsMultipleSelection: false
        ) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            importFile(at: url)
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $isScannerPresented) {
            DocumentScannerView { pages in
                for (index, data) in pages.enumerated() {
                    onAdd(Attachment(kind: .image, title: "مسح ضوئي \(attachments.count + index + 1)", data: data))
                }
            }
            .ignoresSafeArea()
        }
        #endif
    }

    /// يقرأ ملفاً من تطبيق الملفات ضمن صلاحيات الوصول الآمنة.
    private func importFile(at url: URL) {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        let kind: Attachment.Kind = url.pathExtension.lowercased() == "pdf" ? .pdf : .image
        onAdd(Attachment(kind: kind, title: url.deletingPathExtension().lastPathComponent, data: data))
    }
}

/// مصغّرة مرفق واحد: صورة أو أيقونة PDF مع العنوان.
private struct AttachmentTile: View {
    let attachment: Attachment

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                if attachment.kind == .image, let image = PlatformImage.make(from: attachment.data) {
                    image
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: attachment.kind.symbolName)
                        .font(.title)
                        .foregroundStyle(JorahColor.alert)
                }
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(attachment.title)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(attachment.kind.title): \(attachment.title)")
        .accessibilityAddTraits(.isButton)
    }
}

/// بلاطة «+» بإطار متقطع لإضافة مرفق جديد.
private struct AddAttachmentTile: View {
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(JorahColor.tint.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    .frame(height: 80)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(JorahColor.tint)
                    )
                Text("إضافة")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.tint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("إضافة مرفق")
    }
}

/// نافذة مركزية لاختيار مصدر المرفق: الكاميرا والمسح الضوئي، مكتبة الصور، أو الملفات.
private struct AttachmentSourceWindow: View {
    let onCamera: () -> Void
    let onPhotos: () -> Void
    let onFiles: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "إضافة مرفق", onCancel: onDismiss)

            VStack(spacing: 10) {
                #if os(iOS)
                if DocumentScannerView.isSupported {
                    SourceRow(symbolName: "doc.viewfinder", title: "الكاميرا والمسح الضوئي", subtitle: "صوّر الروشتة أو التقرير مباشرة", tint: JorahColor.success, action: onCamera)
                }
                #endif
                SourceRow(symbolName: "photo.on.rectangle", title: "مكتبة الصور", subtitle: "صور الأشعة والتحاليل المحفوظة", tint: JorahColor.appointment, action: onPhotos)
                SourceRow(symbolName: "folder", title: "الملفات", subtitle: "ملفات PDF والمستندات", tint: JorahColor.warning, action: onFiles)
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

private struct SourceRow: View {
    let symbolName: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(tint, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.left")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

/// نافذة معاينة المرفق في وسط الشاشة، مع زر حذف.
struct AttachmentPreviewWindow: View {
    let attachment: Attachment
    let onDelete: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: LocalizedStringKey(attachment.title), onCancel: onDismiss)

            Group {
                if attachment.kind == .image, let image = PlatformImage.make(from: attachment.data) {
                    image
                        .resizable()
                        .scaledToFit()
                } else {
                    PDFKitView(data: attachment.data)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 420)
            .clipShape(RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
            .padding(.horizontal, JorahMetrics.screenMargin)

            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("حذف المرفق", systemImage: "trash")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.alert)
                    .frame(maxWidth: .infinity)
                    .frame(height: JorahMetrics.minTouchTarget)
            }
            .buttonStyle(.pressable)
            .padding(JorahMetrics.screenMargin)
        }
    }
}

import SwiftUI

#if os(iOS)
import VisionKit

/// ماسح المستندات الضوئي (VisionKit): يعيد صفحات المسح كبيانات JPEG.
struct DocumentScannerView: UIViewControllerRepresentable {
    let onFinish: ([Data]) -> Void

    @Environment(\.dismiss) private var dismiss

    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish, dismiss: { dismiss() })
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([Data]) -> Void
        let dismiss: () -> Void

        init(onFinish: @escaping ([Data]) -> Void, dismiss: @escaping () -> Void) {
            self.onFinish = onFinish
            self.dismiss = dismiss
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let pages = (0..<scan.pageCount).compactMap { scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.8) }
            onFinish(pages)
            dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            dismiss()
        }
    }
}
#endif

// MARK: - عرض PDF

#if canImport(PDFKit)
import PDFKit

#if canImport(UIKit)
/// عارض PDF يعمل داخل SwiftUI على iOS.
struct PDFKitView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.backgroundColor = .clear
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        uiView.document = PDFDocument(data: data)
    }
}
#elseif canImport(AppKit)
/// عارض PDF يعمل داخل SwiftUI على macOS.
struct PDFKitView: NSViewRepresentable {
    let data: Data

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(data: data)
        return view
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        nsView.document = PDFDocument(data: data)
    }
}
#endif
#else
/// بديل عند غياب PDFKit.
struct PDFKitView: View {
    let data: Data
    var body: some View {
        ContentUnavailableView("لا يمكن عرض PDF على هذا النظام", systemImage: "doc.richtext")
    }
}
#endif

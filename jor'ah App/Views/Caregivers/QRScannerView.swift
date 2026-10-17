import SwiftUI
import Vision
import VisionKit

/// ماسح رموز QR لشاشة دعوة شريك الرعاية عبر VisionKit؛ يبلّغ بأول رمز يُقرأ ثم يتوقف.
struct QRScannerView: UIViewControllerRepresentable {
    let onPayload: (String) -> Void
    /// يُستدعى إذا توقف الماسح (مثل رفض إذن الكاميرا) ليعرض الأب رسالة مناسبة.
    var onUnavailable: ((String) -> Void)? = nil

    /// يحدد توفر واجهة VisionKit على الجهاز؛ حالة الإذن والتوفر الحالي تُفحص بعد طلب الإذن.
    static var isSupported: Bool { DataScannerViewController.isSupported }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        guard !scanner.isScanning else { return }
        // يبدأ المسح بعد عرض المعاينة لتفادي فشل بدء الكاميرا قبل جاهزية الواجهة.
        DispatchQueue.main.async {
            do {
                try scanner.startScanning()
            } catch {
                context.coordinator.reportUnavailable(error)
            }
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onPayload: onPayload, onUnavailable: onUnavailable)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let onPayload: (String) -> Void
        private let onUnavailable: ((String) -> Void)?
        private var didReport = false

        init(onPayload: @escaping (String) -> Void, onUnavailable: ((String) -> Void)?) {
            self.onPayload = onPayload
            self.onUnavailable = onUnavailable
        }

        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            let message: String
            switch error {
            case .cameraRestricted: message = "الكاميرا غير متاحة لهذا التطبيق. اسمح لجرعة باستخدام الكاميرا من الإعدادات ← الخصوصية ← الكاميرا."
            case .unsupported: message = "هذا الجهاز لا يدعم مسح الرموز. اكتب الرمز يدوياً."
            @unknown default: message = "تعذّر تشغيل الكاميرا. اكتب الرمز يدوياً."
            }
            onUnavailable?(message)
        }

        func reportUnavailable(_ error: Error) {
            onUnavailable?("تعذّر تشغيل الكاميرا: \(error.localizedDescription). يمكنك إعادة المحاولة أو إدخال الرمز يدوياً.")
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !didReport else { return }
            for item in addedItems {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                    didReport = true
                    dataScanner.stopScanning()
                    onPayload(payload)
                    return
                }
            }
        }
    }
}

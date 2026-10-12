import SwiftUI

#if os(iOS)
import ContactsUI

/// منتقي جهات الاتصال النظامي؛ يعيد الاسم ورقم الجوال (أو البريد) دون طلب صلاحية كاملة.
struct ContactPickerView: UIViewControllerRepresentable {
    let onPick: (_ name: String, _ contact: String) -> Void

    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey, CNContactEmailAddressesKey]
        return picker
    }

    func updateUIViewController(_ uiViewController: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, dismiss: { dismiss() })
    }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (String, String) -> Void
        let dismiss: () -> Void

        init(onPick: @escaping (String, String) -> Void, dismiss: @escaping () -> Void) {
            self.onPick = onPick
            self.dismiss = dismiss
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? contact.givenName
            let value = contact.phoneNumbers.first?.value.stringValue
                ?? (contact.emailAddresses.first?.value as String?)
                ?? ""
            onPick(name, value)
            dismiss()
        }

        func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
            dismiss()
        }
    }
}
#endif

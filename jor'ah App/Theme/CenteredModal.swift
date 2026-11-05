import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// قاعدة التطبيق: كل نافذة تظهر في وسط الشاشة فوق خلفية معتمة، لا من الأسفل.
///
/// يُستخدم بدل `.sheet` و`.confirmationDialog`. يأخذ عنصراً اختيارياً، وعند وجوده
/// تُعرض بطاقة في المنتصف بارتفاع يناسب محتواها، وتتحول إلى قابلة للتمرير إذا لم يكفِ الارتفاع.
struct CenteredModalModifier<Item: Identifiable, ModalContent: View>: ViewModifier {
    @Binding var item: Item?
    @ViewBuilder let modalContent: (Item) -> ModalContent

    func body(content: Content) -> some View {
        content
            .overlay {
                if let item {
                    CenteredModalContainer(onDismiss: { self.item = nil }) {
                        modalContent(item)
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: item?.id)
    }
}

/// الحاوية المرئية للنافذة الوسطية: خلفية معتمة تُغلق النافذة عند النقر، وبطاقة تظهر بتكبير خفيف.
///
/// النافذة تُعرض كطبقة فوق البطاقة التي استدعتها (قد تكون أسفل الشاشة داخل قائمة قابلة للتمرير)، وطبقات
/// overlay لا تتأثر بالهامش الآمن للوحة المفاتيح؛ لذا تراقب الحاوية إطار لوحة المفاتيح وترفع البطاقة بمقدار
/// التداخل حتى يبقى حقل الإدخال وزر الحفظ ظاهرين.
struct CenteredModalContainer<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isCardVisible = false
    /// الحد الأعلى للوحة المفاتيح على الشاشة (إحداثيات عامة)؛ `nil` عندما تكون مخفية.
    @State private var keyboardTop: CGFloat?
    /// أسفل البطاقة قبل أي إزاحة، في الإحداثيات العامة.
    @State private var cardBottom: CGFloat = 0
    @State private var keyboardOffset: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }
                .accessibilityHidden(true)

            content
                .frame(maxWidth: 440)
                .background(JorahColor.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.25), radius: 24, x: 0, y: 12)
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onChange(of: proxy.frame(in: .global).maxY, initial: true) { _, maxY in
                                // الإطار المقاس يشمل الإزاحة الحالية؛ نعيده إلى موضعه الأصلي قبل الحساب.
                                cardBottom = maxY + keyboardOffset
                                updateKeyboardOffset()
                            }
                    }
                )
                .offset(y: -keyboardOffset)
                .scaleEffect(isCardVisible || reduceMotion ? 1 : 0.92)
                .opacity(isCardVisible || reduceMotion ? 1 : 0)
                .accessibilityAddTraits(.isModal)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.35, bounce: 0.2)) {
                isCardVisible = true
            }
        }
        #if canImport(UIKit)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
            guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let screenHeight = UIScreen.main.bounds.height
            // لوحة مفاتيح خارج الشاشة تعني أنها مخفية.
            keyboardTop = frame.minY >= screenHeight ? nil : frame.minY
            updateKeyboardOffset()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardTop = nil
            updateKeyboardOffset()
        }
        #endif
    }

    private func updateKeyboardOffset() {
        let target: CGFloat
        if let keyboardTop, cardBottom > keyboardTop {
            target = cardBottom - keyboardTop + 12
        } else {
            target = 0
        }
        guard abs(target - keyboardOffset) > 0.5 else { return }
        withAnimation(.easeOut(duration: 0.25)) { keyboardOffset = target }
    }
}

/// نسخة تعمل بقيمة منطقية بدل عنصر، للنوافذ التي لا تحتاج بيانات.
struct CenteredModalPresentedModifier<ModalContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let modalContent: () -> ModalContent

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    CenteredModalContainer(onDismiss: { isPresented = false }) {
                        modalContent()
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: isPresented)
    }
}

extension View {
    /// يعرض نافذة في وسط الشاشة عندما يكون `item` غير فارغ.
    func centeredModal<Item: Identifiable, ModalContent: View>(
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> ModalContent
    ) -> some View {
        modifier(CenteredModalModifier(item: item, modalContent: content))
    }

    /// يعرض نافذة في وسط الشاشة عندما تكون `isPresented` صحيحة.
    func centeredModal<ModalContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> ModalContent
    ) -> some View {
        modifier(CenteredModalPresentedModifier(isPresented: isPresented, modalContent: content))
    }
}

/// ترويسة النافذة الوسطية: إلغاء على جهة، العنوان في المنتصف، ومساعدة على الجهة الأخرى.
struct ModalHeader: View {
    let title: LocalizedStringKey
    let onCancel: () -> Void
    var onHelp: (() -> Void)?

    var body: some View {
        HStack {
            IconButton(symbolName: "xmark", label: "إلغاء", tint: JorahColor.textSecondary) {
                onCancel()
            }
            Spacer()
            Text(title)
                .font(.headline)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            if let onHelp {
                IconButton(symbolName: "questionmark.circle", label: "مساعدة", tint: JorahColor.textSecondary) {
                    onHelp()
                }
            } else {
                Color.clear.frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
    }
}

/// محتوى يأخذ ارتفاعه الطبيعي إن اتسعت له الشاشة، وإلا يصبح قابلاً للتمرير.
///
/// نسخة واحدة من المحتوى داخل `ScrollView` دائماً، وارتفاع الحاوية يُقاس من المحتوى نفسه. الاعتماد على
/// `ViewThatFits` كان ينشئ نسختين من المحتوى ويبدّل بينهما كلما تغيّر ارتفاعه (ظهور صف التعرف الذكي بعد
/// ثلاثة أحرف، أو نتيجة البحث بعد التوقف عن الكتابة)، فيضيع تركيز خانة النص وتختفي لوحة المفاتيح.
struct FitOrScroll<Content: View>: View {
    @ViewBuilder let content: () -> Content

    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollView {
            content()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        // الحاوية بارتفاع المحتوى عندما يتسع له المكان، وتتمرر عندما يفوقه؛ دون تبديل الحاوية أو إعادة إنشاء المحتوى.
        .frame(maxHeight: contentHeight ?? .infinity)
    }
}

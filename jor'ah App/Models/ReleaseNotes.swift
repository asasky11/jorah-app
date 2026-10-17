import Foundation

/// بند واحد في «ما الجديد».
struct ReleaseItem: Identifiable, Equatable {
    let id: String
    let symbolName: String
    let title: String
    let detail: String

    init(_ id: String, symbolName: String, title: String, detail: String) {
        self.id = id
        self.symbolName = symbolName
        self.title = title
        self.detail = detail
    }
}

/// ملاحظات إصدار تُعرض مرة واحدة بعد كل تحديث، ويمكن فتحها من الإعدادات.
struct ReleaseNote: Equatable {
    let headline: String
    let items: [ReleaseItem]
}

enum ReleaseNotes {
    /// مفتاح البناء الحالي (الإصدار + رقم البناء) لمعرفة ما إذا كان المستخدم رأى ملاحظاته.
    static var currentBuildKey: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

    /// ملاحظات هذا الإصدار. تُحدَّث مع كل رفع جديد.
    static let current = ReleaseNote(
        headline: "تحديثات جديدة في جرعة",
        items: [
            ReleaseItem("scheduling", symbolName: "clock.badge.checkmark", title: "جدولة أذكى للدواء", detail: "الأوقات تُقترح تلقائياً حسب روتينك وطريقة التناول، وجدول اليوم مرتب بفترات الصباح والظهر والمساء، مع تعديل الأوقات والتكرار من تفاصيل الدواء وتمديد الجدول تلقائياً."),
            ReleaseItem("doseActions", symbolName: "checkmark.circle.fill", title: "تأكيد وتأجيل أسهل", detail: "أزرار سريعة على كل جرعة حان وقتها، تأجيل بمدد مختلفة، تأكيد الجرعات المتزامنة بلمسة واحدة، وزر «تراجع» بعد أي إجراء."),
            ReleaseItem("supervisor", symbolName: "person.badge.shield.checkmark.fill", title: "مشرف الوكلاء الأذكياء", detail: "من «ملفي»: يعرّف دور كل وكيل في التطبيق، يسجّل أعماله، يقيس دقته من نتائجك الفعلية، ويقترح تصحيحات لمعاييره تُطبَّق بلمسة."),
            ReleaseItem("careAgent", symbolName: "sparkles",
 title: "وكيل الرعاية الذكي", detail: "في الوضع المبسّط: يتحدث المريض بعفوية فيفهم الوكيل نبرته وشكواه، يجيبه بصوت دافئ من جدول اليوم وخطط العائلة، ويرسل للعائلة التسجيل مع ملخص وملاحظة دوائية. ينبّه الأقرب أولاً، يسأل من يرافق الموعد، ويرسل نشرة مسائية."),
            ReleaseItem("simplifiedForAll", symbolName: "textformat.size.larger", title: "الوضع المبسّط للجميع", detail: "لم يعد حصراً على الزهايمر: يُقترح تلقائياً لكبار السن وأصحاب الأمراض المزمنة والمستعصية، ويضم كل أدوات العائلة والوكيل."),
            ReleaseItem("alzheimerCompanion", symbolName: "person.wave.2.fill",
 title: "رعاية الزهايمر: وجه مألوف وصوت محبوب", detail: "تذكير الدواء بصوت القريب وصورته وصورة الحبة الحقيقية، بطاقة «أنت بخير» بعد التناول تمنع الجرعة المزدوجة، بوصلة الزمان والمكان، اتصال بلمسة على صور العائلة، وزر «أحتاج للتحدث مع عائلتي»."),
            ReleaseItem("careCircle", symbolName: "person.3.fill", title: "حلقة العائلة", detail: "سجل لحظي بمن أعطى الدواء ومتى، توثيق بالكاميرا يؤكد الجرعة عن بُعد، رسائل طمأنة صوتية، «سأرافقه في الموعد»، وملاحظات سلوكية تُطبع في تقرير الطبيب."),
            ReleaseItem("doctorReport", symbolName: "doc.text.fill",
 title: "تقرير الطبيب", detail: "ملخص الالتزام والأعراض والقياسات وبيانات الساعة خلال الفترة المختارة، من «ملفي» مع تصدير PDF للطبيب."),
            ReleaseItem("duplicates", symbolName: "shield.lefthalf.filled", title: "تنبيه التشابه الدوائي", detail: "عند إضافة دواء بنفس المادة الفعالة أو الفئة لدواء موجود يُطلب منك مراجعة الطبيب، ويبقى التنبيه ظاهراً في قائمة الأدوية."),
            ReleaseItem("vitals", symbolName: "drop.fill",
 title: "قياسات يدوية", detail: "سجّل ضغط الدم وسكر الدم والوزن يدوياً من لوحة «صحتي» مع رسم الاتجاه، ومشاركتها مع شركاء الرعاية."),
            ReleaseItem("medicalID", symbolName: "person.text.rectangle.fill", title: "بطاقة التعريف الطبية", detail: "الاسم وفصيلة الدم والأمراض والأدوية ورقم الطوارئ ورمز QR، للمشاركة والطباعة. من «ملفي» وزر «بطاقتي» في شاشة المريض."),

            ReleaseItem("health", symbolName: "applewatch", title: "صحتي وApple Watch", detail: "النبض والأكسجين وتخطيط القلب والنوم والانتباه الذهني، مع حفظ سجل ٩٠ يوماً ومشاركة اختيارية مع شركاء الرعاية."),
            ReleaseItem("drugLookup", symbolName: "sparkles", title: "التعرف الذكي على الدواء", detail: "اكتب الاسم التجاري كما على العبوة ويتعرف التطبيق على المادة الفعالة وفئتها."),
            ReleaseItem("assessments", symbolName: "checklist.checked", title: "التقييمات الصحية", detail: "اختبار خطر ما قبل السكري من وزارة الصحة بنقاط لكل إجابة وسجل للنتائج."),
            ReleaseItem("water", symbolName: "drop.fill", title: "تذكير شرب الماء", detail: "تذكيرات موزّعة على يومك مع رسائل توعية. فعّلها من الإعدادات."),
            ReleaseItem("tones", symbolName: "speaker.wave.2.fill", title: "نغمات التنبيه", detail: "ثلاث نغمات هادئة وتنبيه منطوق بالعربية يقرأ التذكير عندما يكون التطبيق مفتوحاً."),
            ReleaseItem("partners", symbolName: "person.2.wave.2.fill", title: "شركاء الرعاية", detail: "إشعار فوري عندما يقبل قريبك الدعوة، ومزامنة الإعدادات مع حسابك على أي جهاز.")
        ]
    )
}

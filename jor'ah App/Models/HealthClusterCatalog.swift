import Foundation

// MARK: - النماذج

/// عدد المستشفيات والأسرّة لنوع رعاية واحد داخل تجمع صحي.
struct FacilityCapacity: Equatable {
    let hospitals: Int
    let beds: Int

    static let none = FacilityCapacity(hospitals: 0, beds: 0)

    var isAvailable: Bool { hospitals > 0 }
}

/// نوع الرعاية في مستشفيات وزارة الصحة كما يصنّفها ملف التجمعات الصحية.
enum FacilityKind: String, CaseIterable, Identifiable, Equatable {
    case general, obgynPediatric, eye, psychiatric, chest, longTermCare, rehabilitation

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "مستشفيات عامة"
        case .obgynPediatric: "نساء وولادة وأطفال"
        case .eye: "عيون"
        case .psychiatric: "صحة نفسية وإدمان"
        case .chest: "صدرية"
        case .longTermCare: "رعاية طويلة الأمد"
        case .rehabilitation: "تأهيل طبي"
        }
    }

    var symbolName: String {
        switch self {
        case .general: "cross.case.fill"
        case .obgynPediatric: "figure.and.child.holdinghands"
        case .eye: "eye.fill"
        case .psychiatric: "brain.head.profile"
        case .chest: "lungs.fill"
        case .longTermCare: "bed.double.fill"
        case .rehabilitation: "figure.walk"
        }
    }

    /// الأنواع الأهم لمريض الزهايمر ومقدم رعايته: الرعاية طويلة الأمد، النفسية (عيادات الذاكرة والشيخوخة)، والتأهيل.
    static let alzheimerRelevant: [FacilityKind] = [.longTermCare, .psychiatric, .rehabilitation, .general]
}

/// تجمع صحي تابع لوزارة الصحة مع قدراته الاستيعابية حسب نوع الرعاية.
struct HealthCluster: Identifiable, Equatable {
    let id: String
    let nameAr: String
    let nameEn: String
    /// المنطقة الإدارية بالعربية، لتجميع التجمعات في المنتقي.
    let region: String
    let general: FacilityCapacity
    let obgynPediatric: FacilityCapacity
    let eye: FacilityCapacity
    let psychiatric: FacilityCapacity
    let chest: FacilityCapacity
    let longTermCare: FacilityCapacity
    let rehabilitation: FacilityCapacity
    let total: FacilityCapacity

    func capacity(for kind: FacilityKind) -> FacilityCapacity {
        switch kind {
        case .general: general
        case .obgynPediatric: obgynPediatric
        case .eye: eye
        case .psychiatric: psychiatric
        case .chest: chest
        case .longTermCare: longTermCare
        case .rehabilitation: rehabilitation
        }
    }

    /// الخدمات غير المتوفرة في هذا التجمع من بين الخدمات المهمة لمريض الزهايمر.
    var missingAlzheimerServices: [FacilityKind] {
        FacilityKind.alzheimerRelevant.filter { !capacity(for: $0).isAvailable }
    }
}

// MARK: - الكتالوج

/// التجمعات الصحية لوزارة الصحة وعدد مستشفياتها وأسرّتها حسب نوع الرعاية،
/// مستخلصة من ملف «MoH Hospitals and Beds by Health Cluster».
///
/// يُستخدم لاختيار تجمع المريض في الملف الطبي، ولإرشاد مقدم الرعاية إلى توفر الرعاية طويلة الأمد
/// والنفسية والتأهيلية في تجمعه أو في أقرب تجمع بديل عند التخطيط للمواعيد.
enum HealthClusterCatalog {
    /// وصف المصدر المعروض أسفل البطاقات.
    static let sourceNote = "وفق إحصاءات وزارة الصحة لمستشفياتها وأسرّتها حسب التجمعات الصحية. الأرقام إرشادية للتخطيط ولا تعني توفر سرير شاغر."

    /// إجمالي المملكة: ٢٩٠ مستشفى و٤٦٬٩٠٥ سرير.
    static let nationalTotal = HealthCluster(
        id: "total", nameAr: "إجمالي المملكة", nameEn: "Total", region: "المملكة",
        general: .init(hospitals: 229, beds: 34_484), obgynPediatric: .init(hospitals: 26, beds: 6_690),
        eye: .init(hospitals: 3, beds: 265), psychiatric: .init(hospitals: 20, beds: 4_305),
        chest: .init(hospitals: 1, beds: 50), longTermCare: .init(hospitals: 9, beds: 880),
        rehabilitation: .init(hospitals: 2, beds: 231), total: .init(hospitals: 290, beds: 46_905)
    )

    static let clusters: [HealthCluster] = [
        HealthCluster(id: "riyadh-1", nameAr: "تجمع الرياض الصحي الأول", nameEn: "Riyadh First Health Cluster", region: "الرياض",
                      general: .init(hospitals: 16, beds: 2_952), obgynPediatric: .init(hospitals: 3, beds: 583), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .init(hospitals: 1, beds: 265),
                      rehabilitation: .none, total: .init(hospitals: 21, beds: 4_000)),
        HealthCluster(id: "riyadh-2", nameAr: "تجمع الرياض الصحي الثاني", nameEn: "Riyadh Second Health Cluster", region: "الرياض",
                      general: .init(hospitals: 9, beds: 1_954), obgynPediatric: .init(hospitals: 3, beds: 633), eye: .none,
                      psychiatric: .none, chest: .none, longTermCare: .none,
                      rehabilitation: .init(hospitals: 1, beds: 90), total: .init(hospitals: 13, beds: 2_677)),
        HealthCluster(id: "riyadh-3", nameAr: "تجمع الرياض الصحي الثالث", nameEn: "Riyadh Third Health Cluster", region: "الرياض",
                      general: .init(hospitals: 13, beds: 1_280), obgynPediatric: .none, eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 500), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 14, beds: 1_780)),
        HealthCluster(id: "makkah-capital", nameAr: "تجمع مكة المكرمة الصحي – العاصمة المقدسة", nameEn: "Makkah Health Cluster - The Holy Capital", region: "مكة المكرمة",
                      general: .init(hospitals: 8, beds: 2_044), obgynPediatric: .init(hospitals: 1, beds: 500), eye: .none,
                      psychiatric: .none, chest: .none, longTermCare: .init(hospitals: 1, beds: 150),
                      rehabilitation: .none, total: .init(hospitals: 10, beds: 2_694)),
        HealthCluster(id: "makkah-qunfudah", nameAr: "تجمع مكة المكرمة الصحي – القنفذة", nameEn: "Makkah Health Cluster - Qunfudah", region: "مكة المكرمة",
                      general: .init(hospitals: 5, beds: 400), obgynPediatric: .none, eye: .none,
                      psychiatric: .none, chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 5, beds: 400)),
        HealthCluster(id: "jeddah-1", nameAr: "تجمع جدة الصحي الأول", nameEn: "Jeddah First Health Cluster", region: "جدة",
                      general: .init(hospitals: 5, beds: 986), obgynPediatric: .none, eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 125), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 6, beds: 1_111)),
        HealthCluster(id: "jeddah-2", nameAr: "تجمع جدة الصحي الثاني", nameEn: "Jeddah Second Health Cluster", region: "جدة",
                      general: .init(hospitals: 3, beds: 1_331), obgynPediatric: .init(hospitals: 3, beds: 754), eye: .init(hospitals: 1, beds: 85),
                      psychiatric: .init(hospitals: 1, beds: 210), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 8, beds: 2_380)),
        HealthCluster(id: "taif", nameAr: "تجمع الطائف الصحي", nameEn: "Taif Health Cluster", region: "الطائف",
                      general: .init(hospitals: 13, beds: 1_550), obgynPediatric: .init(hospitals: 2, beds: 420), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 670), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 16, beds: 2_640)),
        HealthCluster(id: "madinah", nameAr: "تجمع المدينة المنورة الصحي", nameEn: "Madinah Health Cluster", region: "المدينة المنورة",
                      general: .init(hospitals: 15, beds: 2_277), obgynPediatric: .init(hospitals: 1, beds: 500), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .none,
                      rehabilitation: .init(hospitals: 1, beds: 141), total: .init(hospitals: 18, beds: 3_118)),
        HealthCluster(id: "qassim", nameAr: "تجمع القصيم الصحي", nameEn: "Qassim Health Cluster", region: "القصيم",
                      general: .init(hospitals: 16, beds: 2_574), obgynPediatric: .init(hospitals: 1, beds: 500), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .init(hospitals: 1, beds: 50),
                      rehabilitation: .none, total: .init(hospitals: 19, beds: 3_324)),
        HealthCluster(id: "eastern", nameAr: "التجمع الصحي الشرقي", nameEn: "Eastern Health Cluster", region: "المنطقة الشرقية",
                      general: .init(hospitals: 17, beds: 2_416), obgynPediatric: .init(hospitals: 1, beds: 400), eye: .init(hospitals: 1, beds: 80),
                      psychiatric: .init(hospitals: 1, beds: 500), chest: .none, longTermCare: .init(hospitals: 1, beds: 60),
                      rehabilitation: .none, total: .init(hospitals: 21, beds: 3_456)),
        HealthCluster(id: "alahsa", nameAr: "تجمع الأحساء الصحي", nameEn: "Al Ahsa Health Cluster", region: "المنطقة الشرقية",
                      general: .init(hospitals: 6, beds: 1_225), obgynPediatric: .init(hospitals: 1, beds: 450), eye: .init(hospitals: 1, beds: 100),
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .init(hospitals: 1, beds: 80),
                      rehabilitation: .none, total: .init(hospitals: 10, beds: 2_055)),
        HealthCluster(id: "hafr-albatin", nameAr: "تجمع حفر الباطن الصحي", nameEn: "Hafr Al Batin Health Cluster", region: "المنطقة الشرقية",
                      general: .init(hospitals: 4, beds: 600), obgynPediatric: .init(hospitals: 1, beds: 300), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 50), chest: .none, longTermCare: .init(hospitals: 1, beds: 50),
                      rehabilitation: .none, total: .init(hospitals: 7, beds: 1_000)),
        HealthCluster(id: "asir", nameAr: "تجمع عسير الصحي – عسير", nameEn: "Asir Health Cluster - Asir", region: "عسير",
                      general: .init(hospitals: 17, beds: 1_980), obgynPediatric: .init(hospitals: 2, beds: 400), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 100), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 20, beds: 2_480)),
        HealthCluster(id: "asir-bishah", nameAr: "تجمع عسير الصحي – بيشة", nameEn: "Asir Health Cluster - Bishah", region: "عسير",
                      general: .init(hospitals: 6, beds: 720), obgynPediatric: .init(hospitals: 1, beds: 100), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 100), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 8, beds: 920)),
        HealthCluster(id: "tabuk", nameAr: "تجمع تبوك الصحي", nameEn: "Tabuk Health Cluster", region: "تبوك",
                      general: .init(hospitals: 10, beds: 1_520), obgynPediatric: .init(hospitals: 1, beds: 200), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 12, beds: 1_920)),
        HealthCluster(id: "hail", nameAr: "تجمع حائل الصحي", nameEn: "Hail Health Cluster", region: "حائل",
                      general: .init(hospitals: 11, beds: 1_455), obgynPediatric: .init(hospitals: 1, beds: 200), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .init(hospitals: 1, beds: 85),
                      rehabilitation: .none, total: .init(hospitals: 14, beds: 1_940)),
        HealthCluster(id: "northern-borders", nameAr: "تجمع الحدود الشمالية الصحي", nameEn: "Northern Borders Health Cluster", region: "الحدود الشمالية",
                      general: .init(hospitals: 7, beds: 910), obgynPediatric: .init(hospitals: 2, beds: 400), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 100), chest: .none, longTermCare: .init(hospitals: 1, beds: 50),
                      rehabilitation: .none, total: .init(hospitals: 11, beds: 1_460)),
        HealthCluster(id: "jazan", nameAr: "تجمع جازان الصحي", nameEn: "Jazan Health Cluster", region: "جازان",
                      general: .init(hospitals: 20, beds: 2_665), obgynPediatric: .none, eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .init(hospitals: 1, beds: 50), longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 22, beds: 2_915)),
        HealthCluster(id: "najran", nameAr: "تجمع نجران الصحي", nameEn: "Najran Health Cluster", region: "نجران",
                      general: .init(hospitals: 9, beds: 1_000), obgynPediatric: .init(hospitals: 1, beds: 200), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 200), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 11, beds: 1_400)),
        HealthCluster(id: "albaha", nameAr: "تجمع الباحة الصحي", nameEn: "Al Baha Health Cluster", region: "الباحة",
                      general: .init(hospitals: 8, beds: 1_105), obgynPediatric: .none, eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 100), chest: .none, longTermCare: .init(hospitals: 1, beds: 90),
                      rehabilitation: .none, total: .init(hospitals: 10, beds: 1_295)),
        HealthCluster(id: "aljouf", nameAr: "تجمع الجوف الصحي – الجوف", nameEn: "Al Jouf Health Cluster - Al Jouf", region: "الجوف",
                      general: .init(hospitals: 7, beds: 1_080), obgynPediatric: .init(hospitals: 1, beds: 150), eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 100), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 9, beds: 1_330)),
        HealthCluster(id: "aljouf-qurayyat", nameAr: "تجمع الجوف الصحي – القريات", nameEn: "Al Jouf Health Cluster - Qurrayyat", region: "الجوف",
                      general: .init(hospitals: 4, beds: 460), obgynPediatric: .none, eye: .none,
                      psychiatric: .init(hospitals: 1, beds: 150), chest: .none, longTermCare: .none,
                      rehabilitation: .none, total: .init(hospitals: 5, beds: 610))
    ]

    /// المناطق بترتيب ظهورها في الملف، لتجميع المنتقي.
    static var regions: [String] {
        var seen: [String] = []
        for cluster in clusters where !seen.contains(cluster.region) { seen.append(cluster.region) }
        return seen
    }

    static func clusters(inRegion region: String) -> [HealthCluster] {
        clusters.filter { $0.region == region }
    }

    static func cluster(id: String?) -> HealthCluster? {
        guard let id else { return nil }
        return clusters.first { $0.id == id }
    }

    /// أقرب بدائل تقدّم خدمة غير متوفرة في تجمع المريض: تجمعات المنطقة نفسها أولاً ثم الأكثر أسرّة في المملكة.
    static func alternatives(for cluster: HealthCluster, offering kind: FacilityKind, limit: Int = 3) -> [HealthCluster] {
        let candidates = clusters.filter { $0.id != cluster.id && $0.capacity(for: kind).isAvailable }
        let sameRegion = candidates.filter { $0.region == cluster.region }
        let others = candidates.filter { $0.region != cluster.region }.sorted { $0.capacity(for: kind).beds > $1.capacity(for: kind).beds }
        return Array((sameRegion + others).prefix(limit))
    }
}

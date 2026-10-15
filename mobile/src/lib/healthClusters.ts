import type { IconName } from '@/components/ui';

/**
 * التجمعات الصحية لوزارة الصحة وعدد مستشفياتها وأسرّتها حسب نوع الرعاية
 * (مطابق لـ Models/HealthClusterCatalog.swift في iOS).
 */

/** عدد المستشفيات والأسرّة لنوع رعاية واحد داخل تجمع صحي. */
export interface FacilityCapacity {
  hospitals: number;
  beds: number;
}

export const noCapacity: FacilityCapacity = { hospitals: 0, beds: 0 };
export const isAvailable = (capacity: FacilityCapacity) => capacity.hospitals > 0;

export type FacilityKind = 'general' | 'obgynPediatric' | 'eye' | 'psychiatric' | 'chest' | 'longTermCare' | 'rehabilitation';

export const facilityKinds: FacilityKind[] = ['general', 'obgynPediatric', 'eye', 'psychiatric', 'chest', 'longTermCare', 'rehabilitation'];

export const facilityKindTitles: Record<FacilityKind, string> = {
  general: 'مستشفيات عامة',
  obgynPediatric: 'نساء وولادة وأطفال',
  eye: 'عيون',
  psychiatric: 'صحة نفسية وإدمان',
  chest: 'صدرية',
  longTermCare: 'رعاية طويلة الأمد',
  rehabilitation: 'تأهيل طبي',
};

export const facilityKindIcons: Record<FacilityKind, IconName> = {
  general: 'medkit',
  obgynPediatric: 'people',
  eye: 'eye',
  psychiatric: 'happy',
  chest: 'fitness',
  longTermCare: 'bed',
  rehabilitation: 'walk',
};

/** الأنواع الأهم لمريض الزهايمر ومقدم رعايته. */
export const alzheimerRelevantKinds: FacilityKind[] = ['longTermCare', 'psychiatric', 'rehabilitation', 'general'];

export interface HealthCluster {
  id: string;
  nameAr: string;
  nameEn: string;
  /** المنطقة الإدارية بالعربية، لتجميع التجمعات في المنتقي. */
  region: string;
  general: FacilityCapacity;
  obgynPediatric: FacilityCapacity;
  eye: FacilityCapacity;
  psychiatric: FacilityCapacity;
  chest: FacilityCapacity;
  longTermCare: FacilityCapacity;
  rehabilitation: FacilityCapacity;
  total: FacilityCapacity;
}

export function capacity(cluster: HealthCluster, kind: FacilityKind): FacilityCapacity {
  return cluster[kind];
}

/** الخدمات غير المتوفرة في هذا التجمع من بين الخدمات المهمة لمريض الزهايمر. */
export function missingAlzheimerServices(cluster: HealthCluster): FacilityKind[] {
  return alzheimerRelevantKinds.filter((kind) => !isAvailable(capacity(cluster, kind)));
}

const c = (hospitals: number, beds: number): FacilityCapacity => ({ hospitals, beds });

function cluster(
  id: string,
  nameAr: string,
  nameEn: string,
  region: string,
  general: FacilityCapacity,
  obgynPediatric: FacilityCapacity,
  eye: FacilityCapacity,
  psychiatric: FacilityCapacity,
  chest: FacilityCapacity,
  longTermCare: FacilityCapacity,
  rehabilitation: FacilityCapacity,
  total: FacilityCapacity
): HealthCluster {
  return { id, nameAr, nameEn, region, general, obgynPediatric, eye, psychiatric, chest, longTermCare, rehabilitation, total };
}

/** وصف المصدر المعروض أسفل البطاقات. */
export const healthClusterSourceNote =
  'وفق إحصاءات وزارة الصحة لمستشفياتها وأسرّتها حسب التجمعات الصحية. الأرقام إرشادية للتخطيط ولا تعني توفر سرير شاغر.';

/** إجمالي المملكة: ٢٩٠ مستشفى و٤٦٬٩٠٥ سرير. */
export const nationalTotal: HealthCluster = cluster(
  'total', 'إجمالي المملكة', 'Total', 'المملكة',
  c(229, 34_484), c(26, 6_690), c(3, 265), c(20, 4_305), c(1, 50), c(9, 880), c(2, 231), c(290, 46_905)
);

export const healthClusters: HealthCluster[] = [
  cluster('riyadh-1', 'تجمع الرياض الصحي الأول', 'Riyadh First Health Cluster', 'الرياض',
    c(16, 2_952), c(3, 583), noCapacity, c(1, 200), noCapacity, c(1, 265), noCapacity, c(21, 4_000)),
  cluster('riyadh-2', 'تجمع الرياض الصحي الثاني', 'Riyadh Second Health Cluster', 'الرياض',
    c(9, 1_954), c(3, 633), noCapacity, noCapacity, noCapacity, noCapacity, c(1, 90), c(13, 2_677)),
  cluster('riyadh-3', 'تجمع الرياض الصحي الثالث', 'Riyadh Third Health Cluster', 'الرياض',
    c(13, 1_280), noCapacity, noCapacity, c(1, 500), noCapacity, noCapacity, noCapacity, c(14, 1_780)),
  cluster('makkah-capital', 'تجمع مكة المكرمة الصحي – العاصمة المقدسة', 'Makkah Health Cluster - The Holy Capital', 'مكة المكرمة',
    c(8, 2_044), c(1, 500), noCapacity, noCapacity, noCapacity, c(1, 150), noCapacity, c(10, 2_694)),
  cluster('makkah-qunfudah', 'تجمع مكة المكرمة الصحي – القنفذة', 'Makkah Health Cluster - Qunfudah', 'مكة المكرمة',
    c(5, 400), noCapacity, noCapacity, noCapacity, noCapacity, noCapacity, noCapacity, c(5, 400)),
  cluster('jeddah-1', 'تجمع جدة الصحي الأول', 'Jeddah First Health Cluster', 'جدة',
    c(5, 986), noCapacity, noCapacity, c(1, 125), noCapacity, noCapacity, noCapacity, c(6, 1_111)),
  cluster('jeddah-2', 'تجمع جدة الصحي الثاني', 'Jeddah Second Health Cluster', 'جدة',
    c(3, 1_331), c(3, 754), c(1, 85), c(1, 210), noCapacity, noCapacity, noCapacity, c(8, 2_380)),
  cluster('taif', 'تجمع الطائف الصحي', 'Taif Health Cluster', 'الطائف',
    c(13, 1_550), c(2, 420), noCapacity, c(1, 670), noCapacity, noCapacity, noCapacity, c(16, 2_640)),
  cluster('madinah', 'تجمع المدينة المنورة الصحي', 'Madinah Health Cluster', 'المدينة المنورة',
    c(15, 2_277), c(1, 500), noCapacity, c(1, 200), noCapacity, noCapacity, c(1, 141), c(18, 3_118)),
  cluster('qassim', 'تجمع القصيم الصحي', 'Qassim Health Cluster', 'القصيم',
    c(16, 2_574), c(1, 500), noCapacity, c(1, 200), noCapacity, c(1, 50), noCapacity, c(19, 3_324)),
  cluster('eastern', 'التجمع الصحي الشرقي', 'Eastern Health Cluster', 'المنطقة الشرقية',
    c(17, 2_416), c(1, 400), c(1, 80), c(1, 500), noCapacity, c(1, 60), noCapacity, c(21, 3_456)),
  cluster('alahsa', 'تجمع الأحساء الصحي', 'Al Ahsa Health Cluster', 'المنطقة الشرقية',
    c(6, 1_225), c(1, 450), c(1, 100), c(1, 200), noCapacity, c(1, 80), noCapacity, c(10, 2_055)),
  cluster('hafr-albatin', 'تجمع حفر الباطن الصحي', 'Hafr Al Batin Health Cluster', 'المنطقة الشرقية',
    c(4, 600), c(1, 300), noCapacity, c(1, 50), noCapacity, c(1, 50), noCapacity, c(7, 1_000)),
  cluster('asir', 'تجمع عسير الصحي – عسير', 'Asir Health Cluster - Asir', 'عسير',
    c(17, 1_980), c(2, 400), noCapacity, c(1, 100), noCapacity, noCapacity, noCapacity, c(20, 2_480)),
  cluster('asir-bishah', 'تجمع عسير الصحي – بيشة', 'Asir Health Cluster - Bishah', 'عسير',
    c(6, 720), c(1, 100), noCapacity, c(1, 100), noCapacity, noCapacity, noCapacity, c(8, 920)),
  cluster('tabuk', 'تجمع تبوك الصحي', 'Tabuk Health Cluster', 'تبوك',
    c(10, 1_520), c(1, 200), noCapacity, c(1, 200), noCapacity, noCapacity, noCapacity, c(12, 1_920)),
  cluster('hail', 'تجمع حائل الصحي', 'Hail Health Cluster', 'حائل',
    c(11, 1_455), c(1, 200), noCapacity, c(1, 200), noCapacity, c(1, 85), noCapacity, c(14, 1_940)),
  cluster('northern-borders', 'تجمع الحدود الشمالية الصحي', 'Northern Borders Health Cluster', 'الحدود الشمالية',
    c(7, 910), c(2, 400), noCapacity, c(1, 100), noCapacity, c(1, 50), noCapacity, c(11, 1_460)),
  cluster('jazan', 'تجمع جازان الصحي', 'Jazan Health Cluster', 'جازان',
    c(20, 2_665), noCapacity, noCapacity, c(1, 200), c(1, 50), noCapacity, noCapacity, c(22, 2_915)),
  cluster('najran', 'تجمع نجران الصحي', 'Najran Health Cluster', 'نجران',
    c(9, 1_000), c(1, 200), noCapacity, c(1, 200), noCapacity, noCapacity, noCapacity, c(11, 1_400)),
  cluster('albaha', 'تجمع الباحة الصحي', 'Al Baha Health Cluster', 'الباحة',
    c(8, 1_105), noCapacity, noCapacity, c(1, 100), noCapacity, c(1, 90), noCapacity, c(10, 1_295)),
  cluster('aljouf', 'تجمع الجوف الصحي – الجوف', 'Al Jouf Health Cluster - Al Jouf', 'الجوف',
    c(7, 1_080), c(1, 150), noCapacity, c(1, 100), noCapacity, noCapacity, noCapacity, c(9, 1_330)),
  cluster('aljouf-qurayyat', 'تجمع الجوف الصحي – القريات', 'Al Jouf Health Cluster - Qurrayyat', 'الجوف',
    c(4, 460), noCapacity, noCapacity, c(1, 150), noCapacity, noCapacity, noCapacity, c(5, 610)),
];

/** المناطق بترتيب ظهورها في الملف، لتجميع المنتقي. */
export const healthClusterRegions: string[] = healthClusters.reduce<string[]>((seen, item) => {
  if (!seen.includes(item.region)) seen.push(item.region);
  return seen;
}, []);

export function clustersInRegion(region: string): HealthCluster[] {
  return healthClusters.filter((item) => item.region === region);
}

export function healthCluster(id: string | null | undefined): HealthCluster | undefined {
  if (!id) return undefined;
  return healthClusters.find((item) => item.id === id);
}

/** أقرب بدائل تقدّم خدمة غير متوفرة في تجمع المريض: تجمعات المنطقة نفسها أولاً ثم الأكثر أسرّة في المملكة. */
export function clusterAlternatives(current: HealthCluster, kind: FacilityKind, limit = 3): HealthCluster[] {
  const candidates = healthClusters.filter((item) => item.id !== current.id && isAvailable(capacity(item, kind)));
  const sameRegion = candidates.filter((item) => item.region === current.region);
  const others = candidates
    .filter((item) => item.region !== current.region)
    .sort((a, b) => capacity(b, kind).beds - capacity(a, kind).beds);
  return [...sameRegion, ...others].slice(0, limit);
}

export const formatBeds = (beds: number) => beds.toLocaleString('ar');

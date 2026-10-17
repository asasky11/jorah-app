import SwiftUI

/// بطاقة «تجمعي الصحي» في الملف الطبي: اختيار تجمع وزارة الصحة الذي يتبعه المريض،
/// وعرض قدراته في الخدمات المهمة لمريض الزهايمر (رعاية طويلة الأمد، نفسية، تأهيل)،
/// مع أقرب بدائل لما لا يتوفر فيه.
struct HealthClusterCard: View {
    let selectedID: String?
    let highlightsAlzheimer: Bool
    let onSelect: (String?) -> Void

    private var cluster: HealthCluster? { HealthClusterCatalog.cluster(id: selectedID) }

    var body: some View {
        FormCard(title: "تجمعي الصحي", symbolName: "building.2.crop.circle.fill", tint: JorahColor.appointment) {
            HealthClusterPicker(selectedID: selectedID, onSelect: onSelect)

            if let cluster {
                FormDivider()
                HealthClusterServicesList(cluster: cluster, kinds: highlightsAlzheimer ? FacilityKind.alzheimerRelevant : FacilityKind.allCases)

                if highlightsAlzheimer {
                    let missing = cluster.missingAlzheimerServices.filter { $0 != .general }
                    if !missing.isEmpty {
                        FormDivider()
                        MissingServicesHint(cluster: cluster, missing: missing)
                    }
                }

                Text(HealthClusterCatalog.sourceNote)
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            } else {
                Text("اختر التجمع الصحي الذي تراجع مستشفياته ليعرض التطبيق توفر الرعاية طويلة الأمد والنفسية والتأهيلية عند التخطيط للمواعيد.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
        .animation(.spring(duration: 0.3), value: selectedID)
    }
}

/// قائمة اختيار التجمع مجمّعة بالمنطقة.
struct HealthClusterPicker: View {
    let selectedID: String?
    let onSelect: (String?) -> Void

    private var cluster: HealthCluster? { HealthClusterCatalog.cluster(id: selectedID) }

    var body: some View {
        Menu {
            ForEach(HealthClusterCatalog.regions, id: \.self) { region in
                let clusters = HealthClusterCatalog.clusters(inRegion: region)
                if clusters.count == 1, let only = clusters.first {
                    Button { onSelect(only.id) } label: {
                        Label(only.nameAr, systemImage: only.id == selectedID ? "checkmark" : "")
                    }
                } else {
                    Menu(region) {
                        ForEach(clusters) { option in
                            Button { onSelect(option.id) } label: {
                                Label(option.nameAr, systemImage: option.id == selectedID ? "checkmark" : "")
                            }
                        }
                    }
                }
            }
            if selectedID != nil {
                Divider()
                Button("إزالة التحديد", role: .destructive) { onSelect(nil) }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "mappin.circle.fill")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(cluster?.nameAr ?? "اختر التجمع الصحي")
                        .font(.body.weight(cluster == nil ? .regular : .semibold))
                        .foregroundStyle(cluster == nil ? JorahColor.textSecondary : JorahColor.textPrimary)
                        .multilineTextAlignment(.leading)
                    if let cluster {
                        Text("\(cluster.region) • \(cluster.total.hospitals) مستشفى و\(cluster.total.beds.formatted()) سرير")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("التجمع الصحي")
        .accessibilityValue(cluster?.nameAr ?? "غير محدد")
    }
}

/// صفوف الخدمات: عدد المستشفيات والأسرّة لكل نوع، مع تمييز غير المتوفر.
struct HealthClusterServicesList: View {
    let cluster: HealthCluster
    let kinds: [FacilityKind]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(kinds.enumerated()), id: \.element) { index, kind in
                let capacity = cluster.capacity(for: kind)
                HStack(spacing: 10) {
                    Image(systemName: kind.symbolName)
                        .font(.body)
                        .foregroundStyle(capacity.isAvailable ? JorahColor.appointment : JorahColor.textSecondary)
                        .frame(width: 24)
                    Text(kind.title)
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                    Spacer()
                    if capacity.isAvailable {
                        Text("\(capacity.hospitals) مستشفى • \(capacity.beds.formatted()) سرير")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textPrimary)
                    } else {
                        Text("غير متوفر في التجمع")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(JorahColor.warning)
                    }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .accessibilityElement(children: .combine)
                if index < kinds.count - 1 { FormDivider() }
            }
        }
    }
}

/// إرشاد لمقدم الرعاية: الخدمات الناقصة في تجمع المريض وأقرب التجمعات التي توفرها.
private struct MissingServicesHint: View {
    let cluster: HealthCluster
    let missing: [FacilityKind]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("لمقدم الرعاية في الوضع المبسّط", systemImage: "lightbulb.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.warning)
            ForEach(missing) { kind in
                let alternatives = HealthClusterCatalog.alternatives(for: cluster, offering: kind)
                VStack(alignment: .leading, spacing: 3) {
                    Text("لا يوجد مستشفى \(kind.title) في تجمعك.")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    if alternatives.isEmpty {
                        Text("اسأل طبيب الأسرة عن التحويل عبر «صحتي».")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    } else {
                        Text("أقرب تجمعات توفره: " + alternatives.map { "\($0.nameAr) (\($0.capacity(for: kind).beds.formatted()) سرير)" }.joined(separator: "، ") + ". اطلب التحويل عبر طبيب الأسرة.")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(10)
        .background(JorahColor.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 14) {
            HealthClusterCard(selectedID: "riyadh-2", highlightsAlzheimer: true, onSelect: { _ in })
            HealthClusterCard(selectedID: nil, highlightsAlzheimer: false, onSelect: { _ in })
        }
        .padding()
    }
    .background(JorahColor.background)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

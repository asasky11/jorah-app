import SwiftUI

/// بطاقة المناسبة التوعوية أعلى الشاشة الرئيسية: تدرّج بلوني الحملة، رمزها، العنوان والرسالة القصيرة،
/// وزران «اعرف المزيد» و«أضف موعد فحص»، مع زر إخفاء يذكّر النظام ألا يعيدها هذه السنة.
struct CampaignBannerCard: View {
    let campaign: AwarenessCampaign
    let onAddCheckup: () -> Void
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: campaign.symbolName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.22), in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(campaign.title)
                        .font(.headline)
                    Text(campaign.headline)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.18), in: Circle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("إخفاء بطاقة المناسبة")
            }

            HStack(spacing: 10) {
                if let url = campaign.learnMoreURL {
                    Button {
                        openURL(url)
                    } label: {
                        Label("اعرف المزيد", systemImage: "info.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(.white.opacity(0.2), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                }
                if let checkup = campaign.suggestedCheckup {
                    Button {
                        onAddCheckup()
                    } label: {
                        Label(checkup, systemImage: "calendar.badge.plus")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(.white, in: Capsule())
                            .foregroundStyle(campaign.accent)
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(JorahMetrics.cardPadding)
        .background(
            LinearGradient(colors: [campaign.accent, campaign.secondary], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
        )
        .overlay(alignment: .bottomLeading) {
            Image(systemName: campaign.symbolName)
                .font(.system(size: 110))
                .foregroundStyle(.white.opacity(0.08))
                .offset(x: -20, y: 30)
                .clipped()
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous))
        .shadow(color: campaign.accent.opacity(0.3), radius: 12, y: 6)
        .accessibilityElement(children: .contain)
    }
}

/// نافذة الإعلان الوسطية التي تظهر مرة واحدة في بداية كل مناسبة: الرمز الكبير، الرسالة الكاملة، النصيحة العملية، وزرا المتابعة.
struct CampaignAnnouncementWindow: View {
    let campaign: AwarenessCampaign
    let onAddCheckup: () -> Void
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            // الترويسة الملوّنة تأخذ ارتفاع محتواها فقط، ولا تتمدد لملء النافذة.
            VStack(spacing: 10) {
                Image(systemName: campaign.symbolName)
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 104, height: 104)
                    .background(.white.opacity(0.2), in: Circle())
                Text(campaign.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text(campaign.headline)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 28)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [campaign.accent, campaign.secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(alignment: .topTrailing) {
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.2), in: Circle())
                }
                .buttonStyle(.pressable)
                .padding(12)
                .accessibilityLabel("إغلاق")
            }

            VStack(alignment: .leading, spacing: 14) {
                Text(campaign.message)
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(campaign.accent)
                        .frame(width: 24)
                    Text(campaign.tip)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(campaign.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))

                if let checkup = campaign.suggestedCheckup {
                    PrimaryButton(title: "أضف موعد \(checkup)", symbolName: "calendar.badge.plus", tint: campaign.accent) {
                        onAddCheckup()
                    }
                }

                if let url = campaign.learnMoreURL {
                    Button {
                        openURL(url)
                    } label: {
                        Label("اعرف المزيد من المصدر الرسمي", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(campaign.accent)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

#Preview("البطاقة") {
    VStack {
        CampaignBannerCard(campaign: AwarenessCampaign.all[4], onAddCheckup: {}, onDismiss: {})
        CampaignBannerCard(campaign: AwarenessCampaign.all[5], onAddCheckup: {}, onDismiss: {})
    }
    .padding()
    .background(AmbientBackground())
    .environment(\.activeCampaign, AwarenessCampaign.all[4])
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

#Preview("الإعلان") {
    ZStack {
        AmbientBackground()
        CenteredModalContainer(onDismiss: {}) {
            CampaignAnnouncementWindow(campaign: AwarenessCampaign.all[4], onAddCheckup: {}, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

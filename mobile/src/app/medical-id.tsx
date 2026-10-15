import * as Print from 'expo-print';
import * as Sharing from 'expo-sharing';
import { useMemo, useRef, useState } from 'react';
import { Alert, Platform, Pressable, ScrollView, View } from 'react-native';
import QRCode from 'react-native-qrcode-svg';

import { ProfileAvatar } from '@/components/profile/ProfileForms';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import { healthCluster } from '@/lib/healthClusters';
import { callPhone, normalizedDigits } from '@/lib/maps';
import { ageGroupTitles, ageYears, conditionTitles, type ChronicCondition, type MedicalProfile, type MedicationInfo } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/** ألوان ثابتة فاتحة للبطاقة تصلح للشاشة والمشاركة والطباعة. */
const navy = '#0E3A5A';
const muted = '#5B6B78';
const alert = '#D9534F';
const success = '#2D8A6B';
const amber = '#D99B26';

interface MedicalIDData {
  profile: MedicalProfile;
  medications: MedicationInfo[];
  caregiverName: string;
  caregiverPhone: string;
  homeAddress: string;
  generatedAt: Date;
}

function buildData(data: MedicalIDData) {
  const displayName = data.profile.name || 'مستخدم جرعة';
  const isAlzheimer = Boolean(data.profile.isAlzheimerModeEnabled) || data.profile.conditions.includes('alzheimer');
  const orderedConditions = (Object.keys(conditionTitles) as ChronicCondition[]).filter((c) => data.profile.conditions.includes(c));
  const orderedMedications = [...data.medications].sort((a, b) => Number(b.isCritical) - Number(a.isCritical));
  const age = ageYears(data.profile);
  const birthText = data.profile.birthDate ? new Date(data.profile.birthDate).toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' }) : null;
  const ageLine = birthText && age !== null ? `${birthText} • ${age} سنة` : ageGroupTitles[data.profile.ageGroup];
  const cluster = healthCluster(data.profile.healthClusterID);
  const lines = ['جرعة | بطاقة تعريف طبية', `الاسم: ${displayName}`];
  if (data.profile.bloodType) lines.push(`فصيلة الدم: ${data.profile.bloodType}`);
  if (data.profile.birthDate) lines.push(`تاريخ الميلاد: ${new Date(data.profile.birthDate).toLocaleDateString('en-GB')}`);
  if (isAlzheimer) lines.push('الحالة: مريض زهايمر، قد يكون تائهاً');
  if (data.caregiverPhone) lines.push(`اتصل بـ${data.caregiverName}: ${normalizedDigits(data.caregiverPhone)}`);
  if (data.homeAddress) lines.push(`المنزل: ${data.homeAddress}`);
  if (orderedConditions.length) lines.push('أمراض: ' + orderedConditions.map((c) => conditionTitles[c]).join('، '));
  return { displayName, isAlzheimer, orderedConditions, orderedMedications, ageLine, cluster, qrPayload: lines.join('\n') };
}

const escapeHTML = (text: string) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

/** بطاقة التعريف الطبية القابلة للمشاركة والطباعة (MedicalIDCardView في iOS). */
export default function MedicalIDScreen() {
  const colors = useColors();
  const { snapshot, account, settings } = useStore();
  const displayName = account?.displayName ?? '';
  const profile = useMemo<MedicalProfile>(() => snapshot.profile ?? { name: displayName, ageGroup: 'from40To59', conditions: [] }, [snapshot.profile, displayName]);
  const caregivers = snapshot.caregivers;
  const caregiverPhone = profile.caregiverPhone || caregivers.find((c) => c.phone)?.phone || '';
  const caregiverName = caregivers.find((c) => c.status === 'active')?.name ?? caregivers[0]?.name ?? 'مقدم الرعاية';
  const data = useMemo<MedicalIDData>(
    () => ({ profile, medications: snapshot.medications, caregiverName, caregiverPhone, homeAddress: settings.homeAddress, generatedAt: new Date() }),
    [profile, snapshot.medications, caregiverName, caregiverPhone, settings.homeAddress]
  );
  const derived = useMemo(() => buildData(data), [data]);
  const qrRef = useRef<{ toDataURL: (callback: (data: string) => void) => void } | null>(null);
  const [busy, setBusy] = useState(false);

  const qrDataURL = () =>
    new Promise<string | null>((resolve) => {
      if (!qrRef.current) return resolve(null);
      try {
        qrRef.current.toDataURL((base64) => resolve(`data:image/png;base64,${base64}`));
      } catch {
        resolve(null);
      }
    });

  const html = async () => {
    const qr = await qrDataURL();
    const photo = data.profile.photoData ? `<img src="data:image/jpeg;base64,${data.profile.photoData}" style="width:72px;height:72px;border-radius:36px;object-fit:cover" />` : '';
    const chips = derived.orderedConditions.map((c) => `<span class="chip">${escapeHTML(conditionTitles[c])}</span>`).join('');
    const meds = derived.orderedMedications
      .slice(0, 5)
      .map(
        (m) =>
          `<div class="med"><span class="dot" style="background:${m.isCritical ? alert : success}"></span><b style="font-weight:${m.isCritical ? 700 : 400}">${escapeHTML(m.name)}</b>${m.dosage ? `<span class="muted"> • ${escapeHTML(m.dosage)}</span>` : ''}${m.isCritical ? `<span style="color:${alert};font-size:11px;font-weight:700"> حرج</span>` : ''}</div>`
      )
      .join('');
    const more = derived.orderedMedications.length > 5 ? `<div class="muted">و${derived.orderedMedications.length - 5} أدوية أخرى في التطبيق</div>` : '';
    return `<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><style>
      body{font-family:-apple-system,Roboto,'Noto Naskh Arabic',sans-serif;background:#F7F9FA;margin:0;padding:24px;color:${navy}}
      .card{background:#fff;border:1px solid rgba(14,58,90,.15);border-radius:22px;padding:18px;max-width:420px;margin:0 auto}
      .row{display:flex;align-items:center;gap:12px}.muted{color:${muted};font-size:12px}.sec{margin-top:14px}
      .sec h4{margin:0 0 6px;font-size:12px}.chip{display:inline-block;background:rgba(217,83,79,.12);color:${alert};border-radius:14px;padding:4px 10px;font-size:12px;font-weight:600;margin:0 0 6px 6px}
      .med{font-size:14px;margin-bottom:4px}.dot{display:inline-block;width:7px;height:7px;border-radius:4px;margin-inline-end:6px}
      .blood{text-align:center;background:rgba(217,83,79,${data.profile.bloodType ? 0.1 : 0.05});border-radius:12px;padding:8px 10px;min-width:64px}
      .emg{background:${derived.isAlzheimer ? alert : navy};color:#fff;border-radius:16px;padding:14px;margin-top:14px;display:flex;justify-content:space-between;gap:12px}
      .foot{display:flex;justify-content:space-between;font-size:10px;color:${muted};margin-top:14px}
    </style></head><body><div class="card">
      <div class="row"><div style="flex:1"><div style="font-weight:700;font-size:16px">بطاقة تعريف طبية</div><div class="muted">جرعة | Jor'ah</div></div>${derived.isAlzheimer ? `<span style="background:${alert};color:#fff;border-radius:12px;padding:4px 10px;font-size:11px;font-weight:700">زهايمر</span>` : ''}</div>
      <div class="row" style="margin-top:14px">${photo}<div style="flex:1"><div style="font-weight:700;font-size:20px">${escapeHTML(derived.displayName)}</div><div class="muted" style="font-size:13px">${escapeHTML(derived.ageLine)}</div>${derived.cluster ? `<div class="muted">${escapeHTML(derived.cluster.nameAr)}</div>` : ''}</div>
      <div class="blood"><div style="font-size:26px;font-weight:800;color:${data.profile.bloodType ? alert : muted};direction:ltr">${data.profile.bloodType ?? '—'}</div><div class="muted" style="font-size:10px;font-weight:600">فصيلة الدم</div></div></div>
      ${chips ? `<div class="sec"><h4 style="color:${alert}">الأمراض المزمنة</h4>${chips}</div>` : ''}
      ${meds ? `<div class="sec"><h4 style="color:${success}">الأدوية الحالية</h4>${meds}${more}</div>` : ''}
      ${data.profile.healthNotes ? `<div class="sec"><h4 style="color:${amber}">ملاحظات وحساسية</h4><div style="font-size:14px">${escapeHTML(data.profile.healthNotes)}</div></div>` : ''}
      <div class="emg"><div><div style="font-weight:700;font-size:14px">${derived.isAlzheimer ? 'إن وجدتني تائهاً، اتصل من فضلك' : 'في حالة الطوارئ، اتصل بـ'}</div>
        ${data.caregiverPhone ? `<div style="font-size:14px;opacity:.9;margin-top:6px">${escapeHTML(data.caregiverName)}</div><div style="font-size:20px;font-weight:700;direction:ltr;text-align:right">${normalizedDigits(data.caregiverPhone)}</div>` : '<div style="font-size:14px;opacity:.9;margin-top:6px">لم يُسجَّل رقم مقدم الرعاية بعد</div>'}
        ${data.homeAddress ? `<div style="font-size:12px;opacity:.9;margin-top:4px">المنزل: ${escapeHTML(data.homeAddress)}</div>` : ''}</div>
        ${qr ? `<img src="${qr}" style="width:84px;height:84px;background:#fff;padding:5px;border-radius:8px" />` : ''}</div>
      <div class="foot"><span>صدرت ${data.generatedAt.toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' })}</span><span>البيانات من تطبيق جرعة، وليست وثيقة رسمية</span></div>
    </div></body></html>`;
  };

  const share = async () => {
    setBusy(true);
    try {
      const { uri } = await Print.printToFileAsync({ html: await html() });
      if (await Sharing.isAvailableAsync()) {
        await Sharing.shareAsync(uri, { mimeType: 'application/pdf', dialogTitle: `بطاقة التعريف الطبية لـ${derived.displayName}`, UTI: 'com.adobe.pdf' });
      } else {
        await Print.printAsync({ uri });
      }
    } catch {
      Alert.alert('تعذّرت المشاركة', 'لم نتمكن من إنشاء ملف البطاقة. أعد المحاولة.');
    } finally {
      setBusy(false);
    }
  };

  const print = async () => {
    setBusy(true);
    try {
      await Print.printAsync({ html: await html() });
    } catch {
      // إلغاء المستخدم أو عدم توفر الطباعة.
    } finally {
      setBusy(false);
    }
  };

  const call = async () => {
    const error = await callPhone(data.caregiverPhone);
    if (error) Alert.alert('تعذّر الاتصال', error);
  };

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="بطاقة التعريف الطبية" />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 32 }} showsVerticalScrollIndicator={false}>
        {/* البطاقة بتصميم ثابت فاتح */}
        <View style={{ backgroundColor: '#fff', borderRadius: 22, borderWidth: 1, borderColor: 'rgba(14,58,90,0.15)', padding: 18, gap: 14, shadowColor: '#000', shadowOpacity: 0.12, shadowRadius: 16, shadowOffset: { width: 0, height: 6 }, elevation: 4 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
            <View style={{ width: 36, height: 36, borderRadius: 10, backgroundColor: success + '24', alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="medkit" size={20} color={success} />
            </View>
            <View style={{ flex: 1 }}>
              <T weight="bold" size={16} color={navy}>
                بطاقة تعريف طبية
              </T>
              <T size={12} color={muted}>
                جرعة | Jor&apos;ah
              </T>
            </View>
            {derived.isAlzheimer && (
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4, backgroundColor: alert, borderRadius: 12, paddingHorizontal: 10, paddingVertical: 5 }}>
                <Ionicons name="extension-puzzle" size={12} color="#fff" />
                <T size={12} weight="bold" color="#fff">
                  زهايمر
                </T>
              </View>
            )}
          </View>

          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
            <ProfileAvatar photoData={data.profile.photoData} size={72} />
            <View style={{ flex: 1, gap: 4 }}>
              <T weight="bold" size={20} color={navy}>
                {derived.displayName}
              </T>
              <Line icon="gift-outline" text={derived.ageLine} />
              {derived.cluster && <Line icon="business-outline" text={derived.cluster.nameAr} small />}
            </View>
            <View style={{ minWidth: 64, paddingVertical: 8, paddingHorizontal: 10, borderRadius: 12, backgroundColor: data.profile.bloodType ? alert + '1A' : alert + '0D', alignItems: 'center', gap: 2 }} accessibilityLabel={`فصيلة الدم ${data.profile.bloodType ?? 'غير محددة'}`}>
              <T weight="bold" size={26} color={data.profile.bloodType ? alert : muted} style={{ direction: 'ltr' }}>
                {data.profile.bloodType ?? '—'}
              </T>
              <T size={10} weight="semibold" color={muted}>
                فصيلة الدم
              </T>
            </View>
          </View>

          {derived.orderedConditions.length > 0 && (
            <Section title="الأمراض المزمنة" icon="heart" tint={alert}>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                {derived.orderedConditions.map((c) => (
                  <View key={c} style={{ paddingHorizontal: 12, height: 28, borderRadius: 14, backgroundColor: alert + '1F', justifyContent: 'center' }}>
                    <T size={12} weight="semibold" color={alert}>
                      {conditionTitles[c]}
                    </T>
                  </View>
                ))}
              </View>
            </Section>
          )}

          {derived.orderedMedications.length > 0 && (
            <Section title="الأدوية الحالية" icon="medkit" tint={success}>
              <View style={{ gap: 4 }}>
                {derived.orderedMedications.slice(0, 5).map((m) => (
                  <View key={m.name} style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                    <View style={{ width: 7, height: 7, borderRadius: 4, backgroundColor: m.isCritical ? alert : success }} />
                    <T size={14} weight={m.isCritical ? 'semibold' : 'regular'} color={navy}>
                      {m.name}
                    </T>
                    {m.dosage ? (
                      <T size={12} color={muted} numberOfLines={1} style={{ flexShrink: 1 }}>
                        • {m.dosage}
                      </T>
                    ) : null}
                    {m.isCritical && (
                      <T size={10} weight="bold" color={alert}>
                        حرج
                      </T>
                    )}
                  </View>
                ))}
                {derived.orderedMedications.length > 5 && (
                  <T size={12} color={muted}>
                    و{derived.orderedMedications.length - 5} أدوية أخرى في التطبيق
                  </T>
                )}
              </View>
            </Section>
          )}

          {data.profile.healthNotes ? (
            <Section title="ملاحظات وحساسية" icon="chatbox-ellipses" tint={amber}>
              <T size={14} color={navy}>
                {data.profile.healthNotes}
              </T>
            </Section>
          ) : null}

          <View style={{ backgroundColor: derived.isAlzheimer ? alert : navy, borderRadius: 16, padding: 14, gap: 8 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <Ionicons name="call" size={14} color="#fff" />
              <T size={14} weight="bold" color="#fff">
                {derived.isAlzheimer ? 'إن وجدتني تائهاً، اتصل من فضلك' : 'في حالة الطوارئ، اتصل بـ'}
              </T>
            </View>
            <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 12 }}>
              <View style={{ flex: 1, gap: 4 }}>
                {data.caregiverPhone ? (
                  <>
                    <T size={14} color="rgba(255,255,255,0.9)">
                      {data.caregiverName}
                    </T>
                    <T size={19} weight="bold" color="#fff" style={{ direction: 'ltr' }}>
                      {normalizedDigits(data.caregiverPhone)}
                    </T>
                  </>
                ) : (
                  <T size={14} color="rgba(255,255,255,0.9)">
                    لم يُسجَّل رقم مقدم الرعاية بعد
                  </T>
                )}
                {data.homeAddress ? (
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
                    <Ionicons name="home" size={12} color="rgba(255,255,255,0.9)" />
                    <T size={12} color="rgba(255,255,255,0.9)" style={{ flex: 1 }}>
                      {data.homeAddress}
                    </T>
                  </View>
                ) : null}
              </View>
              <View style={{ backgroundColor: '#fff', padding: 5, borderRadius: 8 }} accessibilityLabel="رمز QR ببيانات الطوارئ">
                <QRCode value={derived.qrPayload} size={84} ecl="M" getRef={(ref) => (qrRef.current = ref)} />
              </View>
            </View>
          </View>

          <View style={{ flexDirection: 'row', justifyContent: 'space-between', gap: 8 }}>
            <T size={10} color={muted}>
              صدرت {data.generatedAt.toLocaleDateString('ar', { day: 'numeric', month: 'long', year: 'numeric' })}
            </T>
            <T size={10} color={muted}>
              البيانات من تطبيق جرعة، وليست وثيقة رسمية
            </T>
          </View>
        </View>

        <View style={{ flexDirection: 'row', gap: 10 }}>
          {data.caregiverPhone ? <PrimaryButton title={`اتصال بـ${data.caregiverName}`} icon="call" tint={colors.success} style={{ flex: 1 }} onPress={call} /> : null}
          <PrimaryButton title="مشاركة أو طباعة" icon="share-outline" tint={colors.primary} style={{ flex: 1 }} loading={busy} onPress={share} />
        </View>
        {Platform.OS !== 'web' && (
          <Pressable accessibilityRole="button" onPress={print} style={{ alignSelf: 'center', flexDirection: 'row', alignItems: 'center', gap: 6, minHeight: metrics.minTouch }}>
            <Ionicons name="print-outline" size={18} color={colors.tint} />
            <T size={14} weight="semibold" color={colors.tint}>
              طباعة مباشرة
            </T>
          </Pressable>
        )}

        <T size={12} color={colors.textSecondary} center>
          {data.caregiverPhone
            ? 'شاركها مع أفراد الأسرة، أو اطبعها واحتفظ بها في المحفظة. رمز QR يُقرأ بأي كاميرا ويعرض بيانات الطوارئ.'
            : 'أضف رقم مقدم الرعاية من «ملفي الطبي» ليظهر على البطاقة ورمز QR.'}
        </T>
      </ScrollView>
    </View>
  );
}

function Line({ icon, text, small }: { icon: IconName; text: string; small?: boolean }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
      <Ionicons name={icon} size={small ? 12 : 14} color={muted} />
      <T size={small ? 12 : 14} color={muted} style={{ flex: 1 }}>
        {text}
      </T>
    </View>
  );
}

function Section({ title, icon, tint, children }: { title: string; icon: IconName; tint: string; children: React.ReactNode }) {
  return (
    <View style={{ gap: 6 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
        <Ionicons name={icon} size={13} color={tint} />
        <T size={12} weight="semibold" color={tint}>
          {title}
        </T>
      </View>
      {children}
    </View>
  );
}

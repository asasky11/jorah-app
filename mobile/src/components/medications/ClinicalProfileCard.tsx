import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Linking, Pressable, View } from 'react-native';

import { Card, CardHeader, Divider, Ionicons, T, type IconName } from '@/components/ui';
import {
  displayIngredient,
  drugClassTitles,
  hasLatinLetters,
  interactions as catalogInteractions,
  isOnDeviceIntelligenceAvailable,
  learn,
  loadLearnedEntries,
  lookupDrug,
  lookupSourceTitles,
  makeEntry,
  normalize,
  severityTitles,
  subscribeCatalog,
  timingTitles,
  type DrugInteraction,
  type DrugLookupResult,
} from '@/lib/drugCatalog';
import { commonEffectsOf, seriousEffectsOf, useSideEffectProfile } from '@/lib/drugSideEffects';
import { manufacturerFor, scopeTitles } from '@/lib/drugManufacturers';
import type { MedicationInfo } from '@/lib/model';
import { metrics, useColors } from '@/theme';
import { logAgent } from '@/lib/agentSupervisor';

/** يعيد الرسم عند تغيّر الكتالوج المتعلَّم (اعتماد تعريف ذكي). */
let learnedLoaded = false;
export function useCatalogVersion(): number {
  const [version, setVersion] = useState(0);
  useEffect(() => {
    const unsubscribe = subscribeCatalog(() => setVersion((v) => v + 1));
    if (!learnedLoaded) {
      learnedLoaded = true;
      loadLearnedEntries();
    }
    return unsubscribe;
  }, []);
  return version;
}

/** صف أيقونة + عنوان + قيمة في الطرف الآخر. */
export function FormRow({ icon, title, children }: { icon: IconName; title: string; children: React.ReactNode }) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T style={{ flex: 1 }}>{title}</T>
      <View style={{ alignItems: 'flex-end', maxWidth: '60%' }}>{children}</View>
    </View>
  );
}

/** الملف السريري لدواء واحد: المادة الفعالة وفئتها، التوقيت الحيوي، الملاحظة السريرية، والتداخلات. */
export function ClinicalProfileCard({ info, otherMedicationNames }: { info: MedicationInfo; otherMedicationNames: string[] }) {
  const colors = useColors();
  useCatalogVersion();
  const drug = normalize(info.name);
  const interactions = catalogInteractions(info.name, otherMedicationNames);
  const entry = drug.entry;
  const manufacturer = manufacturerFor(info.name);

  return (
    <Card>
      <CardHeader title="التحليل الدوائي" icon="pulse" tint={colors.primary} />
      {entry ? (
        <View>
          <FormRow icon="flask-outline" title="المادة الفعالة">
            <T weight="semibold" size={14}>{displayIngredient(drug) ?? entry.ingredient}</T>
          </FormRow>
          <Divider />
          <FormRow icon="layers-outline" title="الفئة">
            <T size={14} color={colors.textSecondary}>{drugClassTitles[entry.drugClass]}</T>
          </FormRow>
          <Divider />
          <FormRow icon="time-outline" title="التوقيت الأنسب">
            <T weight="semibold" size={14} color={colors.success}>{timingTitles[entry.timing]}</T>
          </FormRow>
          {manufacturer ? (
            <>
              <Divider />
              <FormRow icon="business-outline" title="الشركة المصنّعة">
                <T weight="semibold" size={14}>{manufacturer.name}</T>
                <T size={11} color={colors.textSecondary}>{scopeTitles[manufacturer.scope]} · {manufacturer.country}</T>
              </FormRow>
            </>
          ) : null}
          {entry.isLearned ? (
            <>
              <Divider />
              <Pressable onPress={() => entry.sourceURL && Linking.openURL(entry.sourceURL).catch(() => undefined)} disabled={!entry.sourceURL} style={{ flexDirection: 'row', gap: 8, alignItems: 'flex-start' }}>
                <Ionicons name={entry.source ? 'shield-checkmark-outline' : 'sparkles'} size={16} color={entry.source ? colors.success : colors.warning} />
                <View style={{ flex: 1, gap: 2 }}>
                  <T size={12} color={entry.source ? colors.textPrimary : colors.warning}>
                    {entry.source ? `تعريف موثّق من ${entry.source}${entry.verifiedAt ? ` (${new Date(entry.verifiedAt).toLocaleDateString('ar')})` : ''}؛ تحقق منه مع الصيدلي.` : 'تعريف معتمد من التعرف الذكي وليس من الكتالوج المدمج؛ تحقق منه مع الصيدلي.'}
                  </T>
                  {entry.sourceURL ? <T size={11} color={colors.tint}>فتح المصدر الرسمي</T> : null}
                  {entry.isClassVerified === false ? <T size={11} color={colors.warning}>الفئة غير محددة؛ لا تُحسب التعارضات.</T> : null}
                </View>
              </Pressable>
            </>
          ) : null}
          <Divider />
          <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', paddingVertical: 6 }}>
            <Ionicons name="medkit-outline" size={18} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
            <T size={13} style={{ flex: 1 }}>{entry.caregiverNote}</T>
          </View>
        </View>
      ) : (
        <View>
          <T size={13} color={colors.textSecondary} style={{ minHeight: 44 }}>
            هذا الدواء ليس في الكتالوج المدمج. يحاول التطبيق التعرف على مادته الفعالة وفئته تلقائياً:
          </T>
          <DrugLookupRow key={info.name} name={info.name} />
        </View>
      )}
      <Divider />
      <SideEffectsSection medicationName={info.name} />
      <Divider />
      <InteractionsList interactions={interactions} emptyText="لا تعارضات معروفة مع الأدوية الحالية." />
    </Card>
  );
}

/**
 * قسم الأعراض الجانبية: الآثار الشائعة وعلامات مراجعة الطبيب كما وردت في نشرة الدواء الرسمية (FDA)، مع رابط النشرة.
 * يُجلب تلقائياً لأدوية المستخدم المجدولة ويُحفظ محلياً (SideEffectsSection في iOS).
 */
function SideEffectsSection({ medicationName }: { medicationName: string }) {
  const colors = useColors();
  const { profile, canLookUp, settled } = useSideEffectProfile(medicationName);
  if (!canLookUp) return null;
  const common = profile ? commonEffectsOf(profile) : [];
  const serious = profile ? seriousEffectsOf(profile) : [];
  return (
    <View style={{ gap: 10 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
        <Ionicons name="medkit" size={16} color={colors.textPrimary} />
        <T weight="semibold" size={14}>الأعراض الجانبية وفق النشرة الرسمية</T>
      </View>
      {profile ? (
        <>
          {common.length === 0 ? (
            <T size={13} color={colors.textSecondary}>لم تذكر النشرة أعراضاً شائعة محددة. اقرأ نشرة العبوة، واسأل الصيدلي.</T>
          ) : (
            <>
              <T size={13} color={colors.textSecondary}>آثار شائعة قد تشعر بها مع هذا الدواء، وغالباً تخفّ مع الأيام:</T>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                {common.map((effect) => (
                  <View key={effect.key} style={{ paddingHorizontal: 10, paddingVertical: 6, borderRadius: 14, backgroundColor: colors.warning + '29' }}>
                    <T size={12} weight="semibold">{effect.titleAr}</T>
                  </View>
                ))}
              </View>
            </>
          )}
          {serious.length > 0 ? (
            <View style={{ gap: 4, marginTop: 4 }}>
              <T size={13} weight="bold" color={colors.alert}>اطلب الطبيب أو الطوارئ فوراً عند:</T>
              {serious.map((warning) => (
                <T key={warning.key} size={13}>• {warning.titleAr}</T>
              ))}
            </View>
          ) : null}
          {profile.sourceURL ? (
            <Pressable onPress={() => Linking.openURL(profile.sourceURL!).catch(() => undefined)} accessibilityRole="link" style={{ flexDirection: 'row', alignItems: 'center', gap: 6, minHeight: 32 }}>
              <Ionicons name="shield-checkmark" size={14} color={colors.success} />
              <T size={12} weight="semibold" color={colors.tint}>المصدر: نشرة {profile.ingredient} (FDA)</T>
            </Pressable>
          ) : null}
          <T size={11} color={colors.textSecondary}>معلومات عامة من النشرة الأمريكية، لا تغني عن الطبيب أو الصيدلي. لا توقف دواءك من نفسك.</T>
        </>
      ) : settled ? (
        <T size={13} color={colors.textSecondary}>لم نجد لهذا الدواء نشرة رسمية في قاعدة FDA، أو تعذّر الاتصال. اقرأ نشرة العبوة أو اسأل الصيدلي.</T>
      ) : (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <ActivityIndicator size="small" />
          <T size={13} color={colors.textSecondary}>جارٍ جلب النشرة الرسمية…</T>
        </View>
      )}
    </View>
  );
}

/** قائمة تعارضات ملوّنة حسب الشدة، مشتركة بين نافذة الإضافة وتفاصيل الدواء. */
export function InteractionsList({ interactions, emptyText = 'لا تعارضات معروفة.' }: { interactions: DrugInteraction[]; emptyText?: string }) {
  const colors = useColors();
  if (!interactions.length) {
    return (
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: 44 }}>
        <Ionicons name="shield-checkmark" size={16} color={colors.success} />
        <T size={13} color={colors.success} style={{ flex: 1 }}>{emptyText}</T>
      </View>
    );
  }
  return (
    <View style={{ gap: 8, paddingVertical: 4 }}>
      {interactions.map((interaction, index) => (
        <InteractionRow key={`${interaction.otherName}-${index}`} interaction={interaction} />
      ))}
    </View>
  );
}

function InteractionRow({ interaction }: { interaction: DrugInteraction }) {
  const colors = useColors();
  const tint = interaction.severity === 'critical' ? colors.alert : interaction.severity === 'moderate' ? colors.warning : colors.appointment;
  return (
    <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start', padding: 10, borderRadius: 12, backgroundColor: tint + '12' }}>
      <View style={{ width: 12, height: 12, borderRadius: 6, backgroundColor: tint, marginTop: 4 }} />
      <View style={{ flex: 1, gap: 3 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          <T weight="semibold" size={14}>مع {interaction.otherName}</T>
          <View style={{ paddingHorizontal: 7, paddingVertical: 2, borderRadius: 10, backgroundColor: tint + '24' }}>
            <T size={10} weight="bold" color={tint}>{severityTitles[interaction.severity]}</T>
          </View>
        </View>
        <T size={13} color={colors.textSecondary}>{interaction.note}</T>
      </View>
    </View>
  );
}

// MARK: - التعرف الذكي (Views/Medications/DrugLookupRow.swift)

type Phase = { kind: 'idle' } | { kind: 'searching' } | { kind: 'found'; result: DrugLookupResult } | { kind: 'failed'; message: string } | { kind: 'dismissed' };

/** يبحث تلقائياً بعد توقف الكتابة عن اسم خارج الكتالوج، ويعرض النتيجة للاعتماد بلمسة. */
export function DrugLookupRow({ name, onLearned }: { name: string; onLearned?: () => void }) {
  const colors = useColors();
  const [phase, setPhase] = useState<Phase>({ kind: 'idle' });
  const controller = useRef<AbortController | null>(null);

  const lookup = async () => {
    controller.current?.abort();
    const current = new AbortController();
    controller.current = current;
    setPhase({ kind: 'searching' });
    try {
      const result = await lookupDrug(name, current.signal);
      if (current.signal.aborted) return;
      setPhase({ kind: 'found', result });
    } catch (error) {
      if (current.signal.aborted) return;
      setPhase({ kind: 'failed', message: (error as Error).message || 'لم نتعرف على هذا الاسم.' });
      logAgent('drugLookup', `تعرف: ${name}`, 'failed', (error as Error).message);
    }
  };

  // الصف يبقى مركّباً أثناء الكتابة (لا key بالاسم حتى لا تُعاد هيكلة الشاشة مع كل حرف فتفقد خانة النص تركيزها)،
  // ويبدأ البحث من جديد بعد توقف الكتابة ويُلغى ما سبقه.
  useEffect(() => {
    setPhase({ kind: 'idle' });
    const timer = setTimeout(() => {
      lookup();
    }, 900);
    return () => {
      clearTimeout(timer);
      controller.current?.abort();
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [name]);

  if (phase.kind === 'idle' || phase.kind === 'dismissed') return null;

  if (phase.kind === 'searching') {
    return (
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
        <ActivityIndicator color={colors.textSecondary} />
        <T size={13} color={colors.textSecondary}>جارٍ التعرف على الدواء…</T>
      </View>
    );
  }

  if (phase.kind === 'failed') {
    const hint =
      !hasLatinLetters(name) && !isOnDeviceIntelligenceAvailable
        ? 'اكتب الاسم بالإنجليزية كما هو مطبوع على العبوة ليتعرف عليه التطبيق، أو تابع الحفظ بالاسم الحالي.'
        : 'تأكد من الإملاء كما على العبوة، أو تابع الحفظ بالاسم الحالي وسيعمل التذكير دون التحليل الدوائي.';
    return (
      <View style={{ gap: 8, paddingVertical: 6 }}>
        <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
          <Ionicons name="help-circle-outline" size={20} color={colors.warning} style={{ width: 24, textAlign: 'center' }} />
          <View style={{ flex: 1, gap: 2 }}>
            <T size={13} weight="semibold">{phase.message}</T>
            <T size={12} color={colors.textSecondary}>{hint}</T>
          </View>
        </View>
        <Pressable onPress={lookup} accessibilityRole="button" style={{ flexDirection: 'row', alignItems: 'center', gap: 6, minHeight: 32, marginStart: 34 }}>
          <Ionicons name="refresh" size={14} color={colors.tint} />
          <T size={12} weight="semibold" color={colors.tint}>إعادة المحاولة</T>
        </Pressable>
      </View>
    );
  }

  const { result } = phase;
  const confidenceTint = result.confidence >= 80 ? colors.success : result.confidence >= 60 ? colors.warning : colors.alert;
  return (
    <View style={{ gap: 10, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.success + '12', borderWidth: 1, borderColor: colors.success + '59', marginVertical: 6 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Ionicons name="globe-outline" size={14} color={colors.textSecondary} />
        <T size={12} color={colors.textSecondary} style={{ flex: 1 }}>تعرّف ذكي عبر {lookupSourceTitles[result.source]}</T>
        <View style={{ paddingHorizontal: 7, paddingVertical: 2, borderRadius: 10, backgroundColor: confidenceTint + '24' }}>
          <T size={10} weight="bold" color={confidenceTint}>ثقة {result.confidence}٪</T>
        </View>
      </View>
      <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
        <Ionicons name="flask-outline" size={18} color={colors.primary} style={{ width: 24, textAlign: 'center' }} />
        <View style={{ flex: 1, gap: 2 }}>
          <T weight="bold" size={14}>{result.arabicIngredient}</T>
          {result.arabicIngredient.toLowerCase() !== result.latinIngredient ? <T size={12} color={colors.textSecondary}>{result.latinIngredient}</T> : null}
          <T size={12} color={colors.textSecondary}>{drugClassTitles[result.drugClass]}</T>
        </View>
      </View>
      {result.arabicBrand || result.strength ? (
        <T size={12} color={colors.textSecondary}>
          {[result.arabicBrand ? `مسجل باسم «${result.arabicBrand}»` : null, result.strength ? `التركيز ${result.strength}` : null, result.dosageForm].filter(Boolean).join(' · ')}
        </T>
      ) : null}
      {!result.isClassVerified ? (
        <T size={12} color={colors.warning}>الفئة الدوائية غير محددة في المصادر الرسمية؛ لن تُحسب التعارضات لهذا الدواء.</T>
      ) : null}
      <T size={11} color={colors.textSecondary}>
        تحقق من مطابقة الاسم العلمي مع ما على العبوة أو اسأل الصيدلي قبل الاعتماد. بعد الاعتماد تعمل التعارضات والجدولة الذكية لهذا الدواء.
      </T>
      <View style={{ flexDirection: 'row', gap: 10 }}>
        <Pressable
          accessibilityRole="button"
          onPress={() => {
            learn(makeEntry(result));
            logAgent('drugLookup', `تعرف: ${name}`, 'accepted', `${result.latinIngredient} · ${lookupSourceTitles[result.source]}`, result.confidence);
            setPhase({ kind: 'dismissed' });
            onLearned?.();
          }}
          style={{ flex: 1, height: metrics.minTouch, borderRadius: 12, backgroundColor: colors.success, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 }}
        >
          <Ionicons name="checkmark-circle" size={16} color="#fff" />
          <T size={14} weight="semibold" color="#fff">اعتماد هذا التعريف</T>
        </Pressable>
        <Pressable
          accessibilityRole="button"
          onPress={() => setPhase({ kind: 'dismissed' })}
          style={{ paddingHorizontal: 12, height: metrics.minTouch, borderRadius: 12, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}
        >
          <T size={14} weight="semibold" color={colors.textSecondary}>ليس هذا الدواء</T>
        </Pressable>
      </View>
    </View>
  );
}

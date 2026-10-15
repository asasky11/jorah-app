import * as Clipboard from 'expo-clipboard';
import { useState, type ReactNode } from 'react';
import { Alert, Image, Modal, Platform, Pressable, ScrollView, Switch, TextInput, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Card, CardHeader, Divider, Field, Ionicons, PrimaryButton, T, type IconName } from '@/components/ui';
import {
  alzheimerRelevantKinds,
  capacity,
  clusterAlternatives,
  clustersInRegion,
  facilityKindIcons,
  facilityKindTitles,
  facilityKinds,
  formatBeds,
  healthCluster,
  healthClusterRegions,
  healthClusterSourceNote,
  isAvailable,
  missingAlzheimerServices,
} from '@/lib/healthClusters';
import { minutesLabel, newID, toArabicDigits, type ChronicCondition, type DailyRoutine, type HospitalRecord } from '@/lib/model';
import { fonts, metrics, useColors } from '@/theme';

/** أيقونات الأمراض المزمنة (ChronicCondition.symbolName في iOS). */
export const conditionIcons: Record<ChronicCondition, IconName> = {
  diabetes: 'water',
  hypertension: 'pulse',
  heart: 'heart',
  asthma: 'fitness',
  kidney: 'flask',
  thyroid: 'ellipse',
  cholesterol: 'trending-up',
  alzheimer: 'extension-puzzle',
};

/** صورة الملف أو أيقونة بديلة داخل دائرة (ProfileAvatar في iOS). */
export function ProfileAvatar({ photoData, size }: { photoData?: string | null; size: number }) {
  const colors = useColors();
  const uri = typeof photoData === 'string' && photoData.length > 0 ? `data:image/jpeg;base64,${photoData}` : null;
  return (
    <View
      style={{
        width: size,
        height: size,
        borderRadius: size / 2,
        overflow: 'hidden',
        borderWidth: 1.5,
        borderColor: colors.tint + '4D',
        backgroundColor: colors.tint + '24',
        alignItems: 'center',
        justifyContent: 'center',
      }}
    >
      {uri ? <Image source={{ uri }} style={{ width: size, height: size }} /> : <Ionicons name="person" size={size * 0.42} color={colors.tint} />}
    </View>
  );
}

/** صف نموذج: أيقونة وعنوان وقيمة/عنصر في الطرف الآخر. */
export function FormRow({ icon, title, children, onPress }: { icon: IconName; title: string; children?: ReactNode; onPress?: () => void }) {
  const colors = useColors();
  const content = (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
      <Ionicons name={icon} size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <T size={15} style={{ flex: 1 }}>
        {title}
      </T>
      {children}
    </View>
  );
  if (!onPress) return content;
  return (
    <Pressable accessibilityRole="button" onPress={onPress} style={({ pressed }) => ({ opacity: pressed ? 0.7 : 1 })}>
      {content}
    </Pressable>
  );
}

/** مفتاح تبديل بأيقونة وعنوان ووصف اختياري (SettingToggle في iOS). */
export function SettingToggle({
  icon,
  title,
  subtitle,
  value,
  onChange,
  tint,
  disabled,
}: {
  icon: IconName;
  title: string;
  subtitle?: string;
  value: boolean;
  onChange: (next: boolean) => void;
  tint?: string;
  disabled?: boolean;
}) {
  const colors = useColors();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch, opacity: disabled ? 0.5 : 1 }}>
      <Ionicons name={icon} size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
      <View style={{ flex: 1, gap: 2 }}>
        <T size={15} weight="semibold">
          {title}
        </T>
        {subtitle ? (
          <T size={12} color={colors.textSecondary}>
            {subtitle}
          </T>
        ) : null}
      </View>
      <Switch value={value} onValueChange={onChange} disabled={disabled} trackColor={{ true: tint ?? colors.success, false: colors.separator }} thumbColor="#fff" />
    </View>
  );
}

/** صف رابط بأيقونة وعنوان وقيمة وسهم (SettingLinkRow في iOS). */
export function LinkRow({ icon, title, value, onPress, tint }: { icon: IconName; title: string; value?: string | null; onPress: () => void; tint?: string }) {
  const colors = useColors();
  return (
    <Pressable accessibilityRole="button" onPress={onPress} style={({ pressed }) => ({ opacity: pressed ? 0.7 : 1 })}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
        <Ionicons name={icon} size={20} color={tint ?? colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
        <T size={15} weight="semibold" style={{ flex: 1 }}>
          {title}
        </T>
        {value ? (
          <T size={14} weight="semibold" color={colors.warning}>
            {value}
          </T>
        ) : null}
        <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
      </View>
    </Pressable>
  );
}

/** نافذة وسطية برأس وعنوان وزر إغلاق (CenteredModal + ModalHeader في iOS). */
export function CenteredModal({ visible, title, onDismiss, children }: { visible: boolean; title: string; onDismiss: () => void; children: ReactNode }) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onDismiss}>
      <View style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', justifyContent: 'center', padding: metrics.screenMargin, paddingTop: insets.top + 16, paddingBottom: insets.bottom + 16, direction: 'rtl' }}>
        <Pressable style={{ position: 'absolute', top: 0, bottom: 0, left: 0, right: 0 }} onPress={onDismiss} accessibilityLabel="إغلاق" />
        <View style={{ backgroundColor: colors.background, borderRadius: metrics.cardRadius, maxHeight: '100%', overflow: 'hidden' }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', paddingHorizontal: 12, paddingTop: 10, gap: 8 }}>
            <Pressable onPress={onDismiss} accessibilityLabel="إغلاق" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="close" size={24} color={colors.textPrimary} />
            </Pressable>
            <T weight="bold" size={17} style={{ flex: 1 }}>
              {title}
            </T>
          </View>
          <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing }}>
            {children}
          </ScrollView>
        </View>
      </View>
    </Modal>
  );
}

export function confirm(title: string, message: string, confirmTitle: string, onConfirm: () => void, destructive = false) {
  if (Platform.OS === 'web') {
    if (window.confirm(`${title}\n${message}`)) onConfirm();
    return;
  }
  Alert.alert(title, message, [
    { text: 'تراجع', style: 'cancel' },
    { text: confirmTitle, style: destructive ? 'destructive' : 'default', onPress: onConfirm },
  ]);
}

// MARK: - منتقي الوقت (داخل التطبيق)

function Stepper({ value, onChange, min, max, step, format }: { value: number; onChange: (next: number) => void; min: number; max: number; step: number; format: (v: number) => string }) {
  const colors = useColors();
  const change = (delta: number) => {
    let next = value + delta;
    if (next > max) next = min;
    if (next < min) next = max;
    onChange(next);
  };
  return (
    <View style={{ alignItems: 'center', gap: 6 }}>
      <Pressable onPress={() => change(step)} accessibilityLabel="زيادة" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name="chevron-up" size={24} color={colors.tint} />
      </Pressable>
      <T weight="bold" size={30} style={{ minWidth: 64 }} center>
        {format(value)}
      </T>
      <Pressable onPress={() => change(-step)} accessibilityLabel="إنقاص" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name="chevron-down" size={24} color={colors.tint} />
      </Pressable>
    </View>
  );
}

const pad = (v: number) => toArabicDigits(String(v).padStart(2, '0'));

/** منتقي وقت يومي (ساعة ودقيقة) بالدقائق من منتصف الليل. */
export function TimePickerModal({ visible, title, minutes, onDismiss, onSave }: { visible: boolean; title: string; minutes: number; onDismiss: () => void; onSave: (minutes: number) => void }) {
  return (
    <CenteredModal visible={visible} title={title} onDismiss={onDismiss}>
      {visible && <TimePickerBody minutes={minutes} onSave={onSave} />}
    </CenteredModal>
  );
}

function TimePickerBody({ minutes, onSave }: { minutes: number; onSave: (minutes: number) => void }) {
  const colors = useColors();
  const [hour, setHour] = useState(Math.floor(minutes / 60));
  const [minute, setMinute] = useState(minutes % 60);
  return (
    <>
      <View style={{ flexDirection: 'row', justifyContent: 'center', alignItems: 'center', gap: 12 }}>
        <Stepper value={hour} onChange={setHour} min={0} max={23} step={1} format={pad} />
        <T weight="bold" size={30}>
          :
        </T>
        <Stepper value={minute} onChange={setMinute} min={0} max={55} step={5} format={pad} />
      </View>
      <T size={14} color={colors.textSecondary} center>
        {minutesLabel(hour * 60 + minute)}
      </T>
      <PrimaryButton title="حفظ" icon="checkmark" onPress={() => onSave(hour * 60 + minute)} />
    </>
  );
}

/** منتقي تاريخ (يوم/شهر/سنة) داخل التطبيق. */
export function DatePickerModal({ visible, title, date, onDismiss, onSave, minYear }: { visible: boolean; title: string; date: Date; onDismiss: () => void; onSave: (date: Date) => void; minYear?: number }) {
  return (
    <CenteredModal visible={visible} title={title} onDismiss={onDismiss}>
      {visible && <DatePickerBody date={date} onSave={onSave} minYear={minYear} />}
    </CenteredModal>
  );
}

function DatePickerBody({ date, onSave, minYear }: { date: Date; onSave: (date: Date) => void; minYear?: number }) {
  const colors = useColors();
  const now = new Date();
  const [year, setYear] = useState(date.getFullYear());
  const [month, setMonth] = useState(date.getMonth() + 1);
  const [day, setDay] = useState(date.getDate());
  const daysInMonth = new Date(year, month, 0).getDate();
  const safeDay = Math.min(day, daysInMonth);
  const result = new Date(year, month - 1, safeDay);
  const monthName = (m: number) => new Date(2000, m - 1, 1).toLocaleDateString('ar', { month: 'long' });
  return (
    <>
      <View style={{ flexDirection: 'row', justifyContent: 'center', alignItems: 'center', gap: 10 }}>
        <View style={{ alignItems: 'center' }}>
          <T size={12} color={colors.textSecondary}>اليوم</T>
          <Stepper value={safeDay} onChange={setDay} min={1} max={daysInMonth} step={1} format={(v) => toArabicDigits(v)} />
        </View>
        <View style={{ alignItems: 'center' }}>
          <T size={12} color={colors.textSecondary}>الشهر</T>
          <Stepper value={month} onChange={setMonth} min={1} max={12} step={1} format={monthName} />
        </View>
        <View style={{ alignItems: 'center' }}>
          <T size={12} color={colors.textSecondary}>السنة</T>
          <Stepper value={year} onChange={setYear} min={minYear ?? now.getFullYear() - 110} max={now.getFullYear()} step={1} format={(v) => toArabicDigits(v)} />
        </View>
      </View>
      <T size={14} color={colors.textSecondary} center>
        {result.toLocaleDateString('ar', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })}
      </T>
      <PrimaryButton title="حفظ" icon="checkmark" disabled={result > now} onPress={() => onSave(result)} />
    </>
  );
}

// MARK: - روتين اليوم (DailyRoutineCard)

const routineRows: { key: keyof DailyRoutine; icon: IconName; title: string }[] = [
  { key: 'wakeMinutes', icon: 'alarm', title: 'الاستيقاظ' },
  { key: 'breakfastMinutes', icon: 'cafe', title: 'الإفطار' },
  { key: 'lunchMinutes', icon: 'restaurant', title: 'الغداء' },
  { key: 'dinnerMinutes', icon: 'moon', title: 'العشاء' },
  { key: 'bedtimeMinutes', icon: 'bed', title: 'النوم' },
];

export function DailyRoutineCard({ routine, onChange }: { routine: DailyRoutine; onChange: (routine: DailyRoutine) => void }) {
  const colors = useColors();
  const [editing, setEditing] = useState<(typeof routineRows)[number] | null>(null);
  return (
    <Card>
      <CardHeader title="روتين اليوم" icon="sunny" tint={colors.warning} />
      <T size={13} color={colors.textSecondary} style={{ marginBottom: 6 }}>
        تُقترح أوقات الجرعات الجديدة تلقائياً حول هذه الأوقات (قبل الإفطار، مع العشاء، قبل النوم).
      </T>
      {routineRows.map((row, index) => (
        <View key={row.key}>
          {index > 0 && <Divider />}
          <FormRow icon={row.icon} title={row.title} onPress={() => setEditing(row)}>
            <View style={{ paddingHorizontal: 12, height: 34, borderRadius: 10, backgroundColor: colors.field, justifyContent: 'center' }}>
              <T weight="semibold" size={14}>
                {minutesLabel(routine[row.key])}
              </T>
            </View>
          </FormRow>
        </View>
      ))}
      <TimePickerModal
        visible={editing !== null}
        title={editing?.title ?? ''}
        minutes={editing ? routine[editing.key] : 0}
        onDismiss={() => setEditing(null)}
        onSave={(minutes) => {
          if (editing) onChange({ ...routine, [editing.key]: minutes });
          setEditing(null);
        }}
      />
    </Card>
  );
}

// MARK: - التجمع الصحي (HealthClusterCard)

export function HealthClusterCard({ selectedID, highlightsAlzheimer, onSelect }: { selectedID: string | null | undefined; highlightsAlzheimer: boolean; onSelect: (id: string | null) => void }) {
  const colors = useColors();
  const [picking, setPicking] = useState(false);
  const [region, setRegion] = useState<string | null>(null);
  const cluster = healthCluster(selectedID);
  const kinds = highlightsAlzheimer ? alzheimerRelevantKinds : facilityKinds;
  const missing = cluster && highlightsAlzheimer ? missingAlzheimerServices(cluster).filter((kind) => kind !== 'general') : [];

  return (
    <Card>
      <CardHeader title="تجمعي الصحي" icon="business" tint={colors.appointment} />
      <Pressable accessibilityRole="button" accessibilityLabel="التجمع الصحي" accessibilityValue={{ text: cluster?.nameAr ?? 'غير محدد' }} onPress={() => setPicking(true)}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
          <Ionicons name="location" size={20} color={colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
          <View style={{ flex: 1, gap: 2 }}>
            <T size={15} weight={cluster ? 'semibold' : 'regular'} color={cluster ? colors.textPrimary : colors.textSecondary}>
              {cluster?.nameAr ?? 'اختر التجمع الصحي'}
            </T>
            {cluster && (
              <T size={12} color={colors.textSecondary}>
                {cluster.region} • {toArabicDigits(cluster.total.hospitals)} مستشفى و{formatBeds(cluster.total.beds)} سرير
              </T>
            )}
          </View>
          <Ionicons name="chevron-expand" size={16} color={colors.textSecondary} />
        </View>
      </Pressable>

      {cluster ? (
        <>
          <Divider />
          {kinds.map((kind, index) => {
            const cap = capacity(cluster, kind);
            const available = isAvailable(cap);
            return (
              <View key={kind}>
                {index > 0 && <Divider />}
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
                  <Ionicons name={facilityKindIcons[kind]} size={20} color={available ? colors.appointment : colors.textSecondary} style={{ width: 24, textAlign: 'center' }} />
                  <T size={15} style={{ flex: 1 }}>
                    {facilityKindTitles[kind]}
                  </T>
                  {available ? (
                    <T size={13} weight="semibold">
                      {toArabicDigits(cap.hospitals)} مستشفى • {formatBeds(cap.beds)} سرير
                    </T>
                  ) : (
                    <T size={12} weight="semibold" color={colors.warning}>
                      غير متوفر في التجمع
                    </T>
                  )}
                </View>
              </View>
            );
          })}
          {missing.length > 0 && (
            <>
              <Divider />
              <View style={{ padding: 10, borderRadius: 12, backgroundColor: colors.warning + '14', gap: 10 }}>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                  <Ionicons name="bulb" size={14} color={colors.warning} />
                  <T size={12} weight="semibold" color={colors.warning}>
                    لمقدم رعاية مريض الزهايمر
                  </T>
                </View>
                {missing.map((kind) => {
                  const alternatives = clusterAlternatives(cluster, kind);
                  return (
                    <View key={kind} style={{ gap: 3 }}>
                      <T size={13} weight="semibold">
                        لا يوجد مستشفى {facilityKindTitles[kind]} في تجمعك.
                      </T>
                      <T size={12} color={colors.textSecondary}>
                        {alternatives.length === 0
                          ? 'اسأل طبيب الأسرة عن التحويل عبر «صحتي».'
                          : 'أقرب تجمعات توفره: ' +
                            alternatives.map((alt) => `${alt.nameAr} (${formatBeds(capacity(alt, kind).beds)} سرير)`).join('، ') +
                            '. اطلب التحويل عبر طبيب الأسرة.'}
                      </T>
                    </View>
                  );
                })}
              </View>
            </>
          )}
          <T size={11} color={colors.textSecondary} style={{ marginTop: 8 }}>
            {healthClusterSourceNote}
          </T>
        </>
      ) : (
        <T size={13} color={colors.textSecondary} style={{ marginTop: 6 }}>
          اختر التجمع الصحي الذي تراجع مستشفياته ليعرض التطبيق توفر الرعاية طويلة الأمد والنفسية والتأهيلية عند التخطيط للمواعيد.
        </T>
      )}

      <CenteredModal
        visible={picking}
        title={region ?? 'التجمع الصحي'}
        onDismiss={() => {
          if (region) setRegion(null);
          else setPicking(false);
        }}
      >
        {region === null ? (
          <>
            {healthClusterRegions.map((item) => {
              const list = clustersInRegion(item);
              const only = list.length === 1 ? list[0] : null;
              return (
                <Pressable
                  key={item}
                  accessibilityRole="button"
                  onPress={() => {
                    if (only) {
                      onSelect(only.id);
                      setPicking(false);
                    } else setRegion(item);
                  }}
                  style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 48, paddingHorizontal: 12, borderRadius: metrics.innerRadius, backgroundColor: pressed ? colors.field : 'transparent' })}
                >
                  <T size={15} weight="semibold" style={{ flex: 1 }}>
                    {only ? only.nameAr : item}
                  </T>
                  {only && only.id === selectedID ? <Ionicons name="checkmark" size={18} color={colors.success} /> : null}
                  {!only && <Ionicons name="chevron-back" size={16} color={colors.textSecondary} />}
                </Pressable>
              );
            })}
            {selectedID ? (
              <Pressable
                accessibilityRole="button"
                onPress={() => {
                  onSelect(null);
                  setPicking(false);
                }}
                style={{ minHeight: 48, paddingHorizontal: 12, justifyContent: 'center' }}
              >
                <T size={15} weight="semibold" color={colors.alert}>
                  إزالة التحديد
                </T>
              </Pressable>
            ) : null}
          </>
        ) : (
          clustersInRegion(region).map((option) => (
            <Pressable
              key={option.id}
              accessibilityRole="button"
              onPress={() => {
                onSelect(option.id);
                setRegion(null);
                setPicking(false);
              }}
              style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 48, paddingHorizontal: 12, borderRadius: metrics.innerRadius, backgroundColor: pressed ? colors.field : 'transparent' })}
            >
              <T size={15} weight="semibold" style={{ flex: 1 }}>
                {option.nameAr}
              </T>
              {option.id === selectedID ? <Ionicons name="checkmark" size={18} color={colors.success} /> : null}
            </Pressable>
          ))
        )}
      </CenteredModal>
    </Card>
  );
}

// MARK: - الملفات الطبية (HospitalRecordsCard)

export function HospitalRecordsCard({ records, onChange }: { records: HospitalRecord[]; onChange: (records: HospitalRecord[]) => void }) {
  const colors = useColors();
  const [copiedID, setCopiedID] = useState<string | null>(null);
  const [editor, setEditor] = useState<{ existing: HospitalRecord | null } | null>(null);

  const copy = async (record: HospitalRecord) => {
    await Clipboard.setStringAsync(record.fileNumber);
    setCopiedID(record.id);
    setTimeout(() => setCopiedID((current) => (current === record.id ? null : current)), 2000);
  };

  return (
    <Card>
      <CardHeader title="ملفاتي الطبية" icon="folder-open" tint={colors.appointment} />
      {records.length === 0 ? (
        <T size={13} color={colors.textSecondary} style={{ marginBottom: 6 }}>
          أضف رقم ملفك الطبي في كل مستشفى تراجعه ليظهر مع مواعيدك ويسهل ذكره في الاستقبال.
        </T>
      ) : (
        <>
          {records.map((record, index) => (
            <View key={record.id}>
              {index > 0 && <Divider />}
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, paddingVertical: 4 }}>
                <Pressable accessibilityRole="button" accessibilityHint="تعديل الملف الطبي" onPress={() => setEditor({ existing: record })} style={{ flex: 1, flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: metrics.minTouch }}>
                  <Ionicons name="business-outline" size={20} color={colors.appointment} style={{ width: 24, textAlign: 'center' }} />
                  <View style={{ flex: 1, gap: 2 }}>
                    <T size={14} weight="semibold">
                      {record.hospitalName}
                    </T>
                    <T size={13} color={colors.textSecondary}>
                      رقم الملف: {record.fileNumber}
                    </T>
                    {record.notes ? (
                      <T size={12} color={colors.textSecondary} numberOfLines={1}>
                        {record.notes}
                      </T>
                    ) : null}
                  </View>
                </Pressable>
                <Pressable accessibilityLabel={copiedID === record.id ? 'تم نسخ رقم الملف' : 'نسخ رقم الملف'} onPress={() => copy(record)} style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
                  <Ionicons name={copiedID === record.id ? 'checkmark-circle' : 'copy-outline'} size={20} color={copiedID === record.id ? colors.success : colors.textSecondary} />
                </Pressable>
              </View>
            </View>
          ))}
          <Divider />
        </>
      )}
      <Pressable accessibilityRole="button" onPress={() => setEditor({ existing: null })} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: metrics.minTouch }}>
        <Ionicons name="add-circle" size={20} color={colors.tint} />
        <T size={14} weight="semibold" color={colors.tint}>
          إضافة ملف طبي
        </T>
      </Pressable>

      {editor && (
        <HospitalRecordEditor
          existing={editor.existing}
          onDismiss={() => setEditor(null)}
          onSave={(record) => {
            onChange(records.some((r) => r.id === record.id) ? records.map((r) => (r.id === record.id ? record : r)) : [...records, record]);
            setEditor(null);
          }}
          onDelete={
            editor.existing
              ? () => {
                  onChange(records.filter((r) => r.id !== editor.existing?.id));
                  setEditor(null);
                }
              : undefined
          }
        />
      )}
    </Card>
  );
}

function HospitalRecordEditor({ existing, onSave, onDelete, onDismiss }: { existing: HospitalRecord | null; onSave: (record: HospitalRecord) => void; onDelete?: () => void; onDismiss: () => void }) {
  const colors = useColors();
  const [draft, setDraft] = useState<HospitalRecord>(existing ?? { id: newID(), hospitalName: '', fileNumber: '', notes: '' });
  const isValid = draft.hospitalName.trim().length > 0 && draft.fileNumber.trim().length > 0;
  return (
    <CenteredModal visible title={existing ? 'تعديل الملف الطبي' : 'إضافة ملف طبي'} onDismiss={onDismiss}>
      <Card>
        <CardHeader title="بيانات الملف" icon="folder-open" tint={colors.appointment} />
        <Field icon="business-outline" placeholder="اسم المستشفى أو المركز الصحي" value={draft.hospitalName} onChangeText={(hospitalName) => setDraft({ ...draft, hospitalName })} />
        <Divider />
        <Field icon="keypad-outline" placeholder="رقم الملف الطبي" value={draft.fileNumber} onChangeText={(fileNumber) => setDraft({ ...draft, fileNumber })} keyboardType="numbers-and-punctuation" />
        <Divider />
        <Field icon="document-text-outline" placeholder="ملاحظة (العيادة أو الطبيب المتابع) اختياري" value={draft.notes} onChangeText={(notes) => setDraft({ ...draft, notes })} />
      </Card>
      <T size={13} color={colors.textSecondary}>
        يظهر رقم الملف مع كل موعد تربطه بهذا المستشفى، ويمكنك نسخه عند الحجز أو في الاستقبال.
      </T>
      {onDelete && (
        <Pressable
          accessibilityRole="button"
          onPress={() => confirm('حذف الملف الطبي؟', 'ستبقى مواعيدك كما هي، لكن لن يظهر معها رقم هذا الملف.', 'حذف', onDelete, true)}
          style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8, minHeight: metrics.minTouch }}
        >
          <Ionicons name="trash-outline" size={18} color={colors.alert} />
          <T size={14} weight="semibold" color={colors.alert}>
            حذف هذا الملف
          </T>
        </Pressable>
      )}
      <PrimaryButton
        title={existing ? 'حفظ التعديلات' : 'حفظ الملف'}
        icon="checkmark"
        disabled={!isValid}
        onPress={() => onSave({ ...draft, hospitalName: draft.hospitalName.trim(), fileNumber: draft.fileNumber.trim(), notes: draft.notes.trim() })}
      />
    </CenteredModal>
  );
}

/** حقل نص متعدد الأسطر بنفس مظهر Field. */
export function MultilineField({ icon, value, onChangeText, placeholder }: { icon: IconName; value: string; onChangeText: (text: string) => void; placeholder: string }) {
  const colors = useColors();
  return (
    <View style={{ minHeight: 80, borderRadius: metrics.innerRadius, backgroundColor: colors.field, flexDirection: 'row', paddingHorizontal: 14, paddingVertical: 12, gap: 10 }}>
      <Ionicons name={icon} size={20} color={colors.textSecondary} />
      <TextInput
        multiline
        value={value}
        onChangeText={onChangeText}
        placeholder={placeholder}
        placeholderTextColor={colors.textSecondary}
        style={{ flex: 1, fontFamily: fonts.regular, fontSize: 15, color: colors.textPrimary, textAlignVertical: 'top', paddingTop: 0 }}
      />
    </View>
  );
}

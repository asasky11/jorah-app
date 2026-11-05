import { useState } from 'react';
import { Modal, Pressable, ScrollView, TextInput, View } from 'react-native';

import { Card, Chip, Divider, Ionicons, PrimaryButton, ProgressRing, T } from '@/components/ui';
import { HYDRATION_DAILY_GOAL_ML, hydrationPresets, hydrationSummary, hydrationTipOfTheDay, suggestedHydrationTarget, useHydrationLog, type HydrationSummary } from '@/lib/hydration';
import { formatTime, toArabicDigits } from '@/lib/model';
import { fonts, metrics, useColors } from '@/theme';

/**
 * بطاقة شرب الماء (HydrationCard): حلقة تقدّم بالمليلتر مقابل الهدف اليومي، زر «إضافة ماء» يفتح قائمة
 * الأكواب والقوارير أو كمية مخصّصة، زر التراجع عن آخر كمية، ونصيحة اليوم. النقر على الحلقة يفتح إحصائية اليوم.
 */
export function HydrationCard({ owner }: { owner: string | null }) {
  const colors = useColors();
  const hydration = useHydrationLog(owner);
  const [sheet, setSheet] = useState<'none' | 'presets' | 'custom' | 'stats'>('none');
  const [custom, setCustom] = useState('');
  const [period, setPeriod] = useState<1 | 7 | 30>(1);
  const progress = hydration.goalML ? Math.min(1, hydration.mlToday / hydration.goalML) : 0;

  const addCustom = () => {
    const ml = Number(custom.replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d))));
    if (ml > 0) hydration.logAmount(ml);
    setCustom('');
    setSheet('none');
  };

  return (
    <Card style={{ gap: 12 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        <Pressable onPress={() => setSheet('stats')} accessibilityRole="button" accessibilityHint="يفتح إحصائية شرب الماء اليوم" style={{ flexDirection: 'row', alignItems: 'center', gap: 12, flex: 1 }}>
          <ProgressRing progress={progress} size={52} color={colors.appointment}>
            <Ionicons name="water" size={18} color={colors.appointment} />
          </ProgressRing>
          <View style={{ flex: 1, gap: 2 }}>
            <T weight="semibold" size={14}>
              شرب الماء
            </T>
            <T size={12} color={colors.textSecondary}>
              {toArabicDigits(hydration.mlToday)} من {toArabicDigits(hydration.goalML)} مل اليوم
            </T>
          </View>
        </Pressable>
        {hydration.lastLoggedAmount !== null && (
          <Pressable onPress={hydration.undoLast} accessibilityLabel="التراجع عن آخر كمية" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="remove-circle-outline" size={22} color={colors.textSecondary} />
          </Pressable>
        )}
        <Pressable
          onPress={() => setSheet('presets')}
          accessibilityRole="button"
          accessibilityHint="يفتح قائمة لتسجيل كوب أو قارورة ماء أو كمية مخصّصة"
          style={({ pressed }) => ({ height: 36, paddingHorizontal: 14, borderRadius: 18, backgroundColor: colors.appointment, flexDirection: 'row', alignItems: 'center', gap: 6, opacity: pressed ? 0.85 : 1 })}
        >
          <Ionicons name="water" size={15} color="#fff" />
          <T weight="bold" size={13} color="#fff">
            إضافة ماء
          </T>
        </Pressable>
      </View>

      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8, padding: 10, borderRadius: metrics.innerRadius, backgroundColor: colors.appointment + '12' }}>
        <Ionicons name="bulb" size={16} color={colors.appointment} style={{ marginTop: 2 }} />
        <T size={12} color={colors.textPrimary} style={{ flex: 1 }}>
          {hydrationTipOfTheDay()}
        </T>
      </View>

      <Modal visible={sheet !== 'none'} transparent animationType="fade" onRequestClose={() => setSheet('none')}>
        <Pressable onPress={() => setSheet('none')} style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', justifyContent: 'center', padding: metrics.screenMargin }}>
          <Pressable onPress={() => {}}>
            <Card style={{ gap: 12, maxHeight: 520 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center' }}>
                <T weight="bold" size={17} style={{ flex: 1 }}>
                  {sheet === 'presets' ? 'إضافة ماء' : sheet === 'custom' ? 'كمية أخرى' : 'إحصائية شرب الماء'}
                </T>
                <Pressable onPress={() => setSheet('none')} accessibilityLabel="إغلاق" style={{ width: 36, height: 36, alignItems: 'center', justifyContent: 'center' }}>
                  <Ionicons name="close" size={22} color={colors.textSecondary} />
                </Pressable>
              </View>

              {sheet === 'presets' && (
                <View>
                  {hydrationPresets.map((preset) => (
                    <Pressable
                      key={preset.ml}
                      onPress={() => {
                        hydration.logAmount(preset.ml);
                        setSheet('none');
                      }}
                      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 46, paddingHorizontal: 6, borderRadius: 10, backgroundColor: pressed ? colors.field : 'transparent' })}
                    >
                      <Ionicons name="water" size={16} color={colors.appointment} />
                      <T size={15} style={{ flex: 1 }}>
                        {preset.title} · {toArabicDigits(preset.ml)} مل
                      </T>
                    </Pressable>
                  ))}
                  <Pressable onPress={() => setSheet('custom')} style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 10, minHeight: 46, paddingHorizontal: 6, borderRadius: 10, backgroundColor: pressed ? colors.field : 'transparent' })}>
                    <Ionicons name="pencil" size={16} color={colors.textSecondary} />
                    <T size={15}>كمية أخرى…</T>
                  </Pressable>
                </View>
              )}

              {sheet === 'custom' && (
                <View style={{ gap: 14 }}>
                  <T size={13} color={colors.textSecondary} center>
                    اكتب مقدار الماء الذي شربته بالمليلتر، مثل قارورة ٣٣٠ مل.
                  </T>
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, height: 56, paddingHorizontal: 14, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
                    <TextInput
                      autoFocus
                      value={custom}
                      onChangeText={(t) => setCustom(t.replace(/[^0-9٠-٩]/g, ''))}
                      keyboardType="number-pad"
                      placeholder="٣٣٠"
                      placeholderTextColor={colors.textSecondary}
                      style={{ flex: 1, fontFamily: fonts.bold, fontSize: 26, color: colors.textPrimary, textAlign: 'center' }}
                    />
                    <T weight="semibold" color={colors.textSecondary}>
                      مل
                    </T>
                  </View>
                  <PrimaryButton title="إضافة" icon="water" tint={colors.appointment} height={50} disabled={!custom} onPress={addCustom} />
                </View>
              )}

              {sheet === 'stats' && (
                <View style={{ flexDirection: 'row', gap: 8 }}>
                  {([[1, 'اليوم'], [7, '٧ أيام'], [30, '٣٠ يوماً']] as const).map(([value, title]) => (
                    <Chip key={value} title={title} selected={period === value} onPress={() => setPeriod(value)} tint={colors.appointment} />
                  ))}
                </View>
              )}

              {sheet === 'stats' && period !== 1 && (
                <ScrollView contentContainerStyle={{ gap: 12 }}>
                  <PeriodStats summary={hydrationSummary(hydration.history, hydration.mlToday, period)} suggestedTarget={suggestedHydrationTarget(hydration.history)} showsDayLabels={period === 7} />
                </ScrollView>
              )}

              {sheet === 'stats' && period === 1 && (
                <ScrollView contentContainerStyle={{ gap: 12 }}>
                  <View style={{ alignItems: 'center', gap: 6, padding: metrics.cardPadding, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
                    <T weight="bold" size={30}>
                      {toArabicDigits(hydration.mlToday)} مل
                    </T>
                    <T size={13} color={colors.textSecondary}>
                      من هدف {toArabicDigits(hydration.goalML)} مل اليوم · {toArabicDigits(Math.round(progress * 100))}٪
                    </T>
                    <View style={{ height: 6, width: '100%', borderRadius: 3, backgroundColor: colors.separator, overflow: 'hidden' }}>
                      <View style={{ height: 6, width: `${Math.round(progress * 100)}%`, backgroundColor: colors.appointment }} />
                    </View>
                  </View>
                  {hydration.entries.length === 0 ? (
                    <T size={13} color={colors.textSecondary} center style={{ paddingVertical: 20 }}>
                      لم تُسجَّل أي كمية اليوم بعد.
                    </T>
                  ) : (
                    [...hydration.entries].reverse().map((entry, index, list) => (
                      <View key={entry.id}>
                        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: 44 }}>
                          <View style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: colors.appointment, alignItems: 'center', justifyContent: 'center' }}>
                            <Ionicons name="water" size={15} color="#fff" />
                          </View>
                          <View style={{ flex: 1 }}>
                            <T weight="semibold" size={14}>
                              {toArabicDigits(entry.amountML)} مل
                            </T>
                            <T size={12} color={colors.textSecondary}>
                              {formatTime(new Date(entry.loggedAt))}
                            </T>
                          </View>
                          <Pressable onPress={() => hydration.removeEntry(entry.id)} accessibilityLabel="حذف هذه الكمية" style={{ width: 40, height: 40, alignItems: 'center', justifyContent: 'center' }}>
                            <Ionicons name="trash-outline" size={18} color={colors.alert} />
                          </Pressable>
                        </View>
                        {index < list.length - 1 && <Divider />}
                      </View>
                    ))
                  )}
                </ScrollView>
              )}
            </Card>
          </Pressable>
        </Pressable>
      </Modal>
    </Card>
  );
}

/** إحصاء فترة سابقة: ملخص (المتوسط، أيام بلوغ الهدف، أفضل يوم)، أعمدة يومية مقابل الهدف، واقتراح كمية (HydrationPeriodView في iOS). */
function PeriodStats({ summary, suggestedTarget, showsDayLabels }: { summary: HydrationSummary; suggestedTarget: number | null; showsDayLabels: boolean }) {
  const colors = useColors();
  const chartMax = Math.max(HYDRATION_DAILY_GOAL_ML, ...summary.days.map((day) => day.totalML));
  const barArea = 110;
  const tile = (title: string, value: string, unit: string) => (
    <View style={{ flex: 1, alignItems: 'center', paddingVertical: 12, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
      <T weight="bold" size={18} numberOfLines={1} adjustsFontSizeToFit>{value}</T>
      <T size={10} color={colors.textSecondary}>{unit}</T>
      <T size={12} weight="semibold" color={colors.textSecondary}>{title}</T>
    </View>
  );
  return (
    <View style={{ gap: 12 }}>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        {tile('متوسط يومي', summary.loggedDays === 0 ? '—' : toArabicDigits(summary.averageML), 'مل')}
        {tile('بلغتَ الهدف', toArabicDigits(summary.daysMetGoal), 'يوماً')}
        {tile('أفضل يوم', summary.best ? toArabicDigits(summary.best.totalML) : '—', 'مل')}
      </View>

      <View style={{ gap: 8, padding: metrics.cardPadding, borderRadius: metrics.innerRadius, backgroundColor: colors.field }}>
        <T weight="semibold" size={14}>ما شربته كل يوم</T>
        <View style={{ height: barArea + (showsDayLabels ? 24 : 4), flexDirection: 'row', alignItems: 'flex-end', gap: showsDayLabels ? 8 : 2 }}>
          {/* خط الهدف اليومي. */}
          <View style={{ position: 'absolute', left: 0, right: 0, top: barArea * (1 - HYDRATION_DAILY_GOAL_ML / chartMax), height: 1, backgroundColor: colors.success + '80' }} />
          {summary.days.map((day) => (
            <View key={day.day} style={{ flex: 1, alignItems: 'center', gap: 4 }} accessible accessibilityLabel={`${day.day}، ${day.totalML} مل`}>
              <View
                style={{
                  width: '100%',
                  height: Math.max(4, (barArea * day.totalML) / chartMax),
                  borderRadius: 6,
                  backgroundColor: day.totalML >= HYDRATION_DAILY_GOAL_ML ? colors.success : colors.appointment,
                  opacity: day.totalML === 0 ? 0.25 : 1,
                }}
              />
              {showsDayLabels ? <T size={10} color={colors.textSecondary}>{new Date(`${day.day}T12:00:00`).toLocaleDateString('ar', { weekday: 'narrow' })}</T> : null}
            </View>
          ))}
        </View>
        <T size={11} color={colors.textSecondary}>الأخضر: بلغتَ هدف {toArabicDigits(HYDRATION_DAILY_GOAL_ML)} مل</T>
      </View>

      {summary.loggedDays === 0 ? (
        <T size={13} color={colors.textSecondary} center>لا توجد كميات مسجَّلة في هذه الفترة بعد. سجّل ما تشربه ليظهر إحصاؤك هنا.</T>
      ) : suggestedTarget !== null ? (
        <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8, padding: metrics.cardPadding, borderRadius: metrics.innerRadius, backgroundColor: colors.warning + '14' }}>
          <Ionicons name="bulb" size={16} color={colors.warning} style={{ marginTop: 2 }} />
          <T size={13} style={{ flex: 1 }}>
            {suggestedTarget >= HYDRATION_DAILY_GOAL_ML
              ? `أنت قريب من الهدف؛ حافظ على ${toArabicDigits(suggestedTarget)} مل يومياً.`
              : `بناءً على متوسطك الأخير، اجعل هدفك القادم ${toArabicDigits(suggestedTarget)} مل ثم ارفعه تدريجياً نحو ${toArabicDigits(HYDRATION_DAILY_GOAL_ML)} مل.`}
          </T>
        </View>
      ) : null}
    </View>
  );
}

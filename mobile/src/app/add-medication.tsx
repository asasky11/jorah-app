import { router } from 'expo-router';
import { useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, Switch, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { Card, CardHeader, Chip, Field, Ionicons, PillIcon, PrimaryButton, T } from '@/components/ui';
import {
  colorTitles,
  defaultTimes,
  instructionTitles,
  minutesLabel,
  shapeTitles,
  type IntakeInstruction,
  type PillColor,
  type PillShape,
  type RepeatRule,
} from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, pillColors, useColors } from '@/theme';

type RepeatKind = RepeatRule['kind'];

/** الأيام من السبت إلى الجمعة بترقيم Swift (الأحد = 1 … السبت = 7). */
const weekdays = [
  { value: 7, title: 'س' },
  { value: 1, title: 'ح' },
  { value: 2, title: 'ن' },
  { value: 3, title: 'ث' },
  { value: 4, title: 'ر' },
  { value: 5, title: 'خ' },
  { value: 6, title: 'ج' },
];

/** نافذة إضافة دواء: الاسم والجرعة، شكل الحبة ولونها، التعليمات، الأوقات، والتكرار. */
export default function AddMedication() {
  const colors = useColors();
  const { addMedication } = useStore();
  const [name, setName] = useState('');
  const [dosage, setDosage] = useState('');
  const [shape, setShape] = useState<PillShape>('round');
  const [color, setColor] = useState<PillColor>('white');
  const [instruction, setInstruction] = useState<IntakeInstruction>('none');
  const [times, setTimes] = useState<number[]>(defaultTimes(1));
  const [repeat, setRepeat] = useState<RepeatKind>('daily');
  const [days, setDays] = useState<number[]>([1, 2, 3, 4, 5, 6, 7]);
  const [isCritical, setCritical] = useState(false);

  const canSave = name.trim().length > 0 && times.length > 0 && (repeat !== 'weekdays' || days.length > 0);

  const shiftTime = (index: number, delta: number) =>
    setTimes((current) => current.map((minutes, i) => (i === index ? (minutes + delta + 24 * 60) % (24 * 60) : minutes)));

  const save = () => {
    const rule: RepeatRule = repeat === 'weekdays' ? { kind: 'weekdays', weekdays: days } : { kind: repeat };
    addMedication({ name, dosage, shape, color, instruction, isCritical, times, rule });
    router.back();
  };

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.background }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', paddingHorizontal: 8, height: 52 }}>
        <Pressable onPress={() => router.back()} style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }} accessibilityLabel="إلغاء">
          <Ionicons name="close" size={24} color={colors.textSecondary} />
        </Pressable>
        <T weight="bold" size={17} center style={{ flex: 1 }}>
          إضافة دواء
        </T>
        <View style={{ width: 44 }} />
      </View>

      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing }} keyboardShouldPersistTaps="handled">
          <Card>
            <CardHeader title="الدواء" icon="medical" tint={colors.success} />
            <View style={{ gap: 10 }}>
              <Field icon="text-outline" placeholder="اسم الدواء (مثل: بنادول ٥٠٠ ملغ)" value={name} onChangeText={setName} />
              <Field icon="information-circle-outline" placeholder="الجرعة (مثل: قرص واحد)" value={dosage} onChangeText={setDosage} />
            </View>
          </Card>

          <Card>
            <CardHeader title="شكل الحبة ولونها" icon="color-palette" tint={colors.warning} trailing={<PillIcon shape={shape} color={color} size={40} />} />
            <View style={{ flexDirection: 'row', gap: 8 }}>
              {(Object.keys(shapeTitles) as PillShape[]).map((option) => (
                <Pressable
                  key={option}
                  onPress={() => setShape(option)}
                  accessibilityLabel={shapeTitles[option]}
                  accessibilityState={{ selected: shape === option }}
                  style={{ flex: 1, height: 64, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: shape === option ? colors.success + '24' : colors.field, borderWidth: shape === option ? 1.5 : 0, borderColor: colors.success }}
                >
                  <PillIcon shape={option} color={color} size={34} />
                  <T size={11} center>
                    {shapeTitles[option]}
                  </T>
                </Pressable>
              ))}
            </View>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10, marginTop: 14 }}>
              {(Object.keys(colorTitles) as PillColor[]).map((option) => (
                <Pressable
                  key={option}
                  onPress={() => setColor(option)}
                  accessibilityLabel={colorTitles[option]}
                  accessibilityState={{ selected: color === option }}
                  style={{ width: 36, height: 36, borderRadius: 18, backgroundColor: pillColors[option], borderWidth: color === option ? 3 : 1, borderColor: color === option ? colors.success : 'rgba(0,0,0,0.15)' }}
                />
              ))}
            </View>
          </Card>

          <Card>
            <CardHeader title="التعليمات" icon="restaurant" tint={colors.appointment} />
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {(Object.keys(instructionTitles) as IntakeInstruction[]).map((option) => (
                <Chip key={option} title={instructionTitles[option]} selected={instruction === option} onPress={() => setInstruction(option)} tint={colors.appointment} />
              ))}
            </View>
          </Card>

          <Card>
            <CardHeader title="الأوقات" icon="alarm" tint={colors.success} />
            <View style={{ flexDirection: 'row', gap: 8, marginBottom: 12 }}>
              {[1, 2, 3, 4].map((count) => (
                <Chip key={count} title={count === 1 ? 'مرة' : count === 2 ? 'مرتين' : `${count} مرات`} selected={times.length === count} onPress={() => setTimes(defaultTimes(count))} />
              ))}
            </View>
            <View style={{ gap: 8 }}>
              {times.map((minutes, index) => (
                <View key={index} style={{ flexDirection: 'row', alignItems: 'center', gap: 10, height: 48, paddingHorizontal: 12, borderRadius: 12, backgroundColor: colors.field }}>
                  <Ionicons name="time-outline" size={18} color={colors.textSecondary} />
                  <T weight="bold" size={16} style={{ flex: 1 }}>
                    {minutesLabel(minutes)}
                  </T>
                  <StepButton icon="remove" label="أبكر ١٥ دقيقة" onPress={() => shiftTime(index, -15)} />
                  <StepButton icon="add" label="أخّر ١٥ دقيقة" onPress={() => shiftTime(index, 15)} />
                </View>
              ))}
            </View>
          </Card>

          <Card>
            <CardHeader title="التكرار" icon="repeat" tint={colors.tint} />
            <View style={{ flexDirection: 'row', gap: 8 }}>
              <Chip title="يومياً" selected={repeat === 'daily'} onPress={() => setRepeat('daily')} />
              <Chip title="أيام محددة" selected={repeat === 'weekdays'} onPress={() => setRepeat('weekdays')} />
              <Chip title="مرة واحدة" selected={repeat === 'once'} onPress={() => setRepeat('once')} />
            </View>
            {repeat === 'weekdays' && (
              <View style={{ flexDirection: 'row', justifyContent: 'space-between', marginTop: 12 }}>
                {weekdays.map((day) => {
                  const on = days.includes(day.value);
                  return (
                    <Pressable
                      key={day.value}
                      onPress={() => setDays((current) => (on ? current.filter((d) => d !== day.value) : [...current, day.value]))}
                      style={{ width: 40, height: 40, borderRadius: 20, alignItems: 'center', justifyContent: 'center', backgroundColor: on ? colors.success : colors.field }}
                    >
                      <T weight="bold" color={on ? '#fff' : colors.textPrimary} center>
                        {day.title}
                      </T>
                    </Pressable>
                  );
                })}
              </View>
            )}
            <T size={12} color={colors.textSecondary} style={{ marginTop: 10 }}>
              تُجدول الجرعات لأسبوعين قادمين، كما في تطبيق الآيفون.
            </T>
          </Card>

          <Card style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
            <Ionicons name="alert-circle" size={22} color={colors.alert} />
            <View style={{ flex: 1 }}>
              <T weight="semibold">دواء حرج</T>
              <T size={12} color={colors.textSecondary}>
                مثل أدوية القلب أو السكري؛ يُميَّز في القائمة.
              </T>
            </View>
            <Switch value={isCritical} onValueChange={setCritical} trackColor={{ true: colors.alert }} />
          </Card>
        </ScrollView>

        <View style={{ padding: metrics.screenMargin }}>
          <PrimaryButton title="حفظ الدواء" icon="checkmark" onPress={save} disabled={!canSave} />
        </View>
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}

function StepButton({ icon, label, onPress }: { icon: 'add' | 'remove'; label: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} accessibilityLabel={label} hitSlop={6} style={{ width: 34, height: 34, borderRadius: 17, backgroundColor: colors.card, alignItems: 'center', justifyContent: 'center' }}>
      <Ionicons name={icon} size={18} color={colors.textPrimary} />
    </Pressable>
  );
}

import { useState } from 'react';
import { View } from 'react-native';

import { Card, CardHeader, Chip, Field, PrimaryButton, T } from '@/components/ui';
import { isPlausible, parseNumber, vitalTitles, vitalUnits, type VitalKind } from '@/lib/vitals';
import { useColors } from '@/theme';

const kinds: VitalKind[] = ['bloodPressure', 'glucose', 'weight'];

/** إدخال قياس يدوي: نوع القياس، القيمة (والانبساطي للضغط)، وملاحظة اختيارية. */
export function VitalEntryForm({ onSave }: { onSave: (input: { kind: VitalKind; value: number; secondary?: number; note?: string }) => void }) {
  const colors = useColors();
  const [kind, setKind] = useState<VitalKind>('bloodPressure');
  const [value, setValue] = useState('');
  const [secondary, setSecondary] = useState('');
  const [note, setNote] = useState('');
  const [error, setError] = useState<string | null>(null);

  const submit = () => {
    const v = parseNumber(value);
    const s = kind === 'bloodPressure' ? parseNumber(secondary) : null;
    if (v === null || (kind === 'bloodPressure' && s === null)) {
      setError('أدخل قيمة رقمية صحيحة.');
      return;
    }
    if (!isPlausible(kind, v, s ?? undefined)) {
      setError('القيمة خارج النطاق المعقول. تأكد من القراءة وأعد المحاولة.');
      return;
    }
    onSave({ kind, value: v, secondary: s ?? undefined, note: note.trim() || undefined });
    setValue('');
    setSecondary('');
    setNote('');
    setError(null);
  };

  return (
    <Card>
      <CardHeader title="تسجيل قياس يدوي" icon="create-outline" tint={colors.success} />
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, marginBottom: 12 }}>
        {kinds.map((k) => (
          <Chip
            key={k}
            title={vitalTitles[k]}
            selected={kind === k}
            onPress={() => {
              setKind(k);
              setError(null);
            }}
          />
        ))}
      </View>
      <View style={{ gap: 10 }}>
        {kind === 'bloodPressure' ? (
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <View style={{ flex: 1 }}>
              <Field icon="arrow-up-outline" placeholder="الانقباضي (مثال: ١٢٠)" keyboardType="decimal-pad" value={value} onChangeText={setValue} />
            </View>
            <View style={{ flex: 1 }}>
              <Field icon="arrow-down-outline" placeholder="الانبساطي (مثال: ٨٠)" keyboardType="decimal-pad" value={secondary} onChangeText={setSecondary} />
            </View>
          </View>
        ) : (
          <Field
            icon={kind === 'glucose' ? 'water-outline' : 'speedometer-outline'}
            placeholder={kind === 'glucose' ? 'سكر الدم بالملغ/دل (مثال: ١١٠)' : 'الوزن بالكيلوغرام (مثال: ٨٠)'}
            keyboardType="decimal-pad"
            value={value}
            onChangeText={setValue}
          />
        )}
        <Field icon="chatbox-ellipses-outline" placeholder="ملاحظة (اختياري: صائم، بعد الدواء…)" value={note} onChangeText={setNote} />
        <T size={12} color={colors.textSecondary}>
          الوحدة: {vitalUnits[kind]}
        </T>
        {error && (
          <T size={13} color={colors.alert}>
            {error}
          </T>
        )}
        <PrimaryButton title="حفظ القياس" icon="checkmark" height={48} onPress={submit} disabled={!value.trim()} />
      </View>
    </Card>
  );
}

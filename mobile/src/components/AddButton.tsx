import { useState } from 'react';
import { Pressable } from 'react-native';

import { AddOptionsPopup } from '@/components/AddOptionsPopup';
import { Ionicons } from '@/components/ui';
import { useColors } from '@/theme';

/** زر الإضافة (+) المرتفع في منتصف شريط التبويبات؛ يفتح نافذة اختيار النوع. */
export function AddButton({ inline = false, onLogSymptom }: { inline?: boolean; onLogSymptom?: () => void }) {
  const colors = useColors();
  const [open, setOpen] = useState(false);
  return (
    <>
      <Pressable
        onPress={() => setOpen(true)}
        accessibilityLabel="إضافة دواء أو موعد"
        style={({ pressed }) => ({
          ...(inline ? {} : { position: 'absolute' as const, bottom: 18, start: 20 }),
          width: 58,
          height: 58,
          borderRadius: 29,
          backgroundColor: colors.primary,
          alignItems: 'center',
          justifyContent: 'center',
          transform: [{ scale: pressed ? 0.94 : 1 }],
          shadowColor: '#000',
          shadowOpacity: 0.25,
          shadowRadius: 10,
          shadowOffset: { width: 0, height: 4 },
          elevation: 6,
        })}
      >
        <Ionicons name="add" size={30} color="#fff" />
      </Pressable>
      <AddOptionsPopup visible={open} onClose={() => setOpen(false)} onLogSymptom={onLogSymptom} />
    </>
  );
}

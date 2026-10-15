import { router } from 'expo-router';
import { Pressable } from 'react-native';

import { Ionicons } from '@/components/ui';
import { useColors } from '@/theme';

/** زر الإضافة العائم (+). */
export function AddButton() {
  const colors = useColors();
  return (
    <Pressable
      onPress={() => router.push('/add-medication')}
      accessibilityLabel="إضافة دواء"
      style={({ pressed }) => ({
        position: 'absolute',
        bottom: 18,
        start: 20,
        width: 56,
        height: 56,
        borderRadius: 28,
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
  );
}

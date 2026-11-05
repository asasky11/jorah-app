import { router } from 'expo-router';
import { Modal, Pressable, View } from 'react-native';

import { Card, Ionicons, T, type IconName } from '@/components/ui';
import { metrics, useColors } from '@/theme';

/** نافذة اختيار نوع الإضافة (دواء أو موعد) كما في AddOptionsPopup في iOS. */
export function AddOptionsPopup({ visible, onClose, onLogSymptom }: { visible: boolean; onClose: () => void; onLogSymptom?: () => void }) {
  const colors = useColors();
  const options: { title: string; detail: string; icon: IconName; tint: string; route: '/add-medication' | '/add-appointment' }[] = [
    { title: 'دواء / جرعة', detail: 'شكل الحبة، الأوقات، والتكرار', icon: 'medkit', tint: colors.success, route: '/add-medication' },
    { title: 'موعد عيادة / طبيب', detail: 'الوقت، المكان، والتنبيه المسبق', icon: 'calendar', tint: colors.appointment, route: '/add-appointment' },
  ];
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onClose}>
      <Pressable onPress={onClose} style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', justifyContent: 'center', padding: metrics.screenMargin }}>
        <Pressable onPress={() => {}}>
          <Card style={{ gap: 10 }}>
            <T weight="bold" size={18}>ماذا تريد أن تضيف؟</T>
            {options.map((option) => (
              <Pressable
                key={option.route}
                onPress={() => {
                  onClose();
                  setTimeout(() => router.push(option.route), 150);
                }}
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 12,
                  padding: 12,
                  borderRadius: metrics.innerRadius,
                  backgroundColor: pressed ? colors.field : 'transparent',
                })}
              >
                <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: option.tint + '22', alignItems: 'center', justifyContent: 'center' }}>
                  <Ionicons name={option.icon} size={22} color={option.tint} />
                </View>
                <View style={{ flex: 1 }}>
                  <T weight="semibold" size={16}>{option.title}</T>
                  <T size={13} color={colors.textSecondary}>{option.detail}</T>
                </View>
                <Ionicons name="chevron-back" size={18} color={colors.textSecondary} />
              </Pressable>
            ))}
            {onLogSymptom ? (
              <Pressable
                onPress={() => {
                  onClose();
                  setTimeout(onLogSymptom, 150);
                }}
                accessibilityLabel="تسجيل عرض أو أثر جانبي"
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 12,
                  padding: 12,
                  borderRadius: metrics.innerRadius,
                  backgroundColor: pressed ? colors.field : 'transparent',
                })}
              >
                <View style={{ width: 44, height: 44, borderRadius: 22, backgroundColor: colors.warning + '22', alignItems: 'center', justifyContent: 'center' }}>
                  <Ionicons name="pulse" size={22} color={colors.warning} />
                </View>
                <View style={{ flex: 1 }}>
                  <T weight="semibold" size={16}>تسجيل عرض أو أثر جانبي</T>
                  <T size={13} color={colors.textSecondary}>ليظهر للطبيب في التقرير</T>
                </View>
                <Ionicons name="chevron-back" size={18} color={colors.textSecondary} />
              </Pressable>
            ) : null}
          </Card>
        </Pressable>
      </Pressable>
    </Modal>
  );
}

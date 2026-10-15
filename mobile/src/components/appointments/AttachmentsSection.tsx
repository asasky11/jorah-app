import * as DocumentPicker from 'expo-document-picker';
import { Image } from 'expo-image';
import * as ImagePicker from 'expo-image-picker';
import * as Sharing from 'expo-sharing';
import { useState } from 'react';
import { Alert, Pressable, View } from 'react-native';

import { PickerSheet } from '@/components/appointments/DateTimeRows';
import { Card, Ionicons, SecondaryButton, T, type IconName } from '@/components/ui';
import { isoDate, newID, type Attachment } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

/**
 * قسم المرفقات الطبية للموعد: شبكة مصغّرات للصور وملفات PDF، وزر إضافة يفتح نافذة اختيار المصدر
 * (الكاميرا، مكتبة الصور، الملفات). المرفقات محلية فقط على الجهاز كما في iOS.
 * ملاحظة: لا يوجد مكافئ للمسح الضوئي (VisionKit) على أندرويد، فتُستخدم الكاميرا مباشرة.
 */
export function AttachmentsSection({ itemId }: { itemId: string }) {
  const colors = useColors();
  const { attachments, addAttachment, removeAttachment } = useStore();
  const list = attachments[itemId] ?? [];
  const [choosing, setChoosing] = useState(false);
  const [preview, setPreview] = useState<Attachment | null>(null);

  const add = (kind: Attachment['kind'], title: string, uri: string) =>
    addAttachment(itemId, { id: newID(), kind, title, uri, createdAt: isoDate(new Date()) });

  const fromCamera = async () => {
    setChoosing(false);
    const permission = await ImagePicker.requestCameraPermissionsAsync();
    if (!permission.granted) {
      Alert.alert('الكاميرا غير متاحة', 'اسمح للتطبيق باستخدام الكاميرا من إعدادات الجهاز لتصوير المرفقات.');
      return;
    }
    const result = await ImagePicker.launchCameraAsync({ mediaTypes: ['images'], quality: 0.8 });
    if (result.canceled || !result.assets[0]) return;
    add('image', `صورة ${list.length + 1}`, result.assets[0].uri);
  };

  const fromLibrary = async () => {
    setChoosing(false);
    const result = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ['images'], quality: 0.8 });
    if (result.canceled || !result.assets[0]) return;
    add('image', `صورة ${list.length + 1}`, result.assets[0].uri);
  };

  const fromFiles = async () => {
    setChoosing(false);
    const result = await DocumentPicker.getDocumentAsync({ type: ['application/pdf', 'image/*'], copyToCacheDirectory: true, multiple: false });
    if (result.canceled || !result.assets[0]) return;
    const asset = result.assets[0];
    const isPDF = asset.mimeType === 'application/pdf' || asset.name.toLowerCase().endsWith('.pdf');
    add(isPDF ? 'pdf' : 'image', asset.name.replace(/\.[^.]+$/, '') || `مرفق ${list.length + 1}`, asset.uri);
  };

  const confirmRemove = (attachment: Attachment) =>
    Alert.alert('حذف المرفق؟', `سيُحذف «${attachment.title}» من هذا الموعد.`, [
      { text: 'تراجع', style: 'cancel' },
      {
        text: 'حذف المرفق',
        style: 'destructive',
        onPress: () => {
          removeAttachment(itemId, attachment.id);
          setPreview(null);
        },
      },
    ]);

  const open = async (attachment: Attachment) => {
    if (attachment.kind === 'image') {
      setPreview(attachment);
      return;
    }
    if (await Sharing.isAvailableAsync()) {
      await Sharing.shareAsync(attachment.uri, { mimeType: 'application/pdf', dialogTitle: attachment.title, UTI: 'com.adobe.pdf' });
    } else {
      Alert.alert('تعذر فتح الملف', 'لا يوجد تطبيق على هذا الجهاز لعرض ملفات PDF.');
    }
  };

  return (
    <Card>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 12 }}>
        <View style={{ width: 28, height: 28, borderRadius: 14, backgroundColor: colors.tint + '24', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name="attach" size={16} color={colors.tint} />
        </View>
        <T weight="bold" size={16} style={{ flex: 1 }}>
          المرفقات الطبية
        </T>
        {list.length > 0 && (
          <View style={{ paddingHorizontal: 8, paddingVertical: 3, borderRadius: 10, backgroundColor: colors.tint + '24' }}>
            <T weight="bold" size={12} color={colors.tint}>
              {list.length}
            </T>
          </View>
        )}
      </View>

      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
        {list.map((attachment) => (
          <Pressable
            key={attachment.id}
            onPress={() => open(attachment)}
            onLongPress={() => confirmRemove(attachment)}
            accessibilityRole="button"
            accessibilityLabel={`${attachment.kind === 'pdf' ? 'ملف PDF' : 'صورة'}: ${attachment.title}`}
            style={{ width: 92, gap: 6 }}
          >
            <View style={{ height: 80, borderRadius: 12, overflow: 'hidden', backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
              {attachment.kind === 'image' ? (
                <Image source={{ uri: attachment.uri }} style={{ width: '100%', height: '100%' }} contentFit="cover" />
              ) : (
                <Ionicons name="document-text" size={32} color={colors.alert} />
              )}
            </View>
            <T size={11} color={colors.textSecondary} center numberOfLines={1}>
              {attachment.title}
            </T>
          </Pressable>
        ))}
        <Pressable onPress={() => setChoosing(true)} accessibilityRole="button" accessibilityLabel="إضافة مرفق" style={{ width: 92, gap: 6 }}>
          <View style={{ height: 80, borderRadius: 12, borderWidth: 1.5, borderStyle: 'dashed', borderColor: colors.tint + '80', alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="add" size={28} color={colors.tint} />
          </View>
          <T size={11} color={colors.tint} center>
            إضافة
          </T>
        </Pressable>
      </View>

      <T size={12} color={colors.textSecondary} style={{ marginTop: 12 }}>
        {list.length === 0 ? 'أضف تذكرة الموعد أو التحويل الطبي أو صور الأشعة والتحاليل.' : 'اضغط على المرفق لمعاينته، أو اضغط مطولاً لحذفه.'}
      </T>

      <PickerSheet visible={choosing} title="إضافة مرفق" onClose={() => setChoosing(false)}>
        <SourceRow icon="camera" title="الكاميرا" subtitle="صوّر الروشتة أو التقرير مباشرة" tint={colors.success} onPress={fromCamera} />
        <SourceRow icon="images" title="مكتبة الصور" subtitle="صور الأشعة والتحاليل المحفوظة" tint={colors.appointment} onPress={fromLibrary} />
        <SourceRow icon="folder" title="الملفات" subtitle="ملفات PDF والمستندات" tint={colors.warning} onPress={fromFiles} />
      </PickerSheet>

      <PickerSheet visible={preview != null} title={preview?.title ?? ''} onClose={() => setPreview(null)}>
        {preview && (
          <>
            <Image source={{ uri: preview.uri }} style={{ width: '100%', height: 380, borderRadius: metrics.innerRadius, backgroundColor: colors.field }} contentFit="contain" />
            <SecondaryButton title="حذف المرفق" icon="trash-outline" color={colors.alert} onPress={() => confirmRemove(preview)} />
          </>
        )}
      </PickerSheet>
    </Card>
  );
}

function SourceRow({ icon, title, subtitle, tint, onPress }: { icon: IconName; title: string; subtitle: string; tint: string; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12, borderRadius: metrics.innerRadius, backgroundColor: pressed ? colors.separator : colors.field })}>
      <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: tint, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={icon} size={20} color="#fff" />
      </View>
      <View style={{ flex: 1, gap: 2 }}>
        <T weight="semibold" size={14}>
          {title}
        </T>
        <T size={12} color={colors.textSecondary}>
          {subtitle}
        </T>
      </View>
      <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
    </Pressable>
  );
}
